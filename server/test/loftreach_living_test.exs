defmodule Server.LoftreachLivingTest do
  @moduledoc """
  LOFTREACH's "living up there" (docs/worlds/loftreach.md), read from the committed seed: the world kit pieces its spec
  switches on (the kite stakes as the kit's lamps, the lost kite as a kit daily find, the two hammocks over the drop),
  its own hook's pure rule (which island the high clouds draw over today), then the channel on a copy of the real
  world: the tuft of cloudwool on today's island, only there, only standing by it, once a UTC day.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, DayClock, Economy, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Loftreach

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "loftreach" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "lr-#{System.unique_integer([:positive])}",
        name: "Loftreach copy",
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

  defp stand(s, {x, y}), do: stand(s, x, y)

  defp stand(s, x, y) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    :ok
  end

  describe "the seed" do
    test "Loftreach's own things, in its own range" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ["lr_cloudwool", "lr_lost_kite"]
      assert Enum.all?(items, &(&1.id in 1220..1239))
    end

    test "the hook is found by the world's name" do
      assert Server.WorldHook.for_core(core()) == Loftreach
    end

    test "kites are the kit's lamps, the lost kite a daily find that turns up about one day in six" do
      h = core()["hangout"]
      assert h["lamps"]["type"] == "lr_kite_stake"
      assert Enum.count(core()["props"], &(&1["type"] == "lr_kite_stake")) == 6
      assert [lost] = DailyFinds.config(core())
      assert lost.key == "lr_lost_kite"
      assert lost.coins in 3..5
      days = Enum.count(20_000..20_599, fn d -> DailyFinds.today(lost, d) != [] end)
      assert days in 80..120
      refute Map.has_key?(h, "fire")
      refute Map.has_key?(h, "garden")
      refute Map.has_key?(h, "chimes")
    end

    test "two hammocks to lie in over the drop" do
      assert Enum.map(core()["seats"], & &1["id"]) == ["lr_kite_hammock", "lr_pasture_hammock"]
      assert Enum.all?(core()["seats"], &(&1["pose"] == "lie"))
      assert core()["loftreach"]["drop"]["seats"] == ["lr_kite_hammock", "lr_pasture_hammock"]
    end
  end

  describe "pure rules" do
    test "the cloud tuft is parsed like a kit find: one island a day, every island in turn" do
      find = Loftreach.cloud_find(core())
      assert find.key == "lr_cloudwool"
      assert length(find.spots) == 8
      assert find.coins == 3
      assert find.item == "lr_cloudwool"
      islands = for d <- 20_000..20_007, do: Loftreach.cloud_island(find, d)
      assert Enum.sort(islands) == Enum.to_list(0..7)
      assert Loftreach.cloud_island(nil, 20_000) == -1
      assert Loftreach.cloud_find(%{}) == nil
    end
  end

  describe "the channel" do
    test "the tuft: only on today's island, only standing by it, once a day" do
      w = seed_copy()
      s = join_world("lr-cloud-1", w)
      assert_push("welcome", %{id: uid})
      find = Loftreach.cloud_find(core())
      today = Loftreach.cloud_island(find, DayClock.today())
      other = rem(today + 1, 8)
      at = Enum.at(find.spots, today)

      # another island: refused
      stand(s, Enum.at(find.spots, other))
      push(s, "w:cloud_gift", %{"spot" => other})
      assert_push("w:cloud_gift_refused", %{reason: "not_today"})
      Process.sleep(1_050)

      # today's, from a long way off
      stand(s, 0, 0)
      push(s, "w:cloud_gift", %{"spot" => today})
      assert_push("w:cloud_gift_refused", %{reason: "away"})

      # too soon after the last
      push(s, "w:cloud_gift", %{"spot" => today})
      assert_push("w:cloud_gift_refused", %{reason: "too_soon"})
      Process.sleep(1_050)

      before = Economy.balance(uid, "coins")
      stand(s, at)
      push(s, "w:cloud_gift", %{"spot" => today})
      assert_push("w:cloud_gift_ok", %{coins: 3, item: "lr_cloudwool", balance: bal})
      assert bal == before + 3
      assert_push("inventory", %{items: [_ | _]})
      assert Economy.owned_quantity(uid, 1220) == 1
      Process.sleep(1_050)

      push(s, "w:cloud_gift", %{"spot" => today})
      assert_push("w:cloud_gift_refused", %{reason: "given"})
      assert Economy.balance(uid, "coins") == before + 3

      # nonsense is refused, not crashed on
      Process.sleep(1_050)
      push(s, "w:cloud_gift", %{"spot" => 99})
      assert_push("w:cloud_gift_refused", %{reason: "no_find"})
      push(s, "w:cloud_gift", %{"spot" => "x"})
      refute_push("w:cloud_gift_ok", _, 200)
    end
  end
end
