defmodule Server.RiverbankLivingTest do
  @moduledoc """
  THE RIVERBANK's "living by the river" (docs/worlds/riverbank.md), read from the committed seed: what it adds to
  the hand-authored world (the river's own items, the sunning stones' seats) without touching what was there (the
  hunt, the stones and driftwood to pick up, the elder), its own hook's pure rules (the current, held to the client's
  vectors), then the channel on a copy of the real world: catching what the current carries as it passes, picking up
  what washed ashore, each once for everyone, the first catch of a day paid once; and dropping sticks off the bridge.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, Economy, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Riverbank

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "riverbank" end)
    core
  end

  defp current, do: core()["riverbank"]["current"]

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "rb-#{System.unique_integer([:positive])}",
        name: "Riverbank copy",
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

  defp stand(s, {x, y}), do: stand(s, x, y)
  defp stand(s, [x, y]), do: stand(s, x, y)

  defp stand(s, x, y) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  defp now, do: System.system_time(:millisecond)

  # A slot on the river now, catchable (or not), that will still be there a few seconds from now and isn't near either end.
  defp live_slot(catchable?) do
    cfg = current()
    t = now()
    p = Riverbank.period_ms(cfg)

    Enum.find((div(t, p) - 30)..div(t, p), fn s ->
      f = Riverbank.floater(s, cfg)
      pos = Riverbank.floater_pos(f, t, cfg)
      later = Riverbank.floater_pos(f, t + 5_000, cfg)
      pos != nil and later != nil and elem(pos, 0) > 0 and (Riverbank.item_of(f, cfg) != nil) == catchable?
    end)
  end

  defp other_live(not_this) do
    cfg = current()
    t = now()
    p = Riverbank.period_ms(cfg)

    Enum.find((div(t, p) - 30)..div(t, p), fn s ->
      f = Riverbank.floater(s, cfg)
      s != not_this and Riverbank.item_of(f, cfg) != nil and Riverbank.floater_pos(f, t, cfg) != nil and
        Riverbank.floater_pos(f, t + 5_000, cfg) != nil
    end)
  end

  defp washed_slot do
    cfg = current()
    t = now()
    p = Riverbank.period_ms(cfg)

    Enum.find((div(t, p) - 40)..div(t, p), fn s ->
      f = Riverbank.floater(s, cfg)
      Riverbank.washed?(f, t, cfg) and Riverbank.washed?(f, t + 5_000, cfg)
    end)
  end

  setup do
    Server.Fishing.seed_definitions()
    WorldItems.seed(WorldItems.from_core(core()))
    :ok
  end

  describe "the seed" do
    test "the river's own things, in the Riverbank's own range; what was there is kept" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ["rb_windfall_apple", "rb_heron_feather", "rb_red_float"]
      assert Enum.all?(items, &(&1.id in 1300..1319))
      # the home-building chain's stones and driftwood are untouched
      kinds = Enum.map(core()["pickups"], & &1["kind"])
      assert Enum.count(kinds, &(&1 == "stone")) == 6 and Enum.count(kinds, &(&1 == "driftwood")) == 5
      assert core()["goal"]["type"] == "find_salamanders"
      assert length(core()["rocks"]) == 24
      assert core()["secret"]["reveal"]["type"] == "hunt_perfect"
    end

    test "the hook is found by the world's name; sunning stones to sit on; no kit furniture" do
      assert Server.WorldHook.for_core(core()) == Riverbank
      ids = Enum.map(core()["seats"], & &1["id"])
      assert length(Enum.filter(ids, &String.starts_with?(&1, "rb_sun_seat_"))) == 5
      assert DailyFinds.config(core()) == []
      assert core()["hangout"] == nil
    end

    test "every catchable kind gives an item the server knows" do
      keys = for k <- current()["kinds"], k["item"], do: k["item"]
      assert Enum.sort(keys) == Enum.sort(["driftwood", "rb_windfall_apple", "rb_heron_feather", "rb_red_float"])
      assert map_size(WorldItems.ids(keys)) == 4
    end
  end

  describe "pure rules" do
    test "the current: the client's vectors (tests/test_rb_river.gd)" do
      cfg = current()
      f = Riverbank.floater(0, cfg)
      assert %{kind: 5, key: "branch", travel_ms: 207_525, spot: 0} = f
      assert_in_delta f.lane, 65.78, 0.001
      assert_in_delta f.speed, 13.396, 0.001
      assert %{kind: 2, key: "ducks", travel_ms: 267_308, spot: 7} = d = Riverbank.floater(7, cfg)
      assert_in_delta d.lane, 64.28, 0.001
      assert_in_delta d.speed, 10.4, 0.001
      assert %{kind: 5, key: "branch", travel_ms: 267_926, spot: 0} = b = Riverbank.floater(44_000_000, cfg)
      assert_in_delta b.lane, 74.66, 0.001
      assert_in_delta b.speed, 10.376, 0.001
      assert %{kind: 8, key: "float", travel_ms: 212_538, spot: 3} = r = Riverbank.floater(44_000_123, cfg)
      assert_in_delta r.lane, 98.24, 0.001
      assert_in_delta r.speed, 13.08, 0.001
      {x, y} = Riverbank.floater_pos(b, 44_000_000 * 40_000 + 100_000, cfg)
      assert_in_delta x, 1682.4, 0.01
      assert_in_delta y, 74.66, 0.001
      assert Riverbank.floater_pos(b, 44_000_000 * 40_000 - 1, cfg) == nil
      assert Riverbank.floater_pos(b, b.t_arr, cfg) == nil
    end

    test "windfall days: the client's vectors" do
      cfg = current()
      assert Enum.filter(20_360..20_379, &Riverbank.windfall?(&1, cfg)) == [20_362, 20_369, 20_375, 20_378]
      assert %{key: "apple"} = Riverbank.floater(43_981_925, cfg)
      apples = Enum.count(43_981_920..43_982_019, &(Riverbank.floater(&1, cfg).key == "apple"))
      assert apples > 35
    end

    test "the Wash: catchable things lie there life_s after they arrive; ducks never do" do
      cfg = current()
      r = Riverbank.floater(44_000_123, cfg)
      refute Riverbank.washed?(r, r.t_arr - 1, cfg)
      assert Riverbank.washed?(r, r.t_arr, cfg)
      refute Riverbank.washed?(r, r.t_arr + 360_000, cfg)
      d = Riverbank.floater(7, cfg)
      refute Riverbank.washed?(d, d.t_arr + 10, cfg)
    end
  end

  describe "the channel" do
    test "catch what the current carries as it passes: once for everyone, the first of the day paid" do
      w = seed_copy()
      s = join_world("rb-catch-1", w)
      assert_push "welcome", %{id: uid}
      assert_push "w:taken_list", %{slots: []}
      cfg = current()
      slot = live_slot(true)
      assert slot, "something catchable is on the river"
      f = Riverbank.floater(slot, cfg)
      item = Riverbank.item_of(f, cfg)

      # a long way off: refused
      stand(s, 100, -200)
      push(s, "w:catch", %{"slot" => slot})
      assert_push "w:take_refused", %{reason: "away"}
      Process.sleep(600)

      before = Economy.balance(uid, "coins")
      stand(s, Riverbank.floater_pos(f, now(), cfg))
      push(s, "w:catch", %{"slot" => slot})
      assert_broadcast "w:taken", %{slot: ^slot, by: ^uid}
      assert_push "w:taken", _
      assert_push "w:take_ok", %{slot: ^slot, item: ^item, coins: 3, balance: bal, where: "river"}
      assert bal == before + 3
      assert_push "inventory", %{items: [_ | _]}
      assert Economy.owned_quantity(uid, Map.fetch!(WorldItems.ids([item]), item)) >= 1

      # gone for everyone: a second player is told on joining, and can't have it
      s2 = join_world("rb-catch-2", w)
      assert_push "welcome", %{id: _uid2}
      assert_push "w:taken_list", %{slots: [^slot]}
      stand(s2, Riverbank.floater_pos(f, now(), cfg))
      push(s2, "w:catch", %{"slot" => slot})
      assert_push "w:take_refused", %{reason: "taken"}

      # something that can't be caught, and a slot not on the river
      Process.sleep(600)
      if plain = live_slot(false) do
        stand(s, Riverbank.floater_pos(Riverbank.floater(plain, cfg), now(), cfg))
        push(s, "w:catch", %{"slot" => plain})
        assert_push "w:take_refused", %{reason: "gone"}
        Process.sleep(600)
      end

      push(s, "w:catch", %{"slot" => div(now(), Riverbank.period_ms(cfg)) + 50})
      assert_push "w:take_refused", %{reason: "gone"}

      # a second catch the same day pays no coins
      Process.sleep(600)

      if other = other_live(slot) do
        stand(s, Riverbank.floater_pos(Riverbank.floater(other, cfg), now(), cfg))
        push(s, "w:catch", %{"slot" => other})
        assert_push "w:take_ok", %{slot: ^other, coins: 0}
      end

      # too soon after the last
      Process.sleep(600)
      push(s, "w:catch", %{"slot" => slot})
      assert_push "w:take_refused", %{reason: "taken"}
      push(s, "w:catch", %{"slot" => slot})
      assert_push "w:take_refused", %{reason: "too_soon"}
    end

    test "pick up what washed ashore at the Wash: standing by it, no coins" do
      w = seed_copy()
      s = join_world("rb-wash-1", w)
      assert_push "welcome", %{id: uid}
      cfg = current()
      slot = washed_slot()
      assert slot, "something lies at the Wash"
      f = Riverbank.floater(slot, cfg)
      spot = Enum.at(cfg["wash"]["spots"], f.spot)
      stand(s, 900, -100)
      push(s, "w:catch", %{"slot" => slot})
      assert_push "w:take_refused", %{reason: "away"}
      Process.sleep(600)
      before = Economy.balance(uid, "coins")
      stand(s, spot)
      push(s, "w:catch", %{"slot" => slot})
      assert_push "w:take_ok", %{slot: ^slot, coins: 0, where: "wash"}
      assert Economy.balance(uid, "coins") == before
    end

    test "drop a stick off the Brook Bridge: stamped and told to everyone, paced, only on the bridge" do
      w = seed_copy()
      s = join_world("rb-stick-1", w)
      assert_push "welcome", %{id: uid}
      bridge = core()["riverbank"]["brook"]["bridge"]
      stand(s, 300, -50)
      push(s, "w:stick", %{})
      assert_push "w:stick_refused", %{reason: "away"}
      stand(s, bridge)
      t0 = now()
      push(s, "w:stick", %{})
      assert_broadcast "w:stick", %{by: ^uid, at: at, seed: seed}
      assert at >= t0 - 5 and at <= now()
      assert is_integer(seed)
      push(s, "w:stick", %{})
      assert_push "w:stick_refused", %{reason: "too_soon"}
    end
  end
end
