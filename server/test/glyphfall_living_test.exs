defmodule Server.GlyphfallLivingTest do
  @moduledoc """
  GLYPHFALL's "living in the page" (docs/worlds/glyphfall.md), read from the committed seed: the world's own loose
  words, the writer's revision rule (held to the client's vectors, tests/test_gf_writer.gd), then the channel on a copy
  of the real world: saying stet to a crossed-out thing for everyone, writing a loose word into the Unwritten, each
  paying once a UTC day, and a newcomer being told what is said and written.
  """
  use Server.ChannelCase, async: false
  alias Server.{Economy, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Glyphfall

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "glyphfall" end)
    core
  end

  defp rev, do: core()["glyphfall"]["revise"]

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "gf-#{System.unique_integer([:positive])}",
        name: "Glyphfall copy",
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => core(), "profiles" => %{"2d" => %{}}}
      })

    world_id
  end

  defp join_world(token, world_id) do
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, _reply, socket} = subscribe_and_join(socket, "world:" <> world_id, %{})
    socket
  end

  defp stand(s, x, y) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  # The cycle whose thing is crossed out right now (the one before the current), and where that thing is.
  defp struck do
    p = rev()["period_s"] * 1000
    c = Glyphfall.cycle_of(Glyphfall.unix_now(), p) - 1
    [x, y | _] = Enum.at(rev()["things"], Glyphfall.target(c, length(rev()["things"]), rev()["salt"]))
    {c, x, y}
  end

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Server.Harvest.reset()
    Server.Lamps.reset()
    # Keep the test clear of a cycle boundary: sit 100 s into the current cycle.
    p = rev()["period_s"] * 1000
    now = System.system_time(:millisecond)
    Application.put_env(:server, Glyphfall, shift_ms: 100_000 - Integer.mod(now, p))
    on_exit(fn -> Application.delete_env(:server, Glyphfall) end)
    :ok
  end

  describe "the seed" do
    test "the world's own loose words, in Glyphfall's own range, lying by the paths" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ~w(gf_word_tree gf_word_pine gf_word_blossom gf_word_flowers gf_word_bench gf_word_lamp)
      assert Enum.all?(items, &(&1.id in 1140..1159))
      assert length(core()["pickups"]) >= 20
      assert Map.keys(core()["glyphfall"]["write"]["words"]) |> Enum.sort() == Enum.sort(Enum.map(items, & &1.key))
    end

    test "the hook is found by the world's name" do
      assert Server.WorldHook.for_core(core()) == Glyphfall
    end

    test "the writer's revision rule: the client's vectors" do
      for [c, a, b] <- [[-3, 11, 1], [0, 38, 6], [1, 3, 5], [2, 28, 0], [4_909_000, 26, 4], [4_909_001, 7, 1],
                        [4_909_002, 42, 0], [4_909_003, 5, 3]] do
        assert Glyphfall.target(c, 44, 19) == a, "target(#{c}, 44, 19)"
        assert Glyphfall.target(c, 7, 0) == b, "target(#{c}, 7, 0)"
      end

      assert Glyphfall.target(5, 0, 1) == -1 and Glyphfall.target(5, 1, 1) == 0
      assert Glyphfall.cycle_of(1_767_225_600_000, 360_000) == 4_908_960 and Glyphfall.cycle_of(-1, 360_000) == -1
      n = length(rev()["things"])
      refute Enum.any?(4_909_000..4_910_000, fn c -> Glyphfall.target(c, n, 19) == Glyphfall.target(c - 1, n, 19) end)
    end

    test "stet only while crossed out; a word only out in the Unwritten, clear of the kept spots and the others" do
      cfg = %{"period_s" => 360, "travel_s" => 75, "live_cycles" => 2}
      s = 100 * 360_000
      refute Glyphfall.can_stet?(s + 1000, 100, cfg)
      assert Glyphfall.can_stet?(s + 75_000, 100, cfg) and Glyphfall.can_stet?(s + 719_999, 100, cfg)
      refute Glyphfall.can_stet?(s + 720_000, 100, cfg)
      rect = [[0, 0], [100, 100]]
      keep = [[80, 80, 15]]
      assert Glyphfall.may_write({10, 10}, rect, keep, [], 26) == ""
      assert Glyphfall.may_write({-1, 10}, rect, keep, [], 26) == "outside"
      assert Glyphfall.may_write({85, 85}, rect, keep, [], 26) == "kept"
      assert Glyphfall.may_write({10, 10}, rect, keep, [{20, 20}], 26) == "crowded"
    end
  end

  describe "the channel" do
    test "stet: standing by the crossed-out thing keeps it for everyone, and pays once a day" do
      w = seed_copy()
      s = join_world("gf-stet-1", w)
      assert_push "welcome", %{id: uid}
      assert_push "w:page", %{stets: [], writs: []}
      {c, x, y} = struck()

      stand(s, x + 400, y + 400)
      push(s, "w:stet", %{"cycle" => c})
      assert_push "w:stet_refused", %{reason: "away"}

      Process.sleep(450)
      stand(s, x - 20, y + 20)
      push(s, "w:stet", %{"cycle" => c - 1})
      assert_push "w:stet_refused", %{reason: "late"}

      Process.sleep(450)
      push(s, "w:stet", %{"cycle" => c})
      assert_broadcast "w:stetted", %{cycle: ^c, by: ^uid}
      assert_push "w:stet_paid", %{coins: 3}
      assert Economy.balance(uid, "coins") >= 3

      t = join_world("gf-stet-2", w)
      assert_push "w:page", %{stets: [%{cycle: ^c}]}
      stand(t, x - 20, y + 20)
      push(t, "w:stet", %{"cycle" => c})
      assert_push "w:stet_refused", %{reason: "kept"}
    end

    test "write: a loose word in the Unwritten is used up, written for everyone, and pays once a day" do
      w = seed_copy()
      s = join_world("gf-write-1", w)
      assert_push "welcome", %{id: uid}
      assert_push "w:page", %{writs: []}

      stand(s, 700, -1000)
      push(s, "w:write", %{"word" => "gf_word_pine"})
      assert_push "w:write_refused", %{reason: "need"}

      {:ok, _} = Economy.grant_stack(uid, 1141, 2)
      Process.sleep(450)
      stand(s, 0, 0)
      push(s, "w:write", %{"word" => "gf_word_pine"})
      assert_push "w:write_refused", %{reason: "outside"}

      Process.sleep(450)
      push(s, "w:write", %{"word" => "not_a_word"})
      assert_push "w:write_refused", %{reason: "bad"}

      Process.sleep(450)
      stand(s, 700, -1000)
      push(s, "w:write", %{"word" => "gf_word_pine"})
      assert_broadcast "w:written", %{cx: 87, cy: -84, word: "gf_word_pine", by: ^uid}
      assert_push "w:write_paid", %{coins: 3}
      assert Economy.owned_quantity(uid, 1141) == 1

      Process.sleep(450)
      push(s, "w:write", %{"word" => "gf_word_pine"})
      assert_push "w:write_refused", %{reason: "crowded"}

      Process.sleep(450)
      stand(s, 760, -1000)
      push(s, "w:write", %{"word" => "gf_word_pine"})
      assert_broadcast "w:written", %{cx: 95}
      refute_push "w:write_paid", _
      assert Economy.owned_quantity(uid, 1141) == 0

      _t = join_world("gf-write-2", w)
      assert_push "w:page", %{writs: writs, life_ms: 2_700_000}
      assert length(writs) == 2
    end
  end
end
