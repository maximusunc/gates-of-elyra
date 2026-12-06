defmodule Server.OhmsteadLivingTest do
  @moduledoc """
  OHMSTEAD's "living in the machine" (docs/worlds/ohmstead.md), read from the committed seed: its `ohmstead` block and
  none of the kit's furniture; its hook's pure rules (today's picture, held to DayClock's shuffle and to the client's
  vectors in tests/test_oh_machine.gd; finding a picture on the floor, the same cases); then the channel on a copy of
  the real world: a spark down a line (only at its plug, only with a spark, told to everyone, brighter with more),
  and the Draft (cells lit and put out by whoever stands by them, today's picture taken off the floor, and the thanks
  once a day, only for those who drew it).
  """
  use Server.ChannelCase, async: false
  alias Server.{Economy, Lamps, UserSocket, Worlds}
  alias Server.Worlds.Ohmstead

  @heart [".X.X.", "XXXXX", "XXXXX", ".XXX.", "..X.."]
  @loop ["XXXX", "X..X", "X..X", "XXXX"]

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "ohmstead" end)
    core
  end

  defp seed_copy(c \\ nil) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "oh-#{System.unique_integer([:positive])}",
        name: "Ohmstead copy",
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => c || core(), "profiles" => %{"2d" => %{}}}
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

  defp living, do: core()["ohmstead"]

  # Stand by cell (c, r) of the Draft and light it (or put it out).
  defp px(s, c, r, on) do
    d = living()["draft"]
    [ox, oy] = d["origin"]
    stand(s, ox + (c + 0.5) * d["cell"], oy + (r + 0.5) * d["cell"])
    push(s, "w:px", %{"c" => c, "r" => r, "on" => on})
    Process.sleep(50)
  end

  setup do
    Server.Circuit.seed_definitions()
    Lamps.reset()
    :ok
  end

  describe "the seed" do
    test "the machine's own block, the hook, and none of the kit's furniture" do
      assert Server.WorldHook.for_core(core()) == Ohmstead
      refute Map.has_key?(core(), "hangout")
      refute Map.has_key?(core(), "pickups")
      assert Server.DailyFinds.config(core()) == []
      assert length(living()["draft"]["pictures"]) == 10
      assert living()["lines_out"]["slots"] >= 20
      assert living()["breath"]["period_s"] > 0
    end
  end

  describe "pure rules" do
    test "today's picture is DayClock's shuffle, the client's vectors" do
      days = Enum.to_list(20000..20009)
      assert Enum.map(days, &Ohmstead.picture_index(&1, 10, 23)) == [1, 9, 4, 2, 7, 8, 0, 3, 5, 6]
      for d <- days, do: assert(Ohmstead.picture_index(d, 10, 23) == hd(Server.DayClock.shuffle(d, 10, 1, 23)))
      assert Ohmstead.picture_index(5, 0, 1) == -1
    end

    test "finding a picture on the floor (the client's cases)" do
      heart = MapSet.new(Ohmstead.picture_cells(@heart, {3, 2}))
      assert Ohmstead.find_picture(heart, @heart, 12, 8) == {3, 2}
      assert Ohmstead.find_picture(MapSet.put(heart, {3, 2}), @heart, 12, 8) == nil
      strays = heart |> MapSet.put({0, 0}) |> MapSet.put({11, 7})
      assert Ohmstead.find_picture(strays, @heart, 12, 8) == {3, 2}
      assert Ohmstead.find_picture(MapSet.delete(strays, {5, 4}), @heart, 12, 8) == nil
      loop = MapSet.new(Ohmstead.picture_cells(@loop, {8, 4}))
      assert Ohmstead.find_picture(loop, @loop, 12, 8) == {8, 4}
      assert Ohmstead.find_picture(loop, @loop, 11, 8) == nil
      assert length(Ohmstead.picture_cells(@loop, {0, 0})) == 12
    end
  end

  describe "the channel" do
    test "a spark down a line: at its plug, with a spark, for everyone; brighter with more" do
      w = seed_copy()
      # a world elsewhere in the catalog, featured so its line is the panel's first
      {:ok, _} =
        Worlds.upsert(%{
          world_id: Ecto.UUID.generate(),
          slug: "oh-far-#{System.unique_integer([:positive])}",
          name: "Aaa Elsewhere",
          display_types: ["2d"],
          version: 1,
          featured: true,
          accent: [0.5, 0.8, 1.0],
          spec: %{"core" => %{"world_id" => "elsewhere"}, "profiles" => %{"2d" => %{}}}
        })

      lo = living()["lines_out"]
      {[first | _], _} = Worlds.directory(limit: lo["slots"], exclude: w)
      [px, py] = lo["panel"]

      a = join_world("oh-line-a", w)
      assert_push "welcome", %{id: a_id}
      assert_push "w:machine", %{lines: [], draft: [], claim: false}

      stand(a, px, py)
      push(a, "w:send_spark", %{"slug" => first.slug})
      assert_push "w:spark_refused", %{reason: "no_spark"}
      Economy.grant_stack(a_id, 260, 2, txn_type: "reward")
      Process.sleep(2100)

      push(a, "w:send_spark", %{"slug" => "no-such-world"})
      assert_push "w:spark_refused", %{reason: "no_line"}
      Process.sleep(2100)

      stand(a, px, py + 400)
      push(a, "w:send_spark", %{"slug" => first.slug})
      assert_push "w:spark_refused", %{reason: "away"}
      Process.sleep(2100)

      stand(a, px + 6, py)
      push(a, "w:send_spark", %{"slug" => first.slug})
      slug = first.slug
      assert_broadcast "w:spark_sent", %{slug: ^slug, by: ^a_id, lines: [%{slug: ^slug, sparks: 1}]}
      assert Economy.owned_quantity(a_id, 260) == 1

      push(a, "w:send_spark", %{"slug" => first.slug})
      assert_push "w:spark_refused", %{reason: "too_soon"}
      Process.sleep(2100)
      push(a, "w:send_spark", %{"slug" => first.slug})
      assert_broadcast "w:spark_sent", %{lines: [%{sparks: 2, names: [_]}]}
      assert Economy.owned_quantity(a_id, 260) == 0

      b = join_world("oh-line-b", w)
      assert_push "w:machine", %{lines: [%{slug: ^slug, sparks: 2, left_ms: left}]}
      assert left > 1_700_000
      _ = b
    end

    test "the Draft: cells lit by whoever stands by them, today's picture taken, thanked once a day" do
      d = living()["draft"]
      pic = Enum.at(d["pictures"], Ohmstead.picture_index(Server.DayClock.today(), length(d["pictures"]), d["salt"]))
      cells = Ohmstead.picture_cells(pic["rows"], {1, 1})
      w = seed_copy()

      a = join_world("oh-draft-a", w)
      assert_push "welcome", %{id: a_id}
      b = join_world("oh-draft-b", w)
      assert_push "welcome", %{id: b_id}

      # too far from the cell: nothing
      stand(a, 0, 0)
      push(a, "w:px", %{"c" => 0, "r" => 0, "on" => true})
      Process.sleep(60)
      assert Ohmstead.draft(w) == []

      # a stray cell, then put out again
      px(a, 0, 0, true)
      assert_broadcast "w:px", %{c: 0, r: 0, on: true, by: ^a_id}
      px(a, 0, 0, false)
      assert_broadcast "w:px", %{c: 0, r: 0, on: false}
      assert Ohmstead.draft(w) == []

      # a and b draw today's picture between them; the last cell completes it
      {last, rest} = List.pop_at(cells, -1)
      {mine, theirs} = Enum.split(rest, div(length(rest), 2))
      for {c, r} <- mine, do: px(a, c, r, true)
      for {c, r} <- theirs, do: px(b, c, r, true)
      assert length(Ohmstead.draft(w)) == length(rest)
      {lc, lr} = last
      px(a, lc, lr, true)
      key = pic["key"]
      assert_broadcast "w:kept", %{pic: ^key, at: [1, 1], by: by, names: names}
      assert Enum.sort(by) == Enum.sort([a_id, b_id]) and length(names) == 2
      assert Ohmstead.draft(w) == []

      before = Economy.balance(a_id, "coins")
      push(a, "w:draft_claim", %{})
      assert_push "w:draft_paid", %{coins: 3}
      assert Economy.balance(a_id, "coins") == before + 3
      Process.sleep(1600)
      push(a, "w:draft_claim", %{})
      assert_push "w:draft_refused", %{reason: "given"}

      # someone who drew none of it isn't thanked
      c = join_world("oh-draft-c", w)
      assert_push "w:machine", %{claim: false}
      push(c, "w:draft_claim", %{})
      assert_push "w:draft_refused", %{reason: "not_kept"}
      _ = b
    end
  end
end
