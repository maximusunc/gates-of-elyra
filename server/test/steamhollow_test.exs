defmodule Server.SteamhollowTest do
  @moduledoc """
  LIVING IN STEAMHOLLOW (docs/worlds/steamhollow.md), from the committed seed: the village's own items, the stone
  lanterns, the kettle at the foot bath, and the two daily finds (a basket of spring eggs, and the lost glass bell).
  All of it is the world kit's; this holds the seed to it, then plays a little of it through the channel.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, Economy, Lamps, UserSocket, WorldItems, Worlds}

  defp core do
    {_, c} = Enum.find(Server.Seeds.seed_cores(), fn {_slug, c} -> c["world_id"] == "steamhollow" end)
    c
  end

  defp seed_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "steam-#{System.unique_integer([:positive])}",
        name: "Steamhollow",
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

  defp prop(id), do: Enum.find(core()["props"], &(&1["id"] == id))

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Server.Tea.seed_definitions()
    Server.Harvest.reset()
    Lamps.reset()
    :ok
  end

  describe "the seed" do
    test "the village's four items: its own ids and keys, unique across every world" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.id) == [1320, 1321, 1322, 1323]
      assert Enum.all?(items, &String.starts_with?(&1.key, "sh_"))
      assert WorldItems.pickup_items(core()) == %{"sh_yuzu" => 1320, "sh_tea_sprig" => 1321}
      assert {:ok, _} = WorldItems.check_unique(Server.Seeds.seed_cores())
    end

    test "the stone lanterns stay warm ten minutes" do
      lamps = Lamps.lamps(core())
      assert map_size(lamps) == 15
      assert Map.has_key?(lamps, "sh_toro_0") and Map.has_key?(lamps, "cedar_toro_0")
      assert Lamps.warm_ms(core()) == 600_000
    end

    test "two daily finds, one spot a day each, small rewards" do
      [eggs, bell] = DailyFinds.config(core())
      assert eggs.key == "spring_eggs" and eggs.coins == 3 and eggs.item == "sh_spring_egg"
      assert bell.key == "lost_bell" and bell.coins == 4 and bell.item == "sh_glass_bell"
      for f <- [eggs, bell], day <- 20_786..20_800 do
        assert [_] = DailyFinds.today(f, day)
      end
    end
  end

  describe "the channel" do
    test "pick a yuzu and some wild tea, and brew a cup at the foot bath's kettle" do
      w = seed_world()
      s = join_world("steam-1", w)
      assert_push "welcome", %{id: uid}
      [yuzu, sprig] =
        for kind <- ["sh_yuzu", "sh_tea_sprig"], do: Enum.find(core()["pickups"], &(&1["kind"] == kind))

      stand(s, yuzu["position"])
      push(s, "gather", %{"id" => yuzu["id"]})
      assert_push "harvest_got", %{key: "sh_yuzu", total: 1}
      Process.sleep(1_050)
      stand(s, sprig["position"])
      push(s, "gather", %{"id" => sprig["id"]})
      assert_push "harvest_got", %{key: "sh_tea_sprig", total: 1}

      [kx, ky] = core()["hangout"]["tea"]["kettle"]
      stand(s, kx, ky + 20)
      push(s, "brew_tea", %{})
      assert_push "tea_brewed", %{cups: 1}
      assert Economy.owned_quantity(uid, 1320) == 0
      assert Economy.owned_quantity(uid, 1321) == 0
    end

    test "light a stone lantern for everyone" do
      w = seed_world()
      s = join_world("steam-2", w)
      assert_push "lamps", %{warm_ms: 600_000}
      stand(s, prop("sh_toro_3")["position"])
      push(s, "light_lamp", %{"id" => "sh_toro_3"})
      assert_push "lamp_lit", %{id: "sh_toro_3", left_ms: 600_000}
    end

    test "today's spring eggs: three coins and an egg, once a day" do
      w = seed_world()
      s = join_world("steam-3", w)
      assert_push "welcome", %{id: uid}
      [eggs, _] = DailyFinds.config(core())
      day = Server.DayClock.today()
      [spot] = DailyFinds.today(eggs, day)
      f = Enum.find(core()["hangout"]["daily_finds"], &(&1["key"] == "spring_eggs"))
      stand(s, Enum.at(f["spots"], spot))
      push(s, "daily_find", %{"key" => "spring_eggs", "spot" => spot})
      assert_push "daily_find_ok", %{key: "spring_eggs", coins: 3, item: "sh_spring_egg", count: 1}
      assert Economy.owned_quantity(uid, 1322) == 1
      Process.sleep(1_050)
      push(s, "daily_find", %{"key" => "spring_eggs", "spot" => spot})
      assert_push "daily_find_refused", %{reason: "given"}
    end
  end
end
