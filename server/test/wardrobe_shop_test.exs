defmodule Server.WardrobeShopTest do
  @moduledoc "The clothes and hats the tailor and the hatter sell: wearable once bought, and not before."
  use Server.DataCase, async: false

  alias Server.{Accounts, Catalog, Economy, Look, Shops, WorldItems}

  @bought %{"hatter" => "hat", "tailor" => nil}

  defp seed do
    Server.Fishing.seed_definitions()
    Server.Crafting.seed_definitions()
    Server.Harvest.seed_definitions()
    Server.Circuit.seed_definitions()
    Server.Tea.seed_definitions()
    Catalog.seed_definitions()
    {:ok, items} = WorldItems.check_unique(Server.Seeds.seed_cores())
    WorldItems.seed(items)
  end

  defp player do
    {:ok, a} = Accounts.resolve_token("wear-#{System.unique_integer([:positive])}")
    a.user_id
  end

  defp entries, do: for({id, _} <- @bought, e <- Shops.get(id)["entries"], do: {id, e})

  test "everything locked is sold by the tailor or the hatter, once, for 40 to 160 coins" do
    sold = for {_, e} <- entries(), do: e["unlock"]
    locked = for {field, values} <- Look.rules()["locked"], v <- values, do: "#{field}:#{v}"
    assert Enum.sort(sold) == Enum.sort(locked)

    for {_, e} <- entries() do
      assert e["coins"] in 40..160, e["id"]
      assert e["needs"] != %{} and length(e["color"]) == 3 and e["desc"] != ""
    end
  end

  test "a piece can be worn once bought, and not before" do
    seed()
    uid = player()

    for {shop_id, e} <- entries() do
      shop = Shops.get(shop_id)
      [field, value] = String.split(e["unlock"], ":")

      {:ok, before} = Look.put(uid, %{field => value})
      assert before[field] == Look.defaults()[field], "#{e["unlock"]} worn before it was bought"

      for {k, id} <- WorldItems.ids(Map.keys(e["needs"])) do
        {:ok, _} = Economy.grant_stack(uid, id, e["needs"][k], txn_type: "reward")
      end

      {:ok, _} = Economy.grant_currency(uid, "coins", e["coins"], txn_type: "reward")
      purse = Economy.balance(uid, "coins")
      assert {:ok, %{unlock: unlock, balance: left}} = Shops.buy(uid, shop, e["id"])
      assert left == purse - e["coins"]
      assert unlock == e["unlock"]
      assert Enum.find(Shops.view(uid, shop).entries, &(&1.id == e["id"])).owned
      assert Shops.buy(uid, shop, e["id"]) == {:error, :have}

      {:ok, after_} = Look.put(uid, %{field => value})
      assert after_[field] == value
      assert Look.get(uid)[field] == value
    end

    # ...and only by whoever bought it
    {:ok, other} = Look.put(player(), %{"hat" => "witch"})
    assert other["hat"] == ""
  end
end
