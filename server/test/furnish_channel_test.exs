defmodule Server.FurnishChannelTest do
  @moduledoc "Furnishing over the channel: only the owner, in their own home; a visitor there sees it change and gets it with the spec."
  use Server.ChannelCase, async: false
  alias Server.{Accounts, Catalog, Economy, Friends, Homes, House, UserSocket}

  setup do
    Server.Fishing.seed_definitions()
    Catalog.seed_definitions()
    :ok
  end

  defp uid(token) do
    {:ok, account} = Accounts.resolve_token(token)
    account.user_id
  end

  defp join_home(token, owner_id) do
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, _, socket} = subscribe_and_join(socket, "world:home:" <> owner_id, %{})
    socket
  end

  test "the owner furnishes; a friend visiting sees it and can't change it" do
    n = System.unique_integer([:positive])
    {t, ft} = {"furn-#{n}", "friend-#{n}"}
    owner = uid(t)
    friend = uid(ft)
    :ok = befriend(owner, friend)
    Homes.set_house(owner, %{"started_at" => House.now() - 10_000_000, "placed" => %{}})
    bed = Catalog.id("bed_oak")
    {:ok, _} = Economy.grant_stack(owner, bed)
    {:ok, _} = Economy.grant_stack(friend, bed)

    socket = join_home(t, owner)
    visitor = join_home(ft, owner)

    push(visitor, "i:furnish:place", %{"spot" => "bed", "item_def_id" => bed})
    assert_push "i:furnish:refused", %{reason: "not_home"}
    assert Economy.owned_quantity(friend, bed) == 1

    push(socket, "i:furnish:place", %{"spot" => "bed", "item_def_id" => bed})
    assert_broadcast "i:furnish:furnished", %{owner: ^owner, placed: %{"bed" => %{"key" => "bed_oak"}}, tank_capacity: 3}
    assert Economy.owned_quantity(owner, bed) == 0

    house =
      Server.HomeWorld.definition(owner, friend).spec["core"]["buildings"] |> Enum.find(&(&1["view"] == "house"))

    assert house["house"]["placed"]["bed"]["item_def_id"] == bed
  end

  defp befriend(a, b) do
    Friends.request(a, b)
    Friends.accept(b, a)
    :ok
  end
end
