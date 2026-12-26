defmodule Server.PlayItemsTest do
  @moduledoc "The things to play with (docs/shops-kit.md), over the channel: notes, the ball, sparklers, lanterns, blankets."
  use Server.ChannelCase, async: false

  alias Server.{Accounts, Catalog, Economy, Harvest, Lamps, UserSocket, World, Worlds}
  alias Server.Items.Blanket

  setup do
    Server.Fishing.seed_definitions()
    Harvest.seed_definitions()
    Catalog.seed_definitions()
    Server.ItemHook.registry()
    Harvest.reset()
    Lamps.reset()
    :ok
  end

  defp seed_world(core) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{world_id: world_id, slug: "pl-#{System.unique_integer([:positive])}", name: "Play",
        display_types: ["2d"], version: 1, spec: %{"core" => core, "profiles" => %{"2d" => %{}}}})

    world_id
  end

  defp join_world(world_id) do
    token = "plc-#{System.unique_integer([:positive])}"
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, _, socket} = subscribe_and_join(socket, "world:" <> world_id, %{})
    {:ok, account} = Accounts.resolve_token(token)
    {socket, account.user_id}
  end

  defp stand_at(socket, world_id, user_id, pos) do
    push(socket, "state", %{"p" => pos})
    wait_until(fn -> Map.get(World.snapshot(world_id), user_id, %{})["p"] == pos end)
  end

  defp wait_until(f, tries \\ 50) do
    cond do
      f.() -> :ok
      tries == 0 -> flunk("condition never held")
      true -> Process.sleep(10) && wait_until(f, tries - 1)
    end
  end

  defp give(uid, key, n \\ 1), do: {:ok, _} = Economy.grant_stack(uid, Catalog.id(key), n)
  defp count(uid, key), do: Economy.owned_quantity(uid, Catalog.id(key))

  test "a note is heard by the others, only from something you carry" do
    world = seed_world(%{})
    {a, ua} = join_world(world)
    {_b, _} = join_world(world)
    push(a, "i:play:note", %{"key" => "whistle", "n" => 1, "t" => 5})
    refute_broadcast "i:play:note", _, 100
    give(ua, "whistle")
    push(a, "i:play:note", %{"key" => "whistle", "n" => 99, "t" => 5})
    refute_broadcast "i:play:note", _, 100
    push(a, "i:play:note", %{"key" => "whistle", "n" => 1, "t" => System.system_time(:millisecond)})
    assert_broadcast "i:play:note", %{by: ^ua, key: "whistle", n: 1, midi: 75, voice: "whistle"}
  end

  test "a sparkler and a sky lantern are used up, and the lantern is there for who comes next" do
    world = seed_world(%{})
    {a, ua} = join_world(world)
    give(ua, "sparkler", 2)
    push(a, "i:sparkler:light", %{})
    assert_push "i:sparkler:lit", %{seconds: 30}
    assert count(ua, "sparkler") == 1
    give(ua, "sky_lantern", 1)
    push(a, "i:sky_lantern:release", %{})
    assert_push "i:sky_lantern:refused", %{reason: "away"}
    stand_at(a, world, ua, [10.0, 20.0])
    Process.sleep(1600)
    push(a, "i:sky_lantern:release", %{})
    assert_broadcast "i:sky_lantern:up", %{by: ^ua, x: 10, y: 20}
    assert count(ua, "sky_lantern") == 0
    join_world(world)
    assert_push "i:sky_lantern:sky", %{lanterns: [%{x: 10, y: 20}]}
    Process.sleep(1600)
    push(a, "i:sky_lantern:release", %{})
    assert_push "i:sky_lantern:refused", %{reason: "none"}
  end

  test "no lanterns go up in a cave, and none is used" do
    world = seed_world(%{"world_id" => "underroot"})
    {a, ua} = join_world(world)
    give(ua, "sky_lantern", 1)
    stand_at(a, world, ua, [0.0, 0.0])
    push(a, "i:sky_lantern:release", %{})
    assert_push "i:sky_lantern:refused", %{reason: "cave"}
    assert count(ua, "sky_lantern") == 1
  end

  test "where a blanket can't lie" do
    core = %{"ponds" => [%{"center" => [0, 0], "radius" => 60}], "portals" => [%{"position" => [500, 0]}],
      "props" => [], "trees" => [[-300, 0]]}
    assert Blanket.blocked(core, {0.0, 0.0}, []) == "water"
    assert Blanket.blocked(core, {480.0, 0.0}, []) == "portal"
    assert Blanket.blocked(core, {-300.0, 0.0}, []) == "solid"
    assert Blanket.blocked(core, {250.0, 0.0}, [{270.0, 0.0}]) == "blanket"
    assert Blanket.blocked(core, {250.0, 0.0}, [{330.0, 0.0}]) == nil
  end

  test "a blanket lies for everyone until it's folded, one each" do
    world = seed_world(%{})
    {a, ua} = join_world(world)
    give(ua, "picnic_blanket")
    stand_at(a, world, ua, [100.0, 100.0])
    push(a, "i:blanket:spread", %{"at" => [900, 100]})
    assert_push "i:blanket:refused", %{reason: "away"}
    Process.sleep(1100)
    push(a, "i:blanket:spread", %{"at" => [100, 134]})
    assert_broadcast "i:blanket:spread", %{by: ^ua, x: 100, y: 134}
    Process.sleep(1100)
    push(a, "i:blanket:spread", %{"at" => [110, 130]})
    assert_broadcast "i:blanket:spread", %{x: 110, y: 130}
    {b, ub} = join_world(world)
    assert_push "i:blanket:blankets", %{blankets: [%{by: ^ua, x: 110, y: 130}]}
    give(ub, "picnic_blanket")
    stand_at(b, world, ub, [100.0, 100.0])
    push(b, "i:blanket:spread", %{"at" => [115, 135]})
    assert_push "i:blanket:refused", %{reason: "blanket"}
    push(a, "i:blanket:fold", %{})
    assert_broadcast "i:blanket:folded", %{by: ^ua}
  end

  test "a ball is thrown for all to see and the first to reach it has it" do
    world = seed_world(%{})
    {a, ua} = join_world(world)
    {b, ub} = join_world(world)
    give(ua, "ball")
    stand_at(a, world, ua, [0.0, 0.0])
    push(a, "i:ball:throw", %{"n" => 1, "to" => [900, 0]})
    assert_push "i:ball:refused", %{n: 1}
    Process.sleep(700)
    push(a, "i:ball:throw", %{"n" => 2, "to" => [150, 0]})
    assert_broadcast "i:ball:throw", %{by: ^ua, n: 2}
    push(b, "i:ball:grab", %{"by" => ua, "n" => 2})
    assert_broadcast "i:ball:grab", %{by: ^ua, n: 2, who: ^ub}
    push(a, "i:ball:grab", %{"by" => ua, "n" => 2})
    assert_push "i:ball:gone", %{n: 2}
    push(b, "i:ball:drop", %{"by" => ua, "n" => 2})
    assert_broadcast "i:ball:dropped", %{who: ^ub}
  end
end
