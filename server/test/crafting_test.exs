defmodule Server.CraftingTest do
  @moduledoc """
  The lantern and the firefly (Server.Crafting): the tinker (Server.Shops) makes a lantern from a sea-glass, a firefly
  and a driftwood plus a fee, all in one ledgered transaction, onto the hotbar; and the firefly jars.
  """
  use Server.DataCase, async: true

  alias Server.{Accounts, Crafting, Economy, Fishing, Hotbar, Shops}

  setup do
    Fishing.seed_definitions()
    Crafting.seed_definitions()
    {:ok, account} = Accounts.resolve_token("craft-#{System.unique_integer([:positive])}")
    {:ok, uid: account.user_id}
  end

  defp stock(uid) do
    for id <- [241, 250, 242], do: {:ok, _} = Economy.grant_stack(uid, id)
    :ok
  end

  defp make(uid, what), do: Shops.buy(uid, Shops.get("tinker"), what)

  test "a lantern from a sea-glass, a firefly and a driftwood, for 10 coins", %{uid: uid} do
    stock(uid)
    coins = Economy.balance(uid, "coins")
    assert {:ok, %{key: "lantern", name: "Lantern", balance: balance}} = make(uid, "lantern")
    assert balance == coins - 10
    assert Economy.owned_quantity(uid, 4) == 1
    for id <- [241, 250, 242], do: assert(Economy.owned_quantity(uid, id) == 0)
    assert 4 in Hotbar.slots(uid)
    assert Economy.ledger_balance(uid, "coins") == Economy.balance(uid, "coins")
  end

  test "missing a material, or the fee, makes nothing and takes nothing", %{uid: uid} do
    {:ok, _} = Economy.grant_stack(uid, 241)
    {:ok, _} = Economy.grant_stack(uid, 250)
    assert {:error, :not_enough} = make(uid, "lantern")
    assert Economy.owned_quantity(uid, 241) == 1 and Economy.owned_quantity(uid, 250) == 1

    {:ok, _} = Economy.grant_stack(uid, 242)
    {:ok, _} = Economy.sink_currency(uid, "coins", Economy.balance(uid, "coins"))
    assert {:error, :insufficient_funds} = make(uid, "lantern")
    for id <- [241, 250, 242], do: assert(Economy.owned_quantity(uid, id) == 1)
    assert Economy.owned_quantity(uid, 4) == 0

    assert {:error, :no_entry} = make(uid, "dragon")
  end

  test "the firefly jars are only where they are" do
    core = %{
      "props" => [
        %{"id" => "bench", "position" => [0, 0]},
        %{"id" => "jar", "position" => [500, 500], "firefly_jar" => true}
      ]
    }

    assert Crafting.at_firefly_jar?(core, [540.0, 530.0])
    refute Crafting.at_firefly_jar?(core, [700.0, 700.0])
    refute Crafting.at_firefly_jar?(core, [0.0, 0.0])
    refute Crafting.at_firefly_jar?(%{}, [0.0, 0.0])
  end

  test "one firefly at a time: room for one, none while you carry it, room again once it's in a lantern", %{uid: uid} do
    assert Crafting.firefly_room?(uid)
    {:ok, _} = Economy.grant_stack(uid, 250)
    refute Crafting.firefly_room?(uid)
    {:ok, _} = Economy.grant_stack(uid, 241)
    {:ok, _} = Economy.grant_stack(uid, 242)
    {:ok, _} = make(uid, "lantern")
    assert Crafting.firefly_room?(uid)
  end
end
