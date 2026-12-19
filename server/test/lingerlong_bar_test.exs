defmodule Server.LingerlongBarTest do
  @moduledoc "Lingerlong's bar (Server.Worlds.Lingerlong): its pure rules, held to the client's LoungeBar vectors."
  use ExUnit.Case, async: true

  alias Server.Worlds.Lingerlong

  @core %{
    "lingerlong" => %{
      "bar" => %{
        "at" => [-540, -30],
        "reach" => 270,
        "salt" => 731,
        "drinks" => for({k, p} <- [{"a", 2}, {"b", 2}, {"c", 2}, {"d", 2}, {"e", 1}, {"f", 2}], do: %{"key" => k, "price" => p})
      }
    }
  }

  # days 20440..20451 (tests/test_lounge_bar.gd holds the same)
  @specials ~w(e c f c a e d b f d e b)

  test "today's special matches the client's vectors" do
    bar = Lingerlong.bar(@core)
    assert for(d <- 20440..20451, do: Lingerlong.special(d, bar)) == @specials
  end

  test "the bar block is read and cleaned" do
    bar = Lingerlong.bar(@core)
    assert bar.at == {-540, -30}
    assert bar.reach == 270
    assert length(bar.drinks) == 6
    assert Lingerlong.bar(%{}) == nil
    assert Lingerlong.bar(%{"lingerlong" => %{"bar" => %{"at" => [0, 0], "drinks" => []}}}) == nil
    bad = Lingerlong.bar(%{"lingerlong" => %{"bar" => %{"at" => [0, 0], "drinks" => [%{"key" => "x", "price" => -3}]}}})
    assert [%{key: "x", price: 2}] = bad.drinks
  end

  test "the special is a coin less, never under nothing" do
    assert Lingerlong.price_today(%{key: "a", price: 2}, "a") == 1
    assert Lingerlong.price_today(%{key: "a", price: 2}, "b") == 2
    assert Lingerlong.price_today(%{key: "a", price: 0}, "a") == 0
  end

  test "the lounge's own bar: every drink is one of its items, of category drink" do
    core = "priv/world_seeds/lingerlong.json" |> File.read!() |> Jason.decode!()
    bar = Lingerlong.bar(core)
    items = Map.new(Server.WorldItems.from_core(core), &{&1.key, &1})
    assert length(bar.drinks) >= 5
    for d <- bar.drinks, do: assert(items[d.key].category == "drink", d.key)
  end
end
