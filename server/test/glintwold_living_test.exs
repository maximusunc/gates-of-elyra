defmodule Server.GlintwoldLivingTest do
  @moduledoc """
  GLINTWOLD's "living in the turning light" (docs/worlds/glintwold.md), read from the committed seed: the world's own
  items and rough shards, the light's quarters (held to the client's vectors), the settings and the stone's sliver,
  then the channel on a copy of the real world: cutting a glint at the cutter's stone in the light's colour, setting it
  in a setting on the rim for everyone (and telling a newcomer), and the sliver paying once a day.
  """
  use Server.ChannelCase, async: false
  alias Server.{Economy, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Glintwold

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "glintwold" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "gw-#{System.unique_integer([:positive])}",
        name: "Glintwold copy",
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

  defp prop(id), do: Enum.find(core()["props"], &(&1["id"] == id))["position"]

  # Shift the hook's clock so the light stands in quarter `q` (a moment well inside it).
  defp light_in(q) do
    now = System.system_time(:millisecond)
    target = Enum.find(0..599, fn s -> Glintwold.quarter_at(now + s * 1000, core()) == q and
                                        Glintwold.quarter_at(now + (s + 20) * 1000, core()) == q end)
    Application.put_env(:server, Glintwold, shift_ms: (target + 10) * 1000)
  end

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Server.Harvest.reset()
    Server.Lamps.reset()
    on_exit(fn -> Application.delete_env(:server, Glintwold) end)
    :ok
  end

  describe "the seed" do
    test "the world's own things, in Glintwold's own range" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ~w(gw_rough gw_glint_gold gw_glint_teal gw_glint_rose gw_glint_violet)
      assert Enum.all?(items, &(&1.id in 1120..1139))
      assert WorldItems.pickup_items(core()) |> Map.keys() == ["gw_rough"]
      assert length(core()["pickups"]) >= 20
    end

    test "the hook is found by the world's name" do
      assert Server.WorldHook.for_core(core()) == Glintwold
    end

    test "the light's quarters: the client's vectors (tests/test_gw_almanac.gd)" do
      for {ms, q} <- [
            {0, 0}, {74_000, 0}, {76_000, 1}, {100_000, 1}, {224_000, 1}, {226_000, 2}, {250_000, 2}, {376_000, 3},
            {400_000, 3}, {524_000, 3}, {526_000, 0}, {550_000, 0}, {600_000, 0}, {1_764_000_000_000, 0},
            {1_764_000_100_000, 1}, {1_764_000_250_000, 2}, {1_764_000_400_000, 3}
          ] do
        assert Glintwold.quarter_at(ms, core()) == q, "at #{ms} ms"
      end

      assert Glintwold.quarter(-0.75 * :math.pi()) == 0
      assert Glintwold.quarter(:math.pi()) == 0 and Glintwold.quarter(-:math.pi()) == 0
      assert Glintwold.quarter(0.75 * :math.pi()) == 3
    end

    test "eight settings on the rim, and the stone's sliver: a hidden daily find at the stone" do
      s = core()["glintwold"]["settings"]
      assert length(s["spots"]) == 8 and length(s["ids"]) == 8
      for {id, spot} <- Enum.zip(s["ids"], s["spots"]), do: assert(prop(id) == spot)
      [sliver] = core()["hangout"]["daily_finds"]
      assert sliver["key"] == "gw_sliver" and sliver["show"] == "hidden" and sliver["coins"] == 4
      assert sliver["spots"] == [core()["heartstone"]["position"]]
      assert length(core()["glintwold"]["marks"]["pairs"]) == 7
    end
  end

  describe "the channel" do
    test "the light cuts a rough shard at the cutter's stone, in the colour of its quarter" do
      w = seed_copy()
      s = join_world("gw-cut-1", w)
      assert_push "welcome", %{id: uid}
      assert_push "w:settings", %{set: []}
      cutter = prop("gw_cutter")

      stand(s, Enum.at(cutter, 0), Enum.at(cutter, 1) + 30)
      push(s, "w:cut", %{})
      assert_push "w:cut_refused", %{reason: "need"}

      {:ok, _} = Economy.grant_stack(uid, 1120, 2)
      Process.sleep(450)
      stand(s, 0, 1000)
      push(s, "w:cut", %{})
      assert_push "w:cut_refused", %{reason: "away"}

      light_in(2)
      Process.sleep(450)
      stand(s, Enum.at(cutter, 0), Enum.at(cutter, 1) + 30)
      push(s, "w:cut", %{})
      assert_push "w:cut_ok", %{item: "gw_glint_rose", quarter: 2}
      assert Economy.owned_quantity(uid, 1120) == 1
      assert Economy.owned_quantity(uid, 1123) == 1

      light_in(1)
      Process.sleep(450)
      push(s, "w:cut", %{})
      assert_push "w:cut_ok", %{item: "gw_glint_teal", quarter: 1}
      assert Economy.owned_quantity(uid, 1120) == 0
      assert Economy.owned_quantity(uid, 1122) == 1

      Process.sleep(450)
      push(s, "w:cut", %{})
      assert_push "w:cut_refused", %{reason: "need"}
    end

    test "a glint set on the rim, for everyone, and a newcomer is told" do
      w = seed_copy()
      s = join_world("gw-set-1", w)
      assert_push "welcome", %{id: uid}
      spot = Enum.at(core()["glintwold"]["settings"]["spots"], 3)

      stand(s, spot)
      push(s, "w:set", %{"setting" => 3, "item" => "gw_glint_gold"})
      assert_push "w:set_refused", %{setting: 3, reason: "none"}

      {:ok, _} = Economy.grant_stack(uid, 1121, 2)
      Process.sleep(450)
      push(s, "w:set", %{"setting" => 99, "item" => "gw_glint_gold"})
      assert_push "w:set_refused", %{setting: 99, reason: "no_setting"}
      Process.sleep(450)
      push(s, "w:set", %{"setting" => 5, "item" => "gw_glint_gold"})
      assert_push "w:set_refused", %{setting: 5, reason: "away"}
      Process.sleep(450)
      push(s, "w:set", %{"setting" => 3, "item" => "gw_rough"})
      assert_push "w:set_refused", %{setting: 3, reason: "none"}

      Process.sleep(450)
      push(s, "w:set", %{"setting" => 3, "item" => "gw_glint_gold"})
      assert_broadcast "w:glint_set", %{setting: 3, color: "gold", by: ^uid, left_ms: left, life_ms: life}
      assert left == life and life >= 600_000
      assert Economy.owned_quantity(uid, 1121) == 1

      Process.sleep(450)
      push(s, "w:set", %{"setting" => 3, "item" => "gw_glint_gold"})
      assert_push "w:set_refused", %{setting: 3, reason: "taken"}

      t = join_world("gw-set-2", w)
      assert_push "w:settings", %{set: [%{setting: 3, color: "gold", by: ^uid, left_ms: l2}]}
      assert l2 > 600_000
      leave(t)
    end

    test "the stone's sliver pays once a day, standing on the Turning Floor" do
      w = seed_copy()
      s = join_world("gw-sliver-1", w)
      assert_push "welcome", %{id: uid}
      [x, y] = core()["heartstone"]["position"]
      before = Economy.balance(uid, "coins")

      stand(s, 0, 1000)
      push(s, "daily_find", %{"key" => "gw_sliver", "spot" => 0})
      assert_push "daily_find_refused", %{reason: "away"}
      Process.sleep(1100)

      stand(s, x - 140, y + 100)
      push(s, "daily_find", %{"key" => "gw_sliver", "spot" => 0})
      assert_push "daily_find_ok", %{key: "gw_sliver", coins: 4, item: "gw_rough", balance: bal}
      assert bal == before + 4
      assert Economy.owned_quantity(uid, 1120) == 1

      Process.sleep(1100)
      push(s, "daily_find", %{"key" => "gw_sliver", "spot" => 0})
      assert_push "daily_find_refused", %{reason: "given"}
    end
  end
end
