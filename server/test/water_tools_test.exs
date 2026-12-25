defmodule Server.WaterToolsTest do
  @moduledoc "The rods, bait, pan, crab pot and magnet (docs/shops-kit.md), over the channel."
  use Server.ChannelCase, async: false

  alias Server.{Accounts, Catalog, CrabPot, Economy, Effects, Fishing, Harvest, Tackle, UserSocket, Water, World, Worlds}
  alias Server.Items.WaterTool

  @pond %{"ponds" => [%{"center" => [0, 0], "radius" => 100}]}
  @bank [130.0, 0.0]
  @vectors Path.join(__DIR__, "../../gates-of-elyra/tests/world_fixtures/water_vectors.json")

  setup do
    Fishing.seed_definitions()
    Server.Harvest.seed_definitions()
    Catalog.seed_definitions()
    Server.ItemHook.registry()
    Harvest.reset()
    Tackle.reset()
    Effects.reset()
    for m <- [Server.Items.Pan, Server.Items.Magnet], do: Application.put_env(:server, m, min_ms: 0)

    on_exit(fn ->
      for m <- [Server.Items.Pan, Server.Items.Magnet, CrabPot], do: Application.delete_env(:server, m)
    end)

    :ok
  end

  defp seed_world(core) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{world_id: world_id, slug: "wt-#{System.unique_integer([:positive])}", name: "Water",
        display_types: ["2d"], version: 1, spec: %{"core" => core, "profiles" => %{"2d" => %{}}}})

    world_id
  end

  defp join_world(world_id, token \\ nil) do
    token = token || "wtc-#{System.unique_integer([:positive])}"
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

  test "evening and the spot agree with the client's vectors" do
    v = @vectors |> File.read!() |> Jason.decode!()
    for [ms, evening] <- v["evening"], do: assert(Tackle.evening?(ms) == evening)
    for [use, pos, node] <- v["cell"], do: assert(WaterTool.cell(use, pos) == node)
  end

  test "water is near ponds, rivers, shores and holes, and nowhere else" do
    assert Water.near?(@pond, @bank, 72.0)
    refute Water.near?(@pond, [500.0, 0.0], 72.0)
    assert Water.near?(%{"river" => %{"rect" => [0, 0, 500, 100]}}, [200.0, 150.0], 72.0)
    square = %{"shore" => [[0, 0], [400, 0], [400, 400], [0, 400]]}
    assert Water.near?(square, [200.0, 200.0], 10.0)
    assert Water.near?(square, [405.0, 200.0], 10.0)
    refute Water.near?(square, [600.0, 200.0], 10.0)
    refute Water.near?(%{}, @bank, 72.0)
    refute Water.near?(@pond, nil, 72.0)
    holes = Map.put(@pond, "fishing", %{"holes" => [[0, 0]], "reach" => 50})
    refute Water.near?(holes, @bank, 72.0)
  end

  test "a rod's numbers are used only if it's yours" do
    {_s, uid} = join_world(seed_world(@pond))
    assert Tackle.rod(uid, "rod_long") == :none
    {:ok, _} = Economy.grant_item(uid, Fishing.rod_id())
    assert {:ok, %{key: "rod", cast: 1.0, ring_window: 1.0}} = Tackle.rod(uid, "rod_long")
    give(uid, "rod_willow")
    assert {:ok, %{key: "rod_willow", ring_window: 1.35}} = Tackle.rod(uid, "rod_willow")
    assert {:ok, %{key: "rod"}} = Tackle.rod(uid, "hammer")
  end

  test "what rod, bait, evening and luck do to the odds" do
    catches = Fishing.catches()
    base = %{night_rare: 1.0, deep: 1.0, likes: %{}, bait_rare: 1.0, lucky: 1.0}
    assert Tackle.weigh(catches, base) == catches
    w = fn mods, key -> Enum.find(Tackle.weigh(catches, mods), &(&1.key == key)).weight end
    assert w.(%{base | likes: %{"carp" => 3.0}}, "carp") == 30.0
    assert w.(%{base | night_rare: 3.0}, "koi") == 7.5
    assert w.(%{base | night_rare: 3.0}, "minnow") == 26.0
    assert w.(%{base | deep: 1.6}, "bream") > 14
    assert w.(%{base | deep: 1.6}, "koi") > 2.5
    assert w.(%{base | lucky: 1.35}, "old_boot") > 6

    {_s, uid} = join_world(seed_world(@pond))
    rod = Tackle.numbers("rod_willow")
    hook = %{wait_ms: 0, window: 0.1, speed: 1.0}
    assert_in_delta Tackle.tune(hook, rod, uid).window, 0.135, 0.0001
    assert Tackle.tune(hook, rod, uid).speed == 1.0
    Effects.start(uid, "steady", 60_000)
    assert Tackle.tune(hook, rod, uid).speed < 1.0
    # A long cast only counts as deep with a rod that can make one.
    assert Tackle.mods(uid, Tackle.numbers("rod"), nil, true, 0).deep == 1.0
    assert Tackle.mods(uid, Tackle.numbers("rod_long"), nil, true, 0).deep == 1.6
    assert Tackle.mods(uid, Tackle.numbers("rod_night"), nil, false, 480_000).night_rare == 3.0
    assert Tackle.mods(uid, Tackle.numbers("rod_night"), nil, false, 0).night_rare == 1.0
  end

  test "casting with a bought rod alone, and with bait that is spent cast by cast" do
    w = seed_world(@pond)
    {socket, uid} = join_world(w)
    stand_at(socket, w, uid, @bank)
    push(socket, "cast", %{"rod" => "rod_willow"})
    assert_push "fish_refused", %{reason: "no_rod"}
    give(uid, "rod_willow")
    give(uid, "bait_bread", 2)

    push(socket, "i:bait:on", %{"key" => "bait_bread"})
    assert_push "i:bait:line", %{key: "bait_bread", left: 10}
    assert count(uid, "bait_bread") == 1
    push(socket, "cast", %{"rod" => "rod_willow"})
    assert_push "fish_hooked", %{window: window}
    assert window > 0.0
    assert_push "i:bait:line", %{key: "bait_bread", left: 9}
    assert Tackle.bait(uid).left == 9
  end

  test "bait isn't spent twice, a new one replaces the old, and it runs out" do
    w = seed_world(@pond)
    {socket, uid} = join_world(w)
    push(socket, "i:bait:on", %{"key" => "bait_bread"})
    assert_push "i:bait:refused", %{reason: "no_bait"}
    give(uid, "bait_bread", 2)
    give(uid, "bait_glow", 1)
    push(socket, "i:bait:on", %{"key" => "bait_bread"})
    assert_push "i:bait:line", %{key: "bait_bread"}
    Process.sleep(520)
    push(socket, "i:bait:on", %{"key" => "bait_bread"})
    assert_push "i:bait:line", %{already: true}
    assert count(uid, "bait_bread") == 1
    Process.sleep(520)
    push(socket, "i:bait:on", %{"key" => "bait_glow"})
    assert_push "i:bait:line", %{key: "bait_glow", left: 10}
    for _ <- 1..9, do: Tackle.spend_bait(uid)
    assert {"bait_glow", %{left: 0}} = Tackle.spend_bait(uid)
    assert Tackle.bait(uid) == nil

    # Whatever's still on is told to a newcomer to a world.
    Tackle.put_bait(uid, "bait_bread")
    assert [{:push, "line", %{key: "bait_bread", quiet: true}}] = Server.Items.Bait.join(%{user_id: uid})
  end

  test "the pan: only with the dish at the water, the find is the server's, the spot is worked over" do
    w = seed_world(@pond)
    {socket, uid} = join_world(w)
    push(socket, "i:pan:start", %{})
    assert_push "i:pan:refused", %{reason: "no_tool"}
    give(uid, "pan")
    stand_at(socket, w, uid, [600.0, 0.0])
    push(socket, "i:pan:start", %{})
    assert_push "i:pan:refused", %{reason: "no_water"}

    stand_at(socket, w, uid, @bank)
    push(socket, "i:pan:done", %{"score" => 1.0})
    assert_push "i:pan:refused", %{reason: "no_round"}

    # Play until something turns up (sand leaves the spot be).
    ctx = %{user_id: uid, world_id: w, core: @pond, pos: @bank, state: %{}, now: 10_000}

    actions =
      Enum.find_value(1..60, fn i ->
        ctx = %{ctx | state: %{round: %{at: 0, node: "pan:2:0"}}, now: i * 10_000}
        a = Server.Items.Pan.handle("done", %{"score" => 9.0}, ctx)
        if Enum.any?(a, &match?({:harvested, _, _}, &1)), do: a
      end)

    assert {:push, "found", %{key: key}} = Enum.find(actions, &match?({:push, "found", _}, &1))
    assert count(uid, key) == 1
    assert Harvest.down?(w, "pan:2:0")
    push(socket, "i:pan:start", %{})
    assert_push "i:pan:refused", %{reason: "panned_out"}
  end

  test "a world can opt a tool out, and one without fishing has none" do
    for core <- [Map.put(@pond, "items_off", ["pan"]), Map.put(@pond, "fishing", false)] do
      {_s, uid} = join_world(seed_world(core))
      give(uid, "pan")
      ctx = %{user_id: uid, world_id: "x", core: core, pos: @bank, state: %{}, now: 0}
      assert [{:push, "refused", %{reason: "not_here"}}] = Server.Items.Pan.handle("start", %{}, ctx)
    end
  end

  test "a day's finds are capped" do
    {_s, uid} = join_world(seed_world(@pond))
    assert Tackle.more_today?(uid, "magnet")
    for _ <- 1..60, do: Server.ItemHook.give(uid, "cog", 1, "magnet")
    assert Economy.given_today(uid, "magnet") == 60
    refute Tackle.more_today?(uid, "magnet")
    assert Tackle.more_today?(uid, "pan")
    give(uid, "magnet")
    ctx = %{user_id: uid, world_id: "x", core: @pond, pos: @bank, state: %{line: %{at: 0, node: "magnet:2:0"}}, now: 5_000}
    assert Enum.any?(Server.Items.Magnet.handle("clamp", %{}, ctx), &match?({:push, "refused", %{reason: "enough"}}, &1))
  end

  test "the magnet brings something up and works that stretch over" do
    w = seed_world(@pond)
    {socket, uid} = join_world(w)
    give(uid, "magnet")
    stand_at(socket, w, uid, @bank)
    push(socket, "i:magnet:start", %{})
    push(socket, "i:magnet:clamp", %{})
    assert_push "i:magnet:found", %{key: key}
    assert_broadcast "harvested", %{id: "magnet:2:0"}
    assert count(uid, key) == 1
    push(socket, "i:magnet:clamp", %{})
    assert_push "i:magnet:refused", %{reason: "no_line"}
    Process.sleep(1550)
    push(socket, "i:magnet:start", %{})
    assert_push "i:magnet:refused", %{reason: "worked_over"}
  end

  test "a crab pot floats for everyone, outlives its owner's visit, and comes home full" do
    w = seed_world(@pond)
    token = "wt-pot-#{System.unique_integer([:positive])}"
    {socket, uid} = join_world(w, token)
    give(uid, "crab_pot")
    stand_at(socket, w, uid, @bank)
    push(socket, "i:crab_pot:drop", %{"at" => [400.0, 0.0]})
    assert_push "i:crab_pot:refused", %{reason: "no_water"}
    push(socket, "i:crab_pot:drop", %{"at" => [80.0, 0.0]})
    assert_broadcast "i:crab_pot:dropped", %{by: ^uid, at: [80.0, +0.0], name: name}
    assert is_binary(name)
    assert count(uid, "crab_pot") == 0

    # Gone and back (a new channel process): the pot is still there, told to whoever arrives.
    Process.unlink(socket.channel_pid)
    close(socket)
    {_other, _} = join_world(w)
    assert_push "i:crab_pot:pots", %{pots: [%{by: ^uid, ripe_in_ms: left}]}
    assert left > 500_000
    {socket, ^uid} = join_world(w, token)
    stand_at(socket, w, uid, @bank)

    Application.put_env(:server, CrabPot, ripe_ms: 0)
    push(socket, "i:crab_pot:haul", %{})
    assert_push "i:crab_pot:hauled", %{ripe: true, got: [_ | _] = got}
    assert_broadcast "i:crab_pot:gone", %{by: ^uid}
    assert count(uid, "crab_pot") == 1
    assert Enum.all?(got, &(count(uid, &1.key) >= 1))
    assert CrabPot.get(uid) == nil
    assert count(uid, "crab") + count(uid, "snail") + count(uid, "odd_bottle") == length(got)
  end

  test "an early haul is empty, and a second pot brings the first home" do
    w = seed_world(@pond)
    w2 = seed_world(@pond)
    {socket, uid} = join_world(w)
    give(uid, "crab_pot")
    stand_at(socket, w, uid, @bank)
    push(socket, "i:crab_pot:drop", %{"at" => [80.0, 0.0]})
    assert_broadcast "i:crab_pot:dropped", _
    Process.sleep(1550)
    push(socket, "i:crab_pot:haul", %{})
    assert_push "i:crab_pot:hauled", %{ripe: false, got: []}
    assert count(uid, "crab_pot") == 1

    Process.sleep(1550)
    push(socket, "i:crab_pot:drop", %{"at" => [80.0, 0.0]})
    assert_broadcast "i:crab_pot:dropped", _
    # A spare bought while one is out, dropped in another world.
    give(uid, "crab_pot")
    ctx = %{user_id: uid, world_id: w2, core: @pond, pos: @bank, name: "Mossy Wren", state: %{}, now: 0}
    actions = Server.Items.CrabPot.handle("drop", %{"at" => [80.0, 0.0]}, ctx)
    assert {:push, "swapped", %{}} in actions
    assert count(uid, "crab_pot") == 1
    assert CrabPot.get(uid).world_id == w2
    assert CrabPot.in_world(w) == []
  end
end
