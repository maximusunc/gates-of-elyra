defmodule Server.LingerlongLivingTest do
  @moduledoc """
  LINGERLONG's "living there" (docs/worlds/lingerlong.md), read from the committed seed: the world kit pieces the
  spec switches on (the one kit piece, the daily finds: the saved seat and the birthday cake, and nothing of
  Dozewood's set-up re-skinned), then the channel on a copy of the real world: take today's saved seat, and the cake
  when it's a birthday.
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

  defp stand(s, x, y) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  defp today, do: Integer.floor_div(System.os_time(:millisecond), 86_400_000)

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    :ok
  end

  describe "the seed" do
    test "the plaza's own thing, in Lingerlong's own range" do
      items = WorldItems.from_core(core())
      assert hd(Enum.map(items, & &1.key)) == "ll_cake_slice"
      assert Enum.all?(items, &(&1.id in 1200..1219))
      drinks = Enum.filter(items, &(&1.category == "drink"))
      assert length(drinks) == 6
      assert Server.WorldHook.for_core(core()) == Server.Worlds.Lingerlong
    end

    test "none of Dozewood's set-up, re-skinned: no lamps, bed or pickups" do
      assert Lamps.lamp_types(core()) == []
      refute Map.has_key?(core(), "pickups")
      refute Map.has_key?(core()["hangout"], "garden")
      assert core()["hangout"]["gestures"] == ["wave", "yawn"]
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
    test "take today's saved seat, and the cake on a birthday" do
      w = seed_copy()
      s = join_world("ll-1", w)
      assert_push "welcome", %{id: uid}

      seat = Enum.find(DailyFinds.config(core()), &(&1.key == "ll_saved_seat"))
      [spot] = DailyFinds.today(seat, today())
      [bx, by] = Enum.at(core()["hangout"]["daily_finds"] |> hd() |> Map.get("spots"), spot)
      before = Economy.balance(uid, "coins")
      Process.sleep(1_050)
      stand(s, bx, by + 6)
      push(s, "daily_find", %{"key" => "ll_saved_seat", "spot" => spot})
      assert_push "daily_find_ok", %{key: "ll_saved_seat", coins: 3, balance: bal}
      assert bal == before + 3

      cake = Enum.find(DailyFinds.config(core()), &(&1.key == "ll_birthday_cake"))
      [cx, cy] = core()["hangout"]["daily_finds"] |> Enum.at(1) |> Map.get("spots") |> hd()
      Process.sleep(1_050)
      stand(s, cx, cy + 6)
      push(s, "daily_find", %{"key" => "ll_birthday_cake", "spot" => 0})

      if DailyFinds.today(cake, today()) != [] do
        assert_push "daily_find_ok", %{key: "ll_birthday_cake", coins: 4}
        assert Economy.owned_quantity(uid, 1202) == 1
      else
        refute_push "daily_find_ok", %{key: "ll_birthday_cake"}
        assert Economy.owned_quantity(uid, 1202) == 0
      end
    end

    test "order a drink at the bar, pay for it (or not), and sip it sitting anywhere" do
      w = seed_copy()
      s = join_world("ll-bar-1", w)
      assert_push "welcome", %{id: uid}
      bar = Server.Worlds.Lingerlong.bar(core())
      special = Server.Worlds.Lingerlong.special(today(), bar)
      assert_push "w:bar_state", %{special: ^special}

      stand(s, 0, 400)
      push(s, "w:order", %{"key" => "ll_starfizz"})
      assert_push "w:order_refused", %{reason: "away"}

      Process.sleep(950)
      stand(s, -700, -14)
      push(s, "w:order", %{"key" => "nonsense"})
      assert_push "w:order_refused", %{reason: "unknown"}

      # broke: on the house
      bal = Economy.balance(uid, "coins")
      if bal > 0, do: {:ok, _} = Economy.sink_currency(uid, "coins", bal)
      push(s, "w:order", %{"key" => "ll_starfizz"})
      assert_push "w:order_ok", %{key: "ll_starfizz", paid: 0, balance: 0}
      [id] = for it <- WorldItems.from_core(core()), it.key == "ll_starfizz", do: it.id
      assert Economy.owned_quantity(uid, id) == 1
      assert id in Server.Hotbar.slots(uid)

      # with coins: the price (a coin less if it's today's special)
      {:ok, _} = Economy.grant_currency(uid, "coins", 10)
      Process.sleep(950)
      push(s, "w:order", %{"key" => "ll_dusk_cordial"})
      price = if special == "ll_dusk_cordial", do: 1, else: 2
      assert_push "w:order_ok", %{key: "ll_dusk_cordial", paid: ^price}
      assert Economy.balance(uid, "coins") == 10 - price

      # sip it: the drink by its key, the last one leaves the hotbar
      push(s, "sip_tea", %{"item" => "ll_starfizz"})
      assert_push "tea_sipped", %{left: 0, item: "ll_starfizz"}
      refute id in Server.Hotbar.slots(uid)
      Process.sleep(2_600)
      push(s, "sip_tea", %{"item" => "ll_cake_slice"})
      assert_push "tea_refused", %{act: "sip", reason: "not_enough"}
    end
  end
end
