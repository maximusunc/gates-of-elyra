defmodule Server.UnderrootLivingTest do
  @moduledoc """
  LIVING IN UNDERROOT (docs/worlds/underroot.md), from the committed seed: the caves' own items (pebbles, a seed-cake,
  a thimble lantern), the cave pebbles to pick up, the cairns on Cairn Row (the kit's bed, made of pebbles), and the two
  daily finds (the seed-cake on the step of whichever small folk are home, and the thimble lanterns, only on a
  Lamplight night, one day in seven). All of it is the world kit's; this holds the seed to it, then plays a little of it
  through the channel.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, Economy, UserSocket, WorldItems, Worlds}

  defp core do
    {_slug, c} = Enum.find(Server.Seeds.seed_cores(), fn {_slug, c} -> c["world_id"] == "underroot" end)
    c
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "ur-#{System.unique_integer([:positive])}",
        name: "Underroot copy",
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
    Server.GardenBed.reset()
    :ok
  end

  describe "the seed" do
    test "the caves' three items, in Underroot's own range, unique across every world" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ["ur_pebble", "ur_seed_cake", "ur_thimble_lantern"]
      assert Enum.map(items, & &1.id) == [1400, 1401, 1402]
      assert WorldItems.pickup_items(core()) == %{"ur_pebble" => 1400}
      assert {:ok, _} = WorldItems.check_unique(Server.Seeds.seed_cores())
    end

    test "Cairn Row: nine flat stones, a cairn is two pebbles" do
      bed = Server.Garden.bed(core())
      assert length(bed.spots) == 9
      assert bed.herbs == 2
      assert bed.seed_items == ["ur_pebble"]
    end

    test "the small folk are home one door a day; the lanterns come out one night in seven" do
      [folk, lamps] = DailyFinds.config(core())
      assert folk.key == "small_folk" and folk.coins == 3 and folk.item == "ur_seed_cake"
      assert lamps.key == "lamplight" and lamps.coins == 4 and lamps.item == "ur_thimble_lantern"

      for day <- 20_790..20_810, do: assert([_] = DailyFinds.today(folk, day))

      for block <- 2_970..2_990 do
        lit = Enum.count(0..6, fn d -> DailyFinds.today(lamps, block * 7 + d) != [] end)
        assert lit == 1
      end
    end
  end

  describe "the channel" do
    test "pick up pebbles, stack a cairn on Cairn Row, take today's seed-cake once" do
      w = seed_copy()
      s = join_world("ur-1", w)
      assert_push "welcome", %{id: uid}

      [p1, p2] = core()["pickups"] |> Enum.filter(&(&1["kind"] == "ur_pebble")) |> Enum.take(2)
      stand(s, p1["position"])
      push(s, "gather", %{"id" => p1["id"]})
      assert_push "harvest_got", %{key: "ur_pebble", total: 1}
      Process.sleep(1_050)
      stand(s, p2["position"])
      push(s, "gather", %{"id" => p2["id"]})
      assert_push "harvest_got", %{key: "ur_pebble", total: 2}
      assert Economy.owned_quantity(uid, 1400) == 2

      [sx, sy] = hd(core()["hangout"]["garden"]["spots"])
      stand(s, sx, sy + 10)
      push(s, "plant_seed", %{"spot" => 0})
      assert_push "garden", %{full: false, plots: [%{spot: 0}]}
      assert Economy.owned_quantity(uid, 1400) == 0

      [folk, _] = DailyFinds.config(core())
      [spot] = DailyFinds.today(folk, today())
      f = Enum.find(core()["hangout"]["daily_finds"], &(&1["key"] == "small_folk"))
      before = Economy.balance(uid, "coins")
      Process.sleep(1_050)
      stand(s, Enum.at(f["spots"], spot))
      push(s, "daily_find", %{"key" => "small_folk", "spot" => spot})
      assert_push "daily_find_ok", %{key: "small_folk", coins: 3, item: "ur_seed_cake", balance: bal}
      assert bal == before + 3
      assert Economy.owned_quantity(uid, 1401) == 1
      Process.sleep(1_050)
      push(s, "daily_find", %{"key" => "small_folk", "spot" => spot})
      assert_push "daily_find_refused", %{reason: "given"}
    end
  end
end
