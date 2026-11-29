defmodule Server.MoonHollowTest do
  use ExUnit.Case, async: true

  alias Server.MoonHollow, as: M

  defp core, do: %{"hangout" => %{"moon_hollow" => %{"at" => [1300, -1000], "reach" => 70, "coins" => 5}}}

  test "config reads the glade, and a world without one has none" do
    assert %{at: {1300, -1000}, reach: 70.0, coins: 5} = M.config(core())
    assert M.config(%{}) == nil
    assert M.config(nil) == nil
    assert M.config(%{"hangout" => %{"moon_hollow" => %{"at" => "nowhere"}}}) == nil
    assert %{reach: 70.0, coins: 5} = M.config(%{"hangout" => %{"moon_hollow" => %{"at" => [0, 0], "coins" => -3}}})
  end

  test "a rest is a small whole number, or nothing" do
    assert M.rest(0) == 0
    assert M.rest(3) == 3
    assert M.rest(2.0) == 2
    assert M.rest(2.5) == nil
    assert M.rest(-1) == nil
    assert M.rest(99) == nil
    assert M.rest("1") == nil
    assert M.rest(nil) == nil
  end

  test "partners: here, not us, and asleep in the same spot" do
    rests = %{"a" => 2, "b" => 2.0, "c" => 1, "d" => nil, "me" => 2}
    assert M.partners(2, rests, "me", ["a", "b", "c", "d", "me", "ghost", "a", 7]) == ["a", "b"]
    assert M.partners(1, rests, "me", ["a", "c"]) == ["c"]
    assert M.partners(nil, rests, "me", ["a"]) == []
    assert M.partners(2, rests, "me", "a") == []
    assert M.partners(2, rests, "me", []) == []
    many = Map.new(1..9, &{"p#{&1}", 0})
    assert length(M.partners(0, many, "me", Map.keys(many))) == 4
  end

  test "judge: the glade, after a shared dream, standing in it" do
    cfg = M.config(core())
    assert M.judge(nil, [1300, -1000], true) == {:error, "no_hollow"}
    assert M.judge(cfg, [1300, -1000], false) == {:error, "no_dream"}
    assert M.judge(cfg, [1340, -980], true) == :ok
    assert M.judge(cfg, [1500, -1000], true) == {:error, "away"}
    assert M.judge(cfg, nil, true) == {:error, "away"}
  end

  test "pages, the day's correlation id and the pace" do
    assert M.together_page("Mossy Wren") == "together:Mossy Wren"
    assert String.length(M.together_page(String.duplicate("x", 100))) == 9 + 40
    assert M.hollow_page() == "hollow:moon"
    a = M.gift_correlation("u1", 20_420)
    assert a == M.gift_correlation("u1", 20_420)
    assert a != M.gift_correlation("u1", 20_421)
    assert a != M.gift_correlation("u2", 20_420)
    assert a =~ ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
    assert M.allow?(nil, 0)
    refute M.allow?(1000, 1500)
    assert M.allow?(1000, 2000)
  end
end
