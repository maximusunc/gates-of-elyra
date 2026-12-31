defmodule Server.PlantsTest do
  @moduledoc "The plant tools: their pure rules (with the client's vectors) and their server halves over the channel."
  use Server.ChannelCase, async: false
  alias Server.{Accounts, Blooms, Catalog, DayClock, Economy, Harvest, Plants, TapPail, UserSocket, World, Worlds}

  @client Path.join(__DIR__, "../../gates-of-elyra")

  setup do
    Harvest.seed_definitions()
    Catalog.seed_definitions()
    Server.ItemHook.registry()
    Harvest.reset()
    Blooms.reset()
    :ok
  end

  test "the server's copy of the data is the client's" do
    client = Path.join(@client, "data/plants.json")
    if File.exists?(client), do: assert(Jason.decode!(File.read!(client)) == Plants.cfg())
  end

  test "tufts and hashes match the shared vectors" do
    path = Path.join(@client, "tests/world_fixtures/plant_vectors.json")

    if File.exists?(path) do
      v = Jason.decode!(File.read!(path))
      for [s, h] <- v["hashes"], do: assert(Plants.hash(s) == h)

      for w <- v["worlds"] do
        core = Jason.decode!(File.read!(Path.join(@client, "tests/world_fixtures/#{w["world"]}.json")))
        got = for t <- Plants.tufts(core, w["day"]), do: [t.id, t.x, t.y, t.kind]
        assert got == w["tufts"], w["world"]
        assert length(got) > 5
      end
    end
  end

  test "what can be snipped, shaken and tapped" do
    core = %{"world_id" => "vale", "chopping" => false, "trees" => [[0, 0, "vale_grass_a"], [100, 0, "vale_oak"]],
      "landmarks" => [%{"type" => "lighthouse", "position" => [1, 1]}, %{"type" => "great_oak", "position" => [200, 0]}]}

    assert {"fibre", {0, 0}} = Plants.snip(core, "t0", 1)
    assert Plants.snip(core, "t1", 1) == nil
    assert {:error, :not_a_tree} = Plants.shakeable(core, 0)
    assert {:ok, _} = Plants.shakeable(core, 1)
    assert {:ok, %{gives: "syrup"}} = Plants.tappable(core, "t1")
    assert {:ok, _} = Plants.tappable(core, "l1")
    assert {:error, :no_tree} = Plants.tappable(core, "l0")
    assert Plants.falls(%{"world_id" => "riverbank"}, "tree") == "apple"
  end

  test "chopping, shaking and tapping are each a world's own to turn off" do
    core = %{"world_id" => "vale", "trees" => [[100, 0, "vale_oak"]]}

    works = fn c ->
      {Harvest.chopping_allowed?(c), match?({:ok, _}, Plants.shakeable(c, 0)), match?({:ok, _}, Plants.tappable(c, "t0"))}
    end

    assert works.(core) == {true, true, true}
    assert works.(Map.put(core, "chopping", false)) == {false, true, true}
    assert works.(Map.put(core, "shaking", false)) == {true, false, true}
    assert works.(Map.put(core, "tapping", false)) == {true, true, false}
    assert {:error, :not_here} = Plants.shakeable(Map.put(core, "shaking", false), 0)
    assert {:error, :not_here} = Plants.tappable(Map.put(core, "tapping", false), "t0")
  end

  defp seed_world(core) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{world_id: world_id, slug: "pl-#{System.unique_integer([:positive])}", name: "Green",
        display_types: ["2d"], version: 1, spec: %{"core" => core, "profiles" => %{"2d" => %{}}}})

    world_id
  end

  defp join_world(world_id, tools) do
    token = "plt-#{System.unique_integer([:positive])}"
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, account} = Accounts.resolve_token(token)
    for t <- tools, do: {:ok, _} = Economy.grant_stack(account.user_id, Catalog.id(t), 1)
    {:ok, _, socket} = subscribe_and_join(socket, "world:" <> world_id, %{})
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

  defp have(uid, key), do: Economy.owned_quantity(uid, Catalog.id(key))

  @core %{"world_id" => "vale", "chopping" => false, "trees" => [[100.0, 100.0, "vale_grass_a"], [300.0, 100.0, "vale_oak"]],
    "props" => [%{"id" => "flowers", "type" => "wildflowers", "position" => [500.0, 100.0]}],
    "landmarks" => [%{"type" => "great_oak", "position" => [700.0, 100.0]}, %{"type" => "great_oak", "position" => [900.0, 100.0]},
      %{"type" => "great_oak", "position" => [1100.0, 100.0]}, %{"type" => "great_oak", "position" => [1300.0, 100.0]}]}

  test "shears cut once, beside it, for everyone" do
    w = seed_world(@core)
    {socket, uid} = join_world(w, ["shears"])
    stand_at(socket, w, uid, [900.0, 900.0])
    push(socket, "i:shears:snip", %{"node" => "t0"})
    assert_push "i:shears:refused", %{reason: "too_far"}

    stand_at(socket, w, uid, [110.0, 110.0])
    push(socket, "i:shears:snip", %{"node" => "t0"})
    assert_push "i:shears:cut", %{node: "t0", key: "fibre", n: 1, total: 1}
    assert_broadcast "harvested", %{id: "cut:t0"}
    assert have(uid, "fibre") == 1

    {other, ouid} = join_world(w, ["shears"])
    assert Enum.any?(Harvest.down(w), &(&1.id == "cut:t0"))
    stand_at(other, w, ouid, [110.0, 110.0])
    push(other, "i:shears:snip", %{"node" => "t0"})
    assert_push "i:shears:refused", %{reason: "gone"}

    {bare, buid} = join_world(w, [])
    stand_at(bare, w, buid, [500.0, 100.0])
    push(bare, "i:shears:snip", %{"node" => "flowers"})
    assert_push "i:shears:refused", %{reason: "no_tool"}
  end

  test "the pole gives at most what fell, once, and a tree rests" do
    w = seed_world(@core)
    {socket, uid} = join_world(w, ["picking_pole"])
    stand_at(socket, w, uid, [300.0, 130.0])
    push(socket, "i:picking_pole:hook", %{"tree" => 1})
    assert_push "i:picking_pole:shaken", %{tree: 1, drops: drops}
    assert length(drops) in 1..3
    assert_broadcast "harvested", %{id: "p1"}

    push(socket, "i:picking_pole:caught", %{"tree" => 1, "got" => [0, 0, 1, 2, 3, 9, -1, "x"]})
    assert_push "i:picking_pole:got", %{items: items}
    assert Enum.sum(Enum.map(items, & &1.n)) == length(drops)
    push(socket, "i:picking_pole:caught", %{"tree" => 1, "got" => [0]})
    refute_push "i:picking_pole:got", _
    assert have(uid, "hazelnut") + have(uid, "empty_nest") == length(drops)

    {other, ouid} = join_world(w, ["picking_pole"])
    stand_at(other, w, ouid, [300.0, 130.0])
    push(other, "i:picking_pole:hook", %{"tree" => 1})
    assert_push "i:picking_pole:refused", %{reason: "gone"}
  end

  test "pails persist, three at most, and a friend can empty one for you" do
    w = seed_world(@core)
    {socket, uid} = join_world(w, ["tap_pail"])
    assert_push "i:tap_pail:pails", %{pails: [], mine: 0, most: 3}

    for {node, x} <- [{"l0", 700.0}, {"l1", 900.0}, {"l2", 1100.0}] do
      stand_at(socket, w, uid, [x, 130.0])
      push(socket, "i:tap_pail:hang", %{"node" => node})
      assert_broadcast "i:tap_pail:hung", %{pail: %{node: ^node, gives: "syrup", left_ms: left}}
      assert left > 3_500_000
      Process.sleep(720)
    end

    stand_at(socket, w, uid, [1300.0, 130.0])
    push(socket, "i:tap_pail:hang", %{"node" => "l3"})
    assert_push "i:tap_pail:refused", %{reason: "no_more"}

    {friend, fid} = join_world(w, [])
    assert_push "i:tap_pail:pails", %{pails: pails}
    assert length(pails) == 3
    stand_at(friend, w, fid, [700.0, 130.0])
    push(friend, "i:tap_pail:empty", %{"node" => "l0"})
    assert_push "i:tap_pail:refused", %{reason: "not_full"}

    Server.Repo.update_all(TapPail, set: [hung_at: System.system_time(:millisecond) - 3_700_000])
    Process.sleep(720)
    push(friend, "i:tap_pail:empty", %{"node" => "l0"})
    assert_push "i:tap_pail:got", %{key: "syrup", n: 1, for: name}
    assert is_binary(name)
    assert_broadcast "i:tap_pail:emptied", %{node: "l0"}
    # the owner is given theirs at once, and told
    assert_push "i:tap_pail:for_you", %{key: "syrup", n: 2, mine: 2}
    assert have(uid, "syrup") == 2
    assert have(fid, "syrup") == 1

    stand_at(socket, w, uid, [900.0, 130.0])
    push(socket, "i:tap_pail:empty", %{"node" => "l1"})
    assert_push "i:tap_pail:got", %{key: "syrup", n: 2, for: false}
    assert have(uid, "syrup") == 4
  end

  test "pouring leaves flowers, capped, and a newcomer sees them" do
    w = seed_world(@core)
    {socket, uid} = join_world(w, ["watering_can"])
    stand_at(socket, w, uid, [10.0, 10.0])
    push(socket, "i:watering_can:pour", %{"at" => [20.0, 12.0]})
    assert_broadcast "i:watering_can:bloom", %{add: [[_, 20, 12, _]], drop: []}
    push(socket, "i:watering_can:pour", %{"at" => [500.0, 12.0]})
    refute_broadcast "i:watering_can:bloom", _
    join_world(w, [])
    assert_push "i:watering_can:blooms", %{list: [[_, 20, 12, _, _]]}

    for i <- 1..50, do: Blooms.add(w, "a", i, 0, 60_000, 40, 250)
    assert length(Blooms.all(w)) == 41
    for u <- 1..8, i <- 1..40, do: Blooms.add(w, "u#{u}", i, 0, 60_000, 40, 250)
    assert length(Blooms.all(w)) == 250
  end

  test "a day's cap" do
    w = seed_world(@core)
    {socket, uid} = join_world(w, ["shears"])
    {:ok, _} = Server.ItemHook.give(uid, "fibre", Plants.cfg("shears", "daily"), "shears")
    assert Economy.given_today(uid, "shears") == 100
    stand_at(socket, w, uid, [110.0, 110.0])
    push(socket, "i:shears:snip", %{"node" => "t0"})
    assert_push "i:shears:refused", %{reason: "enough"}
    assert is_integer(DayClock.today())
  end
end
