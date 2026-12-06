defmodule Server.ThimblewickLivingTest do
  @moduledoc """
  THIMBLEWICK's "living in the garden" (docs/worlds/thimblewick.md), read from the committed seed: the kit pieces its
  spec switches on (the garden's own items, dandelion clocks to pick up, the saucer's seats, the teaspoon as the
  kit's lamp state) and no fire, chimes, bed or daily find; its hook's pure rule (today's lost thing, held to the
  client's vectors); the picnic's places and things, and the garden's sounds (every file there, quiet); then the channel on a copy of the real world: a newcomer told whether today's thing is theirs,
  taking it (by today's gap, once a day), stirring the tea, and blowing a clock (one taken, everyone told).
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, Economy, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Thimblewick

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "thimblewick" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "tw-#{System.unique_integer([:positive])}",
        name: "Thimblewick copy",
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

  defp mouth(gap_id) do
    Enum.find(core()["secret"]["reveal"]["gaps"], &(&1["id"] == gap_id))["mouth"]
  end

  # [day, gap index, thing index]: the same vectors as gates-of-elyra/tests/test_tw_garden.gd
  @vectors [[0, 0, 6], [1, 1, 1], [2, 2, 4], [3, 3, 2], [20425, 1, 5], [20426, 2, 3], [20427, 0, 4],
            [20428, 2, 6], [20429, 3, 5], [20430, 1, 2], [20431, 0, 1], [20432, 1, 0]]

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Server.Harvest.reset()
    :ok
  end

  describe "the seed" do
    test "the garden's own things, in Thimblewick's own range" do
      items = WorldItems.from_core(core())
      assert length(items) == 8
      assert Enum.all?(items, &(&1.id in 1380..1399 and String.starts_with?(&1.key, "tw_")))
      assert WorldItems.pickup_items(core()) |> Map.keys() == ["tw_clock"]
      assert length(core()["pickups"]) >= 12
    end

    test "the hook is found by the world's name" do
      assert Server.WorldHook.for_core(core()) == Thimblewick
    end

    test "seats on the saucer and at the picnic, the teaspoon is the lamp, and no fire, chimes, bed or daily find" do
      ids = Enum.map(core()["seats"], & &1["id"])
      assert Enum.count(ids, &String.starts_with?(&1, "tw_saucer_")) == 6
      assert Enum.count(ids, &String.starts_with?(&1, "tw_picnic_")) == 4
      assert length(ids) == 10
      assert core()["hangout"]["lamps"]["types"] == ["tw_teaspoon"]
      assert Enum.any?(core()["props"], &(&1["type"] == "tw_teaspoon"))
      refute Map.has_key?(core()["hangout"], "fire")
      refute Map.has_key?(core()["hangout"], "chimes")
      refute Map.has_key?(core()["hangout"], "garden")
      assert DailyFinds.config(core()) == []
    end

    test "the picnic: its places, its things on the handkerchief, and nothing for the server to hold" do
      picnic = core()["thimblewick"]["picnic"]
      seat_ids = Enum.map(core()["seats"], & &1["id"])
      assert Enum.all?(picnic["seats"], &(&1 in seat_ids))
      types = Enum.map(core()["props"], & &1["type"])
      for t <- ["tw_hanky", "tw_crumb", "tw_cordial_cap", "tw_anthill"], do: assert(t in types)
      assert length(picnic["readings"]) == 8
      # it pays nothing and keeps nothing: no hook event, no daily find, no new item
      assert length(WorldItems.from_core(core())) == 8
      refute Map.has_key?(core()["hangout"], "gestures")
    end

    test "the garden's sounds: every file is there, and they sit well under the music" do
      sounds = core()["thimblewick"]["sounds"]
      root = Path.expand("../../gates-of-elyra", __DIR__)

      for {_kind, %{"files" => files} = c} <- sounds do
        for f <- files do
          assert File.exists?(Path.join(root, String.replace_prefix(f, "res://", ""))), f
        end

        for db <- List.wrap(c["db"]), do: assert(db <= -20)
      end

      assert core()["music"]["volume_db"] == -22
    end

    test "today's thing comes over an ordinary gap, never the thimble's" do
      lost = core()["thimblewick"]["lost"]
      refute "gap_thread" in lost["gaps"]
      assert Enum.all?(lost["things"], &(&1["key"] in Enum.map(WorldItems.from_core(core()), fn i -> i.key end)))
    end
  end

  describe "pure rules" do
    test "today's lost thing: the client's vectors" do
      lost = core()["thimblewick"]["lost"]

      for [day, g, t] <- @vectors do
        assert %{gap_index: ^g, thing: ^t, gap: gap, key: key} = Thimblewick.lost_today(day, lost)
        assert gap == Enum.at(lost["gaps"], g)
        assert key == Enum.at(lost["things"], t)["key"]
      end

      assert Thimblewick.lost_today(5, %{}) == nil
    end
  end

  describe "the channel" do
    test "today's thing: told on joining, taken by today's gap, once a day" do
      w = seed_copy()
      s = join_world("tw-lost-1", w)
      assert_push "welcome", %{id: uid}
      assert_push "w:lost_state", %{given: false}
      today = Thimblewick.lost_today(Server.DayClock.today(), core()["thimblewick"]["lost"])
      item_id = Map.get(WorldItems.ids([today.key]), today.key)

      # far from today's gap: refused
      stand(s, 0, 1100)
      stand(s, 1500, 1100)
      push(s, "w:lost_take", %{})
      assert_push "w:lost_refused", %{reason: "away"}
      Process.sleep(900)

      before = Economy.balance(uid, "coins")
      [mx, my] = mouth(today.gap)
      stand(s, mx + 30, my + 120)
      push(s, "w:lost_take", %{})
      assert_push "w:lost_ok", %{coins: 3, item: key, balance: bal}
      assert key == today.key
      assert bal == before + 3
      assert_push "inventory", %{items: [_ | _]}
      assert Economy.owned_quantity(uid, item_id) == 1

      Process.sleep(900)
      push(s, "w:lost_take", %{})
      assert_push "w:lost_refused", %{reason: "given"}
      assert Economy.balance(uid, "coins") == before + 3

      # a second visit is told it's had today's
      s2 = join_world("tw-lost-1", w)
      assert_push "w:lost_state", %{given: true}
      _ = s2
    end

    test "a dandelion clock: picked up, then blown for everyone (one taken), paced" do
      w = seed_copy()
      s = join_world("tw-wish-1", w)
      assert_push "welcome", %{id: uid}
      clock = Map.get(WorldItems.ids(["tw_clock"]), "tw_clock")
      [pk | _] = core()["pickups"]
      stand(s, pk["position"])

      push(s, "w:blow", %{})
      assert_push "w:blow_refused", %{reason: "no_clock"}
      Process.sleep(3_100)

      push(s, "gather", %{"id" => pk["id"]})
      Process.sleep(200)
      assert Economy.owned_quantity(uid, clock) == 1

      push(s, "w:blow", %{})
      assert_broadcast "w:blown", %{by: ^uid, x: x, y: y}
      assert_in_delta x, Enum.at(pk["position"], 0), 1
      assert_in_delta y, Enum.at(pk["position"], 1), 1
      assert Economy.owned_quantity(uid, clock) == 0

      push(s, "w:blow", %{})
      assert_push "w:blow_refused", %{reason: "too_soon"}
    end

    test "the teaspoon: a stir is the lamp kit's, told to everyone" do
      w = seed_copy()
      s = join_world("tw-stir-1", w)
      assert_push "welcome", %{id: _uid}
      spoon = Enum.find(core()["props"], &(&1["type"] == "tw_teaspoon"))
      stand(s, spoon["position"])
      push(s, "light_lamp", %{"id" => spoon["id"]})
      assert_broadcast "lamp_lit", %{id: "tw_teaspoon", left_ms: left}
      assert left > 140_000 and left <= 150_000
    end
  end
end
