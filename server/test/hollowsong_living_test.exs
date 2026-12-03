defmodule Server.HollowsongLivingTest do
  @moduledoc """
  HOLLOWSONG's "living in the canyon" (docs/worlds/hollowsong.md), read from the committed seed: the world kit pieces
  the spec switches on (the canyon's own items and pickups, the wind-harps, the cairn field, what the canyon kept),
  then the channel on a copy of the real world: pick up a flat stone, pluck a harp, stack a cairn with things from the
  canyon, and take today's song-pebble.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, Economy, Lamps, UserSocket, WorldItems, Worlds}

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "hollowsong" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "hs-#{System.unique_integer([:positive])}",
        name: "Hollowsong copy",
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
    test "the canyon's own things, in Hollowsong's own range" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ["hs_flat_stone", "hs_wren_feather", "hs_sage", "hs_song_pebble"]
      assert Enum.all?(items, &(&1.id in 1160..1179))
      picks = WorldItems.pickup_items(core())
      assert Map.keys(picks) |> Enum.sort() == ["hs_flat_stone", "hs_sage", "hs_wren_feather"]
      kinds = core()["pickups"] |> Enum.map(& &1["kind"]) |> Enum.uniq() |> Enum.sort()
      assert kinds == ["hs_flat_stone", "hs_sage", "hs_wren_feather"]
      assert length(core()["pickups"]) == 30
    end

    test "the wind-harps: seven, singing for eight minutes" do
      assert Lamps.lamp_types(core()) == ["hs_harp"]
      assert map_size(Lamps.lamps(core())) == 7
      assert Lamps.warm_ms(core()) == 480_000
    end

    test "the cairn field takes the canyon's things as stones" do
      bed = Server.Garden.bed(core())
      assert length(bed.spots) == 9
      assert bed.seed_items == ["hs_flat_stone", "hs_wren_feather", "hs_sage"]
      assert bed.kinds == ["feather", "ochre", "balanced", "bell", "sage"]
    end

    test "what the canyon kept: a few coins and a song-pebble once a UTC day" do
      [kept] = DailyFinds.config(core())
      assert kept.key == "hs_kept"
      assert kept.coins in 3..5
      assert kept.item == "hs_song_pebble"
      assert [_] = DailyFinds.today(kept, today())
    end

    test "the secret is still the echo cave" do
      assert core()["secret"]["reveal"]["type"] == "echo"
    end
  end

  describe "the channel" do
    test "pick up a stone, pluck a harp, stack a cairn, take today's song-pebble" do
      w = seed_copy()
      s = join_world("hs-1", w)
      assert_push "welcome", %{id: uid}
      assert_push "lamps", %{warm_ms: 480_000}

      stone = Enum.find(core()["pickups"], &(&1["kind"] == "hs_flat_stone"))
      stand(s, stone["position"])
      push(s, "gather", %{"id" => stone["id"]})
      assert_push "harvested", %{left_ms: 300_000}
      assert_push "harvest_got", %{key: "hs_flat_stone", total: 1}
      assert Economy.owned_quantity(uid, 1160) == 1

      harp = Enum.find(core()["props"], &(&1["type"] == "hs_harp"))
      [hx, hy] = harp["position"]
      stand(s, hx + 10, hy + 10)
      push(s, "light_lamp", %{"id" => harp["id"]})
      assert_push "lamp_lit", %{left_ms: 480_000}

      {:ok, _} = Economy.grant_stack(uid, 1162, 1)
      [sx, sy] = hd(core()["hangout"]["garden"]["spots"])
      stand(s, sx, sy + 10)
      push(s, "plant_seed", %{"spot" => 0})
      assert_push "garden", %{full: false, plots: [%{spot: 0}]}
      assert Economy.owned_quantity(uid, 1160) + Economy.owned_quantity(uid, 1162) == 0

      [kept] = DailyFinds.config(core())
      [spot | _] = DailyFinds.today(kept, today())
      [kx, ky] = Enum.at(core()["hangout"]["daily_finds"] |> hd() |> Map.get("spots"), spot)
      before = Economy.balance(uid, "coins")
      Process.sleep(1_050)
      stand(s, kx, ky + 6)
      push(s, "daily_find", %{"key" => "hs_kept", "spot" => spot})
      assert_push "daily_find_ok", %{key: "hs_kept", coins: 3, balance: bal}
      assert bal == before + 3
      assert Economy.owned_quantity(uid, 1163) == 1
    end
  end
end
