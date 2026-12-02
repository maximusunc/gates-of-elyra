defmodule Server.EbbmereLivingTest do
  @moduledoc """
  EBBMERE's "living on the flats" (docs/worlds/ebbmere.md), read from the committed seed: the world kit pieces the
  spec switches on (the flats' own items and pickups, the waymark lanterns, the dune bed, the strand bottle and the
  sea-glass), then the channel on a copy of the real world: pick up a cockle, light a waymark, plant in the dune bed
  with things from the flats, and open today's bottle.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, Economy, Lamps, UserSocket, WorldItems, Worlds}

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "ebbmere" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "ebb-#{System.unique_integer([:positive])}",
        name: "Ebbmere copy",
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

  defp today, do: Integer.floor_div(System.os_time(:millisecond), 86_400_000)

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Server.Harvest.reset()
    Lamps.reset()
    Server.GardenBed.reset()
    :ok
  end

  describe "the seed" do
    test "the flats' own things, in Ebbmere's own range" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ["eb_cockle", "eb_sea_pink", "eb_samphire", "eb_sea_glass"]
      assert Enum.all?(items, &(&1.id in 1080..1099))
      picks = WorldItems.pickup_items(core())
      assert Map.keys(picks) |> Enum.sort() == ["eb_cockle", "eb_samphire", "eb_sea_pink"]
      kinds = core()["pickups"] |> Enum.map(& &1["kind"]) |> Enum.uniq() |> Enum.sort()
      assert kinds == ["eb_cockle", "eb_samphire", "eb_sea_pink"]
      assert length(core()["pickups"]) >= 25
    end

    test "the Lamplighters' Way: waymark lanterns, warm for six minutes" do
      assert Lamps.lamp_types(core()) == ["eb_waymark"]
      assert map_size(Lamps.lamps(core())) == 13
      assert Lamps.warm_ms(core()) == 360_000
    end

    test "the dune bed takes things from the flats as seed" do
      bed = Server.Garden.bed(core())
      assert length(bed.spots) == 9
      assert bed.seed_items == ["eb_sea_pink", "eb_samphire", "eb_cockle"]
      assert bed.kinds == ["thrift", "sea_holly", "horned_poppy", "sea_kale", "bindweed"]
    end

    test "the strand bottle and the sea-glass: a few coins once a UTC day" do
      finds = DailyFinds.config(core())
      assert Enum.map(finds, & &1.key) == ["eb_bottle", "eb_glass"]
      assert Enum.all?(finds, &(&1.coins in 2..5))
      glass = Enum.find(finds, &(&1.key == "eb_glass"))
      assert glass.item == "eb_sea_glass"
      for f <- finds, do: assert(DailyFinds.today(f, today()) != [])
    end
  end

  describe "the channel" do
    test "pick up a cockle, light a waymark, plant in the dune bed, open today's bottle" do
      w = seed_copy()
      s = join_world("ebb-1", w)
      assert_push "welcome", %{id: uid}
      assert_push "lamps", %{warm_ms: 360_000}

      cockle = Enum.find(core()["pickups"], &(&1["kind"] == "eb_cockle"))
      stand(s, cockle["position"])
      push(s, "gather", %{"id" => cockle["id"]})
      assert_push "harvested", %{left_ms: 360_000}
      assert_push "harvest_got", %{key: "eb_cockle", total: 1}
      assert Economy.owned_quantity(uid, 1080) == 1

      mark = Enum.find(core()["props"], &(&1["type"] == "eb_waymark"))
      [mx, my] = mark["position"]
      stand(s, mx + 10, my + 10)
      push(s, "light_lamp", %{"id" => mark["id"]})
      assert_push "lamp_lit", %{left_ms: 360_000}

      {:ok, _} = Economy.grant_stack(uid, 1081, 1)
      [sx, sy] = hd(core()["hangout"]["garden"]["spots"])
      stand(s, sx, sy + 10)
      push(s, "plant_seed", %{"spot" => 0})
      assert_push "garden", %{full: false, plots: [%{spot: 0}]}
      assert Economy.owned_quantity(uid, 1080) + Economy.owned_quantity(uid, 1081) == 0

      bottle = Enum.find(DailyFinds.config(core()), &(&1.key == "eb_bottle"))
      [spot | _] = DailyFinds.today(bottle, today())
      [bx, by] = Enum.at(core()["hangout"]["daily_finds"] |> hd() |> Map.get("spots"), spot)
      before = Economy.balance(uid, "coins")
      Process.sleep(1_050)
      stand(s, bx, by + 6)
      push(s, "daily_find", %{"key" => "eb_bottle", "spot" => spot})
      assert_push "daily_find_ok", %{key: "eb_bottle", coins: 3, balance: bal}
      assert bal == before + 3
    end
  end
end
