defmodule Server.SteamhollowTest do
  @moduledoc """
  LIVING IN STEAMHOLLOW (docs/worlds/steamhollow.md), from the committed seed: the village's one item (the lost glass
  bell), the way-lights (the kit's lamps), the lost bell (the kit's daily find), and the world's own hook
  (`Server.Worlds.Steamhollow`): ringing the fog bell for everyone. The Grand Soak, hearing each other and the steam
  are client-side (being seated is a pure function of standing on a seat), so nothing of them is here.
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
  defp bell, do: core()["sh_life"]["fog_bell"]

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Lamps.reset()
    :ok
  end

  describe "the seed" do
    test "one item of its own, the lost glass bell; nothing to pick up, no tea, no fire, no chimes" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.id) == [1323]
      assert Enum.map(items, & &1.key) == ["sh_glass_bell"]
      assert WorldItems.pickup_items(core()) == %{}
      assert {:ok, _} = WorldItems.check_unique(Server.Seeds.seed_cores())
      h = core()["hangout"]
      for k <- ["fire", "gestures", "hum", "chimes", "tea"], do: refute(Map.has_key?(h, k))
      assert (core()["pickups"] || []) == []
    end

    test "the way-lights stay lit ten minutes" do
      lamps = Lamps.lamps(core())
      assert map_size(lamps) == 15
      assert Map.has_key?(lamps, "sh_toro_0") and Map.has_key?(lamps, "cedar_toro_0")
      assert Lamps.warm_ms(core()) == 600_000
    end

    test "one daily find, the lost bell, one spot a day" do
      [lost] = DailyFinds.config(core())
      assert lost.key == "lost_bell" and lost.coins == 4 and lost.item == "sh_glass_bell"
      for day <- 20_786..20_800, do: assert([_] = DailyFinds.today(lost, day))
    end

    test "the hook is found by the world's name, and the bell's frame stands where the spec says" do
      assert Server.WorldHook.for_core(core()) == Server.Worlds.Steamhollow
      [bx, by] = bell()["at"]
      [fx, fy] = prop("sh_fog_bell_frame")["position"]
      assert abs(bx - fx) < 1 and abs(by - fy) < 40
    end
  end

  describe "the channel" do
    test "ring the fog bell: everyone hears it; not from afar, not twice at once" do
      w = seed_world()
      s = join_world("steam-1", w)
      assert_push "welcome", %{id: uid}
      [bx, by] = bell()["at"]

      stand(s, bx + 400, by)
      push(s, "w:ring", %{})
      assert_push "w:ring_refused", %{reason: "away"}

      stand(s, bx + 20, by + 10)
      push(s, "w:ring", %{})
      assert_broadcast "w:rang", %{by: ^uid}
      assert_push "w:rang", _

      push(s, "w:ring", %{})
      assert_push "w:ring_refused", %{reason: "too_soon"}
    end

    test "a friend hears it too" do
      w = seed_world()
      s1 = join_world("steam-2", w)
      assert_push "welcome", %{id: uid}
      _s2 = join_world("steam-3", w)
      [bx, by] = bell()["at"]
      stand(s1, bx, by + 20)
      push(s1, "w:ring", %{})
      assert_broadcast "w:rang", %{by: ^uid}
    end

    test "light a way-light for everyone" do
      w = seed_world()
      s = join_world("steam-4", w)
      assert_push "lamps", %{warm_ms: 600_000}
      stand(s, prop("sh_toro_3")["position"])
      push(s, "light_lamp", %{"id" => "sh_toro_3"})
      assert_push "lamp_lit", %{id: "sh_toro_3", left_ms: 600_000}
    end

    test "today's lost bell: four coins and the glass bell, once a day" do
      w = seed_world()
      s = join_world("steam-5", w)
      assert_push "welcome", %{id: uid}
      [lost] = DailyFinds.config(core())
      [spot] = DailyFinds.today(lost, Server.DayClock.today())
      f = Enum.find(core()["hangout"]["daily_finds"], &(&1["key"] == "lost_bell"))
      stand(s, Enum.at(f["spots"], spot))
      push(s, "daily_find", %{"key" => "lost_bell", "spot" => spot})
      assert_push "daily_find_ok", %{key: "lost_bell", coins: 4, item: "sh_glass_bell", count: 1}
      assert Economy.owned_quantity(uid, 1323) == 1
      Process.sleep(1_050)
      push(s, "daily_find", %{"key" => "lost_bell", "spot" => spot})
      assert_push "daily_find_refused", %{reason: "given"}
    end
  end
end
