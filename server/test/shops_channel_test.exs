defmodule Server.ShopsChannelTest do
  @moduledoc "The shops, the item bar and an item's own server code, over the channel (docs/shops-kit.md)."
  use Server.ChannelCase, async: false
  alias Server.{Accounts, Catalog, Economy, UserSocket, World, Worlds}

  setup do
    Server.Fishing.seed_definitions()
    Server.Harvest.seed_definitions()
    Catalog.seed_definitions()
    # (found among all the modules the first time it is asked, which takes longer than a test waits)
    Server.ItemHook.registry()
    :ok
  end

  defp seed_world(core) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{world_id: world_id, slug: "sh-#{System.unique_integer([:positive])}", name: "Craft",
        display_types: ["2d"], version: 1, spec: %{"core" => core, "profiles" => %{"2d" => %{}}}})

    world_id
  end

  defp join_world(world_id) do
    token = "shc-#{System.unique_integer([:positive])}"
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

  @core %{"shops" => [%{"id" => "tinker", "at" => [100.0, 100.0]}, %{"id" => "baker", "at" => [400.0, 100.0]}]}

  test "a shop is looked into, bought from and sold to, at its counter only" do
    w = seed_world(@core)
    {socket, uid} = join_world(w)
    {:ok, _} = Economy.grant_currency(uid, "coins", 100)
    for {id, n} <- [{243, 3}, {244, 2}], do: {:ok, _} = Economy.grant_stack(uid, id, n)

    stand_at(socket, w, uid, [700.0, 700.0])
    push(socket, "shop_open", %{"shop" => "tinker"})
    assert_push "shop_refused", %{shop: "tinker", reason: "away"}

    stand_at(socket, w, uid, [110.0, 120.0])
    push(socket, "shop_open", %{"shop" => "tinker"})
    assert_push "shop", %{id: "tinker", entries: entries}
    assert Enum.any?(entries, &(&1.id == "hammer" and not &1.owned))

    push(socket, "shop_buy", %{"shop" => "tinker", "entry" => "hammer"})
    assert_push "shop_done", %{shop: "tinker", key: "hammer", count: 1}
    hammer = Catalog.id("hammer")
    assert_push "hotbar", %{slots: [^hammer | _]}
    push(socket, "shop_buy", %{"shop" => "tinker", "entry" => "hammer"})
    assert_push "shop_refused", %{entry: "hammer", reason: "have"}
    push(socket, "shop_buy", %{"shop" => "baker", "entry" => "pet_biscuit"})
    assert_push "shop_refused", %{shop: "baker", reason: "away"}

    {:ok, _} = Economy.grant_stack(uid, Catalog.id("cog"), 2)
    push(socket, "shop_sell", %{"shop" => "tinker", "item_def_id" => Catalog.id("cog"), "quantity" => "all"})
    assert_push "sold", %{quantity: 2}
  end

  test "what's carried says what it's for, and can be put on the bar" do
    w = seed_world(%{})
    {socket, uid} = join_world(w)
    assert_push "inventory", %{items: []}
    assert_push "hotbar", %{slots: [nil, nil, nil, nil, nil]}
    {:ok, _} = Economy.grant_item(uid, Catalog.id("net"))
    net = Catalog.id("net")
    push(socket, "hotbar_put", %{"slot" => 3, "item_def_id" => net})
    assert_push "hotbar", %{slots: [_, _, _, ^net, _]}
    push(socket, "hotbar_put", %{"slot" => 2, "item_def_id" => Catalog.id("spade")})
    refute_push "hotbar", %{}, 100
    push(socket, "i:test_thing:poke", %{"id" => "rock1"})
    assert_push "inventory", %{items: items}
    assert %{use: "net", desc: "" <> _} = Enum.find(items, &(&1.key == "net"))
  end

  test "an item's own code: its answers, its state, and what it takes for everyone" do
    w = seed_world(%{})
    {socket, _uid} = join_world(w)
    push(socket, "i:test_thing:poke", %{"id" => "rock1"})
    assert_push "i:test_thing:poked", %{n: 1}
    assert_broadcast "harvested", %{id: "rock1"}
    push(socket, "i:test_thing:poke", %{"id" => "rock2"})
    assert_push "i:test_thing:poked", %{n: 2}
    push(socket, "i:nobody:poke", %{})
    push(socket, "i:dev:stock", %{})
    assert_push "i:dev:refused", %{reason: "not_here"}
  end
end
