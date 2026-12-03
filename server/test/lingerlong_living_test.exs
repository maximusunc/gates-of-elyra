defmodule Server.LingerlongLivingTest do
  @moduledoc """
  LINGERLONG's "living there" (docs/worlds/lingerlong.md), read from the committed seed: the world kit pieces the
  spec switches on (the plaza's own items and pickups, the prisms, the Nobodies' vases, the saved seat and the
  birthday cake), then the channel on a copy of the real world: pick a blossom, turn a prism, put flowers in a vase
  and take today's saved seat.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, Economy, Lamps, UserSocket, WorldItems, Worlds}

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "lingerlong" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "ll-#{System.unique_integer([:positive])}",
        name: "Lingerlong copy",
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
    test "the plaza's own things, in Lingerlong's own range" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ["ll_frangipani", "ll_jasmine", "ll_cake_slice"]
      assert Enum.all?(items, &(&1.id in 1200..1219))
      picks = WorldItems.pickup_items(core())
      assert Map.keys(picks) |> Enum.sort() == ["ll_frangipani", "ll_jasmine"]
      assert length(core()["pickups"]) >= 20
    end

    test "eleven prisms, throwing colour for ten minutes" do
      assert Lamps.lamp_types(core()) == ["ll_prism_rose", "ll_prism_mint", "ll_prism_lilac", "ll_prism_gold"]
      assert map_size(Lamps.lamps(core())) == 11
      assert Lamps.warm_ms(core()) == 600_000
    end

    test "the Nobodies' vases take blossoms and jasmine" do
      bed = Server.Garden.bed(core())
      assert length(bed.spots) == 8
      assert bed.seed_items == ["ll_frangipani", "ll_jasmine"]
      assert bed.kinds == ["peony", "sweet_pea", "ranunculus", "hydrangea", "freesia"]
    end

    test "the saved seat every day, the birthday cake about one day in eight" do
      finds = DailyFinds.config(core())
      assert Enum.map(finds, & &1.key) == ["ll_saved_seat", "ll_birthday_cake"]
      assert Enum.all?(finds, &(&1.coins in 3..5))
      seat = Enum.find(finds, &(&1.key == "ll_saved_seat"))
      cake = Enum.find(finds, &(&1.key == "ll_birthday_cake"))
      assert cake.item == "ll_cake_slice"
      for d <- 20_800..20_879, do: assert(length(DailyFinds.today(seat, d)) == 1)
      # exactly one birthday in every block of eight days
      for block <- 2600..2609 do
        days = for d <- (block * 8)..(block * 8 + 7), DailyFinds.today(cake, d) != [], do: d
        assert length(days) == 1
      end
    end
  end

  describe "the channel" do
    test "pick a blossom, turn a prism, fill a vase, take today's saved seat" do
      w = seed_copy()
      s = join_world("ll-1", w)
      assert_push "welcome", %{id: uid}
      assert_push "lamps", %{warm_ms: 600_000}

      bloom = Enum.find(core()["pickups"], &(&1["kind"] == "ll_frangipani"))
      stand(s, bloom["position"])
      push(s, "gather", %{"id" => bloom["id"]})
      assert_push "harvested", %{left_ms: 300_000}
      assert_push "harvest_got", %{key: "ll_frangipani", total: 1}
      assert Economy.owned_quantity(uid, 1200) == 1

      prism = Enum.find(core()["props"], &String.starts_with?(&1["type"], "ll_prism_"))
      [px, py] = prism["position"]
      stand(s, px + 10, py + 10)
      push(s, "light_lamp", %{"id" => prism["id"]})
      assert_push "lamp_lit", %{left_ms: 600_000}

      {:ok, _} = Economy.grant_stack(uid, 1201, 1)
      [vx, vy] = hd(core()["hangout"]["garden"]["spots"])
      stand(s, vx, vy + 10)
      push(s, "plant_seed", %{"spot" => 0})
      assert_push "garden", %{full: false, plots: [%{spot: 0}]}
      assert Economy.owned_quantity(uid, 1200) + Economy.owned_quantity(uid, 1201) == 0

      seat = Enum.find(DailyFinds.config(core()), &(&1.key == "ll_saved_seat"))
      [spot] = DailyFinds.today(seat, today())
      [bx, by] = Enum.at(core()["hangout"]["daily_finds"] |> hd() |> Map.get("spots"), spot)
      before = Economy.balance(uid, "coins")
      Process.sleep(1_050)
      stand(s, bx, by + 6)
      push(s, "daily_find", %{"key" => "ll_saved_seat", "spot" => spot})
      assert_push "daily_find_ok", %{key: "ll_saved_seat", coins: 3, balance: bal}
      assert bal == before + 3
    end
  end
end
