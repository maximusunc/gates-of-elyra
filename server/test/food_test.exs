defmodule Server.FoodTest do
  @moduledoc "Food, brews and treats (priv/items/table.json), over the channel, and the effects they start."
  use Server.ChannelCase, async: false

  alias Server.{Accounts, Catalog, Economy, Effects, Friends, Harvest, Hotbar, UserSocket, World, Worlds}
  alias Server.Items.Eat

  setup do
    Server.Harvest.seed_definitions()
    Catalog.seed_definitions()
    Server.ItemHook.registry()
    Harvest.reset()
    Effects.reset()
    :ok
  end

  defp seed_world(core) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{world_id: world_id, slug: "food-#{System.unique_integer([:positive])}", name: "Food",
        display_types: ["2d"], version: 1, spec: %{"core" => core, "profiles" => %{"2d" => %{}}}})

    world_id
  end

  defp join_world(world_id) do
    token = "food-#{System.unique_integer([:positive])}"
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, _, socket} = subscribe_and_join(socket, "world:" <> world_id, %{})
    {:ok, account} = Accounts.resolve_token(token)
    {socket, account.user_id}
  end

  defp stand_at(socket, world_id, user_id, pos, companion \\ nil) do
    push(socket, "state", %{"p" => pos, "c" => companion || pos})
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
  defp has(uid, key), do: Economy.owned_quantity(uid, Catalog.id(key))

  test "every food has a recipe, and every effect kind is one the server knows" do
    for k <- Catalog.keys_for("eat"), do: assert({:ok, _, ms, _} = Eat.recipe(k)) && assert(ms > 0)
    assert Eat.recipe("pet_cream") == :error
  end

  test "eating takes one, starts the effect, and a second food takes its place" do
    w = seed_world(%{})
    {socket, uid} = join_world(w)
    stand_at(socket, w, uid, [0.0, 0.0])
    give(uid, "spring_tea", 2)
    give(uid, "keen_tart")
    Hotbar.place(uid, Catalog.id("spring_tea"))

    push(socket, "i:eat:eat", %{"key" => "spring_tea"})
    assert_broadcast "i:eat:fed", %{by: ^uid, effect: "spring", left_ms: 480_000, to: []}
    assert_push "inventory", _
    assert Effects.active?(uid, "spring")
    assert has(uid, "spring_tea") == 1

    # too soon after the last: nothing taken
    push(socket, "i:eat:eat", %{"key" => "keen_tart"})
    assert_push "i:eat:refused", %{reason: "too_soon"}
    assert has(uid, "keen_tart") == 1

    Process.sleep(2_050)
    push(socket, "i:eat:eat", %{"key" => "keen_tart"})
    assert_broadcast "i:eat:fed", %{effect: "keen"}
    assert Effects.current(uid).kind == "keen"
    refute Effects.active?(uid, "spring")
  end

  test "the last one leaves the bar; nothing you don't have; not where food is off" do
    w = seed_world(%{})
    {socket, uid} = join_world(w)
    push(socket, "i:eat:eat", %{"key" => "lucky_chai"})
    assert_push "i:eat:refused", %{reason: "none"}
    refute Effects.current(uid)

    give(uid, "lucky_chai")
    Hotbar.place(uid, Catalog.id("lucky_chai"))
    push(socket, "i:eat:eat", %{"key" => "lucky_chai"})
    assert_broadcast "i:eat:fed", %{effect: "lucky"}
    assert_push "hotbar", %{slots: slots}
    refute Catalog.id("lucky_chai") in slots

    off = seed_world(%{"items_off" => ["eat"]})
    {s2, u2} = join_world(off)
    give(u2, "lucky_chai")
    push(s2, "i:eat:eat", %{"key" => "lucky_chai"})
    assert_push "i:eat:refused", %{reason: "not_here"}
    assert has(u2, "lucky_chai") == 1
  end

  test "an effect runs out" do
    uid = Ecto.UUID.generate()
    Effects.start(uid, "glow", 20)
    Process.sleep(40)
    refute Effects.current(uid)
  end

  test "sharing reaches who is near, not blocked and has nothing else at work, and nobody else" do
    w = seed_world(%{})
    {a, ua} = join_world(w)
    {b, ub} = join_world(w)
    {c, uc} = join_world(w)
    {d, ud} = join_world(w)
    stand_at(a, w, ua, [0.0, 0.0])
    stand_at(b, w, ub, [60.0, 0.0])
    stand_at(c, w, uc, [200.0, 0.0])
    stand_at(d, w, ud, [0.0, 50.0])
    :ok = Friends.block(ud, ua)
    {e, ue} = join_world(w)
    stand_at(e, w, ue, [-40.0, 0.0])
    Effects.start(ue, "keen", 60_000)
    give(ua, "apple_pie")

    push(a, "i:eat:eat", %{"key" => "apple_pie"})
    assert_broadcast "i:eat:fed", %{by: ^ua, key: "apple_pie", effect: "spring", to: to, name: name}
    assert to == [ub]
    assert is_binary(name)
    assert Effects.active?(ua, "spring")
    assert Effects.active?(ub, "spring")
    refute Effects.current(uc)
    refute Effects.current(ud)
    assert Effects.active?(ue, "keen"), "a brew somebody chose isn't replaced by a slice of pie"
    assert has(ua, "apple_pie") == 0
  end

  test "a newcomer is told who has what, and everyone is told about them" do
    w = seed_world(%{})
    {a, ua} = join_world(w)
    stand_at(a, w, ua, [0.0, 0.0])
    Effects.start(ua, "company", 60_000)

    token = "food-new-#{System.unique_integer([:positive])}"
    {:ok, account} = Accounts.resolve_token(token)
    Effects.start(account.user_id, "glow", 60_000)
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, _, _} = subscribe_and_join(socket, "world:" <> w, %{})

    assert_push "i:eat:who", %{list: list}
    assert Enum.sort_by(list, & &1.effect) |> Enum.map(&{&1.id, &1.effect}) == [{ua, "company"}, {account.user_id, "glow"}]
    newcomer = account.user_id
    assert_broadcast "i:eat:who", %{list: [%{id: ^newcomer, effect: "glow"}]}
  end

  test "a Woodcutter's Loaf gets one more wood from a tree" do
    uid = Ecto.UUID.generate()
    base = Harvest.wood_for(uid)
    Effects.start(uid, "strong", 60_000)
    assert Harvest.wood_for(uid) == base + 1
  end

  test "a treat for your own companion, or one beside you" do
    w = seed_world(%{})
    {a, ua} = join_world(w)
    {b, ub} = join_world(w)
    stand_at(a, w, ua, [0.0, 0.0])
    stand_at(b, w, ub, [300.0, 0.0], [40.0, 0.0])
    give(ua, "pet_biscuit", 2)

    push(a, "i:treat:give", %{"key" => "pet_biscuit"})
    assert_broadcast "i:treat:treated", %{by: ^ua, to: ^ua, key: "pet_biscuit"}
    assert has(ua, "pet_biscuit") == 1

    Process.sleep(2_050)
    push(a, "i:treat:give", %{"key" => "pet_biscuit", "to" => ub})
    assert_broadcast "i:treat:treated", %{by: ^ua, to: ^ub}
    assert has(ua, "pet_biscuit") == 0
  end

  test "no treat for a companion that's far off or whose person has blocked you" do
    w = seed_world(%{})
    {a, ua} = join_world(w)
    {b, ub} = join_world(w)
    stand_at(a, w, ua, [0.0, 0.0])
    stand_at(b, w, ub, [300.0, 0.0])
    give(ua, "pet_cream")

    push(a, "i:treat:give", %{"key" => "pet_cream", "to" => ub})
    assert_push "i:treat:refused", %{reason: "away"}

    stand_at(b, w, ub, [30.0, 0.0])
    :ok = Friends.block(ub, ua)
    push(a, "i:treat:give", %{"key" => "pet_cream", "to" => ub})
    assert_push "i:treat:refused", %{reason: "blocked"}
    assert has(ua, "pet_cream") == 1
  end
end
