defmodule Server.NocthollowTest do
  @moduledoc """
  LIVING IN NOCTHOLLOW (docs/worlds/nocthollow.md): the committed seed's world-kit blocks, read by the server's own
  rules, then the channel on the real spec: gathering starmoss, waking a waylight, today's star-mote paid once a day,
  and the mere-drop out only on a bright night (the same DayClock rule the client uses for the Mere's lily-lights).
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, DayClock, Economy, Lamps, UserSocket, WorldItems, Worlds}

  @bright_rule %{"mode" => "rotate", "per_day" => 1, "occasional" => %{"every" => 6, "salt" => 17}}

  defp core do
    {"nocthollow", core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "nocthollow" end)
    core
  end

  defp seed_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "nh-#{System.unique_integer([:positive])}",
        name: "Nocthollow",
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

  defp stand(s, [x, y]) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  defp find(key), do: Enum.find(DailyFinds.config(core()), &(&1.key == key))

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Server.Harvest.reset()
    Lamps.reset()
    Server.GardenBed.reset()
    :ok
  end

  describe "the seed" do
    test "its own items, in its own id range, and what you pick up" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ~w(nh_starmoss nh_glowspore nh_crystal_sliver nh_stardust nh_mere_drop)
      assert Enum.all?(items, &(&1.id in 1260..1279))
      assert WorldItems.pickup_items(core()) == %{"nh_starmoss" => 1260, "nh_glowspore" => 1261, "nh_crystal_sliver" => 1262}
      assert {:ok, _} = WorldItems.check_unique(Server.Seeds.seed_cores())
    end

    test "the waylights are its lamps, and the star-bed takes what you gather" do
      assert Lamps.lamp_types(core()) == ["nh_waylight"]
      assert map_size(Lamps.lamps(core())) == 24
      garden = core()["hangout"]["garden"]
      assert garden["seed_items"] == ~w(nh_starmoss nh_glowspore nh_crystal_sliver)
      assert length(garden["spots"]) == 9
    end

    test "the star-mote is out somewhere every day; the mere-drop only on a bright night" do
      mote = find("star_mote")
      drop = find("mere_drop")
      assert mote.coins == 3 and mote.item == "nh_stardust"
      assert drop.coins == 4 and drop.item == "nh_mere_drop"

      for day <- 20_700..20_900 do
        assert length(DailyFinds.today(mote, day)) == 1
        bright = DayClock.pick(day, 1, @bright_rule) != []
        assert DailyFinds.today(drop, day) != [] == bright
      end

      # exactly one bright night in each block of six days
      for block <- 3450..3480 do
        assert Enum.count(0..5, fn k -> DayClock.pick(block * 6 + k, 1, @bright_rule) != [] end) == 1
      end
    end
  end

  describe "the channel" do
    test "gather starmoss, and wake a waylight" do
      w = seed_world()
      s = join_world("nh-1", w)
      assert_push "welcome", %{id: uid}
      assert_push "lamps", %{lit: []}

      moss = Enum.find(core()["pickups"], &(&1["kind"] == "nh_starmoss"))
      stand(s, moss["position"])
      push(s, "gather", %{"id" => moss["id"]})
      assert_push "harvest_got", %{key: "nh_starmoss", total: 1}
      assert Economy.owned_quantity(uid, 1260) == 1

      {id, {x, y}} = Lamps.lamps(core()) |> Enum.sort() |> hd()
      stand(s, [x + 10, y])
      push(s, "light_lamp", %{"id" => id})
      assert_push "lamp_lit", %{id: ^id}
    end

    test "today's star-mote pays once a day; the mere-drop only when the Mere is bright" do
      w = seed_world()
      s = join_world("nh-2", w)
      assert_push "welcome", %{id: uid}
      before = Economy.balance(uid, "coins")
      day = DayClock.today()

      mote = find("star_mote")
      [spot] = DailyFinds.today(mote, day)
      stand(s, Enum.at(mote.spots, spot) |> Tuple.to_list())
      push(s, "daily_find", %{"key" => "star_mote", "spot" => spot})
      assert_push "daily_find_ok", %{key: "star_mote", coins: 3, item: "nh_stardust", balance: bal}
      assert bal == before + 3
      assert Economy.owned_quantity(uid, 1263) == 1
      Process.sleep(1_050)
      push(s, "daily_find", %{"key" => "star_mote", "spot" => spot})
      assert_push "daily_find_refused", %{reason: "given"}
      Process.sleep(1_050)

      drop = find("mere_drop")
      stand(s, Enum.at(drop.spots, 0) |> Tuple.to_list())
      push(s, "daily_find", %{"key" => "mere_drop", "spot" => 0})

      case DailyFinds.today(drop, day) do
        [] ->
          assert_push "daily_find_refused", %{key: "mere_drop", reason: "not_today"}

        [live] ->
          if live == 0 do
            assert_push "daily_find_ok", %{key: "mere_drop", coins: 4}
          else
            assert_push "daily_find_refused", %{key: "mere_drop"}
          end
      end
    end
  end
end
