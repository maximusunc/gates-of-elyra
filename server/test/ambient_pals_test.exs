defmodule Server.AmbientPalsTest do
  @moduledoc """
  The pure ambient-pal wander sim: it seeds one pal per spec entry, ambles each within its home disk,
  steers clear of the world's solids, and exports the client wire shape. No process, no DB — just
  `new/tick/to_list` over a spec `core` map.
  """
  use ExUnit.Case, async: true
  alias Server.AmbientPals

  # A spec `core` with two pals and the default collision block, plus anything extra a test needs.
  defp core(extra \\ %{}) do
    Map.merge(
      %{
        "ambient_pals" => [
          %{"id" => "a", "home" => [100, 100], "roam_radius" => 50, "look" => %{}},
          %{"id" => "b", "home" => [-40, 20], "roam_radius" => 30, "look" => %{}}
        ],
        "collision" => %{"body_radius" => 6, "margin" => 2}
      },
      extra
    )
  end

  # Advance the sim `n` ticks at 10 Hz, collecting every pal's position at each step.
  defp run(state, n) do
    Enum.reduce(1..n, {state, []}, fn _, {s, acc} ->
      s = AmbientPals.tick(s, 0.1)
      {s, [AmbientPals.to_list(s) | acc]}
    end)
  end

  test "new/1 seeds one pal per def and to_list reports them in order" do
    list = AmbientPals.new(core()) |> AmbientPals.to_list()
    assert length(list) == 2
    assert Enum.map(list, & &1.id) == ["a", "b"]
    assert Enum.all?(list, fn p -> match?([_, _], p.p) and match?([_, _], p.l) end)
  end

  test "pals start at home when nothing blocks it" do
    list = AmbientPals.new(core()) |> AmbientPals.to_list()
    assert Enum.find(list, &(&1.id == "a")).p == [100.0, 100.0]
    assert Enum.find(list, &(&1.id == "b")).p == [-40.0, 20.0]
  end

  test "pals wander but stay within roam_radius of home" do
    state = AmbientPals.new(core())
    start = AmbientPals.to_list(state)

    final =
      Enum.reduce(1..600, state, fn _, s -> AmbientPals.tick(s, 0.1) end)
      |> AmbientPals.to_list()

    for %{"id" => id, "home" => [hx, hy], "roam_radius" => roam} <- core()["ambient_pals"] do
      %{p: [px, py]} = Enum.find(final, &(&1.id == id))
      dist = :math.sqrt(:math.pow(px - hx, 2) + :math.pow(py - hy, 2))
      assert dist <= roam + 1.0, "#{id} strayed #{dist} > #{roam}"
    end

    assert start != final
  end

  test "pals never enter a solid, and one placed on a solid starts clear of it" do
    # A tree out near the edge of pal 'a's roam disk, and 'a's home dropped right on a blocking prop. The
    # tree (excl. 15) and log (excl. 21) are 60 apart, so their exclusion zones don't overlap — a pal can
    # cleanly be outside both.
    extra = %{
      "collision" => %{"body_radius" => 6, "margin" => 2, "tree_radius" => 7},
      "ambient_pals" => [%{"id" => "a", "home" => [110, 100], "roam_radius" => 60, "look" => %{}}],
      "trees" => [[170, 100]],
      "props" => [%{"id" => "log", "type" => "log", "position" => [110, 100]}]
    }

    state = AmbientPals.new(core(extra))

    # Home was on the log (radius 13 + body 8 = 21): the pal is pushed clear at spawn.
    %{p: [sx, sy]} = AmbientPals.to_list(state) |> hd()
    assert :math.sqrt(:math.pow(sx - 110, 2) + :math.pow(sy - 100, 2)) >= 21 - 0.5

    # Over a long run it must never sit inside the tree (r 7) or the log (r 13), body radius 8.
    {_final, frames} = run(state, 800)

    for frame <- frames, %{id: "a", p: [px, py]} <- frame do
      tree = :math.sqrt(:math.pow(px - 170, 2) + :math.pow(py - 100, 2))
      log = :math.sqrt(:math.pow(px - 110, 2) + :math.pow(py - 100, 2))
      assert tree >= 7 + 8 - 0.5, "entered the tree (#{tree})"
      assert log >= 13 + 8 - 0.5, "entered the log (#{log})"
    end
  end

  test "a tree kind's own radius (kind_radius) is honoured, and a kind of radius 0 blocks nothing" do
    # A home dropped on a fern (radius 0): it is not pushed. A big oak (radius 20) out in its disk is kept clear of.
    extra = %{
      "collision" => %{"body_radius" => 6, "margin" => 2, "tree_radius" => 7,
                       "kind_radius" => %{"fern" => 0, "oak" => 20}},
      "ambient_pals" => [%{"id" => "a", "home" => [100, 100], "roam_radius" => 60, "look" => %{}}],
      "trees" => [[100, 100, "fern"], [150, 100, "oak"]]
    }

    state = AmbientPals.new(core(extra))
    assert %{p: [100.0, 100.0]} = AmbientPals.to_list(state) |> hd()
    {_final, frames} = run(state, 800)

    for frame <- frames, %{id: "a", p: [px, py]} <- frame do
      oak = :math.sqrt(:math.pow(px - 150, 2) + :math.pow(py - 100, 2))
      assert oak >= 20 + 8 - 0.5, "entered the oak (#{oak})"
    end
  end

  test "a pal ignores solids far from its home disk, and still avoids the ones within it" do
    # thousands of far-off trees don't change where a pal may walk; the near one still blocks
    far = for i <- 0..999, do: [2000 + rem(i, 40) * 30, 2000 + div(i, 40) * 30]
    extra = %{
      "collision" => %{"body_radius" => 6, "margin" => 2, "tree_radius" => 7},
      "ambient_pals" => [%{"id" => "a", "home" => [100, 100], "roam_radius" => 50, "look" => %{}}],
      "trees" => [[130, 100] | far]
    }

    state = AmbientPals.new(core(extra))
    assert length(hd(state.pals).obs) == 1
    {_final, frames} = run(state, 400)

    for frame <- frames, %{id: "a", p: [px, py]} <- frame do
      assert :math.sqrt(:math.pow(px - 130, 2) + :math.pow(py - 100, 2)) >= 7 + 8 - 0.5
    end
  end

  test "pals avoid the server-baked border treeline (border_trees)" do
    # A lone border tree parked in pal 'a's roam disk — the sim must never sit inside it.
    extra = %{
      "collision" => %{"body_radius" => 6, "margin" => 2, "tree_radius" => 7},
      "ambient_pals" => [%{"id" => "a", "home" => [100, 100], "roam_radius" => 50, "look" => %{}}],
      "border_trees" => [[130, 100]]
    }

    state = AmbientPals.new(core(extra))
    {_final, frames} = run(state, 800)

    for frame <- frames, %{id: "a", p: [px, py]} <- frame do
      dist = :math.sqrt(:math.pow(px - 130, 2) + :math.pow(py - 100, 2))
      assert dist >= 7 + 8 - 0.5, "entered a border tree (#{dist})"
    end
  end

  test "pals stay inside the world bounds" do
    extra = %{
      "bounds" => %{"min" => [80, 80], "max" => [140, 140]},
      "ambient_pals" => [%{"id" => "a", "home" => [110, 110], "roam_radius" => 200, "look" => %{}}]
    }

    state = AmbientPals.new(core(extra))
    {_final, frames} = run(state, 400)
    # body radius 8 → centre stays a body-width inside each edge.
    for frame <- frames, %{id: "a", p: [px, py]} <- frame do
      assert px >= 80 + 8 - 0.5 and px <= 140 - 8 + 0.5
      assert py >= 80 + 8 - 0.5 and py <= 140 - 8 + 0.5
    end
  end

  test "new/1 tolerates an empty or non-map spec, and any?/1 reflects it" do
    assert AmbientPals.new(%{}) |> AmbientPals.to_list() == []
    assert AmbientPals.new(nil) |> AmbientPals.to_list() == []
    assert AmbientPals.new(%{"ambient_pals" => []}) |> AmbientPals.to_list() == []
    refute AmbientPals.new(%{}) |> AmbientPals.any?()
    assert AmbientPals.new(core()) |> AmbientPals.any?()
  end

  test "ticking an empty sim is a harmless no-op" do
    assert AmbientPals.new(%{}) |> AmbientPals.tick(0.1) |> AmbientPals.to_list() == []
  end

  test "segment walls keep pals on their side (a souk lane's walls, or the maze's hedges)" do
    # A long wall along y = 0; a pal living just below it, roaming further than the wall is away.
    core = %{
      "bounds" => %{"min" => [-400, -400], "max" => [400, 400]},
      "walls" => [%{"from" => [-400, 0], "to" => [400, 0], "thickness" => 30}],
      "ambient_pals" => [%{"id" => "walker", "home" => [0, 60], "roam_radius" => 200}]
    }

    {_final, frames} = run(AmbientPals.new(core), 600)
    # wall half-thickness 15 + body radius 8: the pal's centre never comes nearer the wall's line.
    for frame <- frames, %{id: "walker", p: [_px, py]} <- frame do
      assert py >= 15 + 8 - 0.5, "crossed into the wall (y = #{py})"
    end
  end

  # The pond at (300, 200), radius 100: its drawn bank bulges to ~119 px at angle ~2.076 and dips to
  # ~85 px at ~5.379. The same vectors pin the client's PondShape (gates-of-elyra/tests/test_solids.gd).
  test "the pond bank twin matches the client's PondShape" do
    seed = 300 * 0.013 + 200 * 0.021 - 2 * :math.pi()
    assert_in_delta AmbientPals.bank_radius(1.0, 100.0, seed), 93.3920, 0.01
    assert_in_delta AmbientPals.bank_radius(2.0, 100.0, seed), 117.9170, 0.01
    assert_in_delta AmbientPals.bank_radius(3.0, 100.0, seed), 85.8548, 0.01
  end

  test "pals keep out of a pond along its drawn bank, not a circle" do
    at = fn a, d -> [300 + d * :math.cos(a), 200 + d * :math.sin(a)] end

    extra = %{
      "ambient_pals" => [
        %{"id" => "wet", "home" => at.(2.0758, 110), "roam_radius" => 0, "look" => %{}},
        %{"id" => "dry", "home" => at.(5.3789, 97), "roam_radius" => 0, "look" => %{}}
      ],
      "ponds" => [%{"center" => [300, 200], "radius" => 100}]
    }

    [wet, dry] = AmbientPals.new(core(extra)) |> AmbientPals.to_list()
    [wx, wy] = wet.p
    # homed in the bulging water: pushed out to the bank (~119) plus the body (8)
    assert :math.sqrt(:math.pow(wx - 300, 2) + :math.pow(wy - 200, 2)) >= 119.14 + 8 - 0.5
    # homed on the dry ground of a dent (bank ~85): left where it is
    [hx, hy] = at.(5.3789, 97)
    assert_in_delta Enum.at(dry.p, 0), hx, 0.5
    assert_in_delta Enum.at(dry.p, 1), hy, 0.5

    # a soft world's water is round: the same dry spot is inside its circle, so that pal is pushed
    soft = Map.put(extra, "art", %{"entities" => %{"ground" => %{"render" => "soft"}}})
    [_, dry_soft] = AmbientPals.new(core(soft)) |> AmbientPals.to_list()
    [sx, sy] = dry_soft.p
    assert :math.sqrt(:math.pow(sx - 300, 2) + :math.pow(sy - 200, 2)) >= 100 + 8 - 0.5
  end

  describe "shy creatures" do
    defp shy_core(pal \\ %{}) do
      core(%{
        "shy" => %{"reach" => 125, "haste" => 2.6, "calm_s" => 3, "near" => 46, "notice" => 190},
        "ambient_pals" => [Map.merge(%{"id" => "hop", "home" => [300, 200], "roam_radius" => 120}, pal)]
      })
    end

    defp off(sim, {x, y}) do
      [%{p: [px, py]}] = AmbientPals.to_list(sim)
      :math.sqrt(:math.pow(px - x, 2) + :math.pow(py - y, 2))
    end

    # somebody walking up to where it is, a step at a time
    defp walk_up(sim, from, ticks) do
      Enum.reduce(1..ticks, {sim, from}, fn _, {s, {x, y}} ->
        at = {x + 6.0, y}
        {AmbientPals.tick(s, 0.1, %{"me" => at}), at}
      end)
    end

    test "make off from somebody walking up, and only a little past their own ground" do
      {sim, me} = walk_up(AmbientPals.new(shy_core()), {200.0, 200.0}, 14)
      {calm, _} = walk_up(AmbientPals.new(shy_core(%{"shy" => false})), {200.0, 200.0}, 14)
      assert off(sim, me) > 35.0
      assert off(sim, me) > off(calm, me)
      assert off(sim, {300.0, 200.0}) <= 151.0
    end

    test "come nearer to somebody long still, never right up to them" do
      me = {180.0, 200.0}
      sim = AmbientPals.new(shy_core())

      {_, nearest} =
        Enum.reduce(1..900, {sim, 1.0e9}, fn _, {s, d} ->
          s = AmbientPals.tick(s, 0.1, %{"me" => me})
          {s, min(d, off(s, me))}
        end)

      assert nearest < 80.0
      assert nearest > 40.0
    end

    test "a world without a shy block pays people no mind" do
      a = AmbientPals.new(core(%{})) |> then(&Enum.reduce(1..60, &1, fn _, s -> AmbientPals.tick(s, 0.1) end))
      b = AmbientPals.new(core(%{})) |> then(&Enum.reduce(1..60, &1, fn i, s -> AmbientPals.tick(s, 0.1, %{"me" => {i * 6.0, 200.0}}) end))
      assert AmbientPals.to_list(a) == AmbientPals.to_list(b)
      refute AmbientPals.shy?(a)
    end
  end
end
