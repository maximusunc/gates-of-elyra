defmodule Server.StillglassLivingTest do
  @moduledoc """
  STILLGLASS's "living by the lake" (docs/worlds/stillglass.md), read from the committed seed: the world kit pieces
  its spec switches on (the lake's own items, skipping stones to pick up, the listening steps and the looking stone
  to sit on, the silver feather), its own hook's pure rules (the reflected boat, held to the client's vectors; how a
  skip goes), then the channel on a copy of the real world: skip stones from a ledge (a stone taken each time, every
  skip told to the world, the first odd skip of the day paid once) and take the boat's lily while it is in.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, Economy, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Stillglass

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "stillglass" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "sg-#{System.unique_integer([:positive])}",
        name: "Stillglass copy",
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

  defp stand(s, [x, y]), do: stand(s, x, y)

  defp stand(s, x, y) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  @boat %{"moor_s" => 150, "cross_s" => 110, "offset_s" => 37}

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Server.Harvest.reset()
    :ok
  end

  describe "the seed" do
    test "the lake's own things, in Stillglass's own range" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ["sg_skip_stone", "sg_mirror_pebble", "sg_lily", "sg_silver_feather"]
      assert Enum.all?(items, &(&1.id in 1340..1359))
      assert WorldItems.pickup_items(core()) |> Map.keys() == ["sg_skip_stone"]
      assert length(core()["pickups"]) >= 14
    end

    test "the hook is found by the world's name" do
      assert Server.WorldHook.for_core(core()) == Stillglass
    end

    test "seats: five steps and the looking stone; and the feather is a small daily find" do
      ids = Enum.map(core()["seats"], & &1["id"])
      assert length(Enum.filter(ids, &String.starts_with?(&1, "sg_step_"))) == 5
      assert "sg_looking_stone" in ids
      [feather] = DailyFinds.config(core())
      assert feather.key == "sg_feather" and feather.coins == 3 and feather.item == "sg_silver_feather"
    end

    test "the spec's boat runs on the same clock as these tests" do
      assert Map.take(core()["stillglass"]["boat"], ["moor_s", "cross_s", "offset_s"]) == @boat
      assert length(core()["stillglass"]["boat"]["posts"]) == 2
      assert length(core()["stillglass"]["skip"]["ledges"]) == 3
    end
  end

  describe "pure rules" do
    test "the reflected boat: the client's vectors (tests/test_still_lake.gd)" do
      assert %{moored: 0, from: 0, to: 0} = Stillglass.boat_state(0, @boat)
      assert %{moored: -1, from: 0, to: 1, t: t0} = Stillglass.boat_state(113_000, @boat)
      assert t0 == 0.0
      assert %{moored: -1, from: 0, to: 1, t: 0.5} = Stillglass.boat_state(168_000, @boat)
      assert %{moored: 1, from: 1, to: 1} = Stillglass.boat_state(223_000, @boat)
      assert %{moored: -1, from: 1, to: 0, t: t1} = Stillglass.boat_state(373_000, @boat)
      assert t1 == 0.0
      assert %{moored: -1, from: 1, to: 0, t: 0.5} = Stillglass.boat_state(428_000, @boat)
      assert %{moored: 0} = Stillglass.boat_state(-1, @boat)
      assert %{moored: -1, from: 0, to: 1, t: t2} = Stillglass.boat_state(1_764_720_000_000, @boat)
      assert_in_delta t2, 47 / 110, 0.0001
      assert %{moored: 1} = Stillglass.boat_state(1_764_720_123_456, @boat)
      moored = Enum.count(0..519, fn s -> Stillglass.boat_state(s * 1000, @boat).moored >= 0 end)
      assert moored == 300
    end

    test "a skip: 3 to 8 hops, odd about one in four, always when sure" do
      outs = for seed <- 0..2399, do: Stillglass.skip_outcome(seed, false, 4)
      assert Enum.all?(outs, &(&1.hops in 3..8))
      odd = Enum.count(outs, & &1.odd)
      assert odd == 600
      assert Stillglass.skip_outcome(7, true, 4).odd
    end
  end

  describe "the channel" do
    test "skip stones from a ledge: one taken each time, seen by everyone, the first odd skip paid once" do
      w = seed_copy()
      s = join_world("sg-skip-1", w)
      assert_push "welcome", %{id: uid}
      [ledge | _] = core()["stillglass"]["skip"]["ledges"]

      # no stone yet
      stand(s, ledge["at"])
      push(s, "w:skip", %{"ledge" => 0})
      assert_push "w:skip_refused", %{reason: "no_stone"}

      {:ok, _} = Economy.grant_stack(uid, 1340, 6)
      Process.sleep(2_600)
      before = Economy.balance(uid, "coins")

      # a long way off: refused, nothing taken
      stand(s, 900, 900)
      push(s, "w:skip", %{"ledge" => 0})
      assert_push "w:skip_refused", %{reason: "away"}
      assert Economy.owned_quantity(uid, 1340) == 6

      stand(s, ledge["at"])
      odd? =
        Enum.reduce_while(1..4, false, fn n, _ ->
          Process.sleep(2_600)
          stand(s, ledge["at"])
          push(s, "w:skip", %{"ledge" => 0})
          assert_broadcast "w:skipped", %{by: ^uid, ledge: 0, hops: hops, odd: odd}
          assert hops in 3..8
          assert_push "w:skipped", _
          assert_push "inventory", %{items: _}
          assert Economy.owned_quantity(uid, 1340) == 6 - n
          if odd, do: {:halt, true}, else: {:cont, false}
        end)

      # by the third skip of a visit it is always odd until today's is given
      assert odd?
      assert_push "w:skip_gift", %{coins: 3, item: "sg_mirror_pebble", balance: bal}
      assert bal == before + 3
      assert Economy.owned_quantity(uid, 1341) == 1

      # a second odd skip the same day pays nothing more
      Process.sleep(2_600)
      push(s, "w:skip", %{"ledge" => 0})
      assert_broadcast "w:skipped", %{by: ^uid}
      refute_push "w:skip_gift", _, 300
      assert Economy.balance(uid, "coins") == before + 3

      # too soon after the last
      push(s, "w:skip", %{"ledge" => 0})
      assert_push "w:skip_refused", %{reason: "too_soon"}
    end

    test "the boat's lily: only while it lies at that post, standing by it, once a day" do
      w = seed_copy()
      s = join_world("sg-boat-1", w)
      assert_push "welcome", %{id: uid}
      boat = core()["stillglass"]["boat"]
      state = Stillglass.boat_state(System.system_time(:millisecond), boat)

      for k <- [0, 1], k != state.moored do
        stand(s, Enum.at(boat["posts"], k)["gift"])
        push(s, "w:boat_gift", %{"post" => k})
        assert_push "w:boat_gift_refused", %{reason: "gone"}
        Process.sleep(900)
      end

      if state.moored >= 0 do
        k = state.moored
        stand(s, 0, 900)
        push(s, "w:boat_gift", %{"post" => k})
        assert_push "w:boat_gift_refused", %{reason: "away"}
        Process.sleep(900)

        before = Economy.balance(uid, "coins")
        stand(s, Enum.at(boat["posts"], k)["gift"])
        push(s, "w:boat_gift", %{"post" => k})
        assert_push "w:boat_gift_ok", %{coins: 4, item: "sg_lily", balance: bal}
        assert bal == before + 4
        assert_push "inventory", %{items: [_ | _]}
        assert Economy.owned_quantity(uid, 1342) == 1
        Process.sleep(900)
        push(s, "w:boat_gift", %{"post" => k})
        assert_push "w:boat_gift_refused", %{reason: "given"}
      end
    end
  end
end
