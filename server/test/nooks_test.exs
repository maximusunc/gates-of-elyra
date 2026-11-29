defmodule Server.NooksTest do
  # Pure rules: runs on its own, without the app (see Server.Nooks).
  use ExUnit.Case, async: true

  alias Server.Nooks

  @core %{
    "hangout" => %{
      "nooks" => %{
        "nooks" => [%{"at" => [100, 200]}, %{"at" => [400, 200]}, "x", %{"at" => [700, 200]}],
        "slots" => [
          %{"key" => "cushion", "choices" => [%{"key" => "lilac"}, %{"key" => "moss"}, %{"key" => "none"}], "default" => "moss"},
          %{"key" => "rest", "choices" => [%{"key" => "none"}, %{"key" => "hammock"}, %{"key" => "bench"}]},
          %{"key" => "pot", "choices" => ["none", "fern"], "default" => "nope"},
          %{"key" => "", "choices" => ["a"]},
          %{"key" => "empty", "choices" => []}
        ]
      }
    }
  }

  defp c, do: Nooks.config(@core)

  describe "the world's nooks" do
    test "spots and slots from the spec, malformed ones skipped" do
      cfg = c()
      assert cfg.spots == [{100, 200}, {400, 200}, {700, 200}]
      assert Enum.map(cfg.slots, & &1.key) == ["cushion", "rest", "pot"]
      assert Enum.find(cfg.slots, &(&1.key == "rest")).default == "none"
      # a default that isn't a choice falls back to the first
      assert Enum.find(cfg.slots, &(&1.key == "pot")).default == "none"
      assert Nooks.default_arrangement(cfg) == %{"cushion" => "moss", "rest" => "none", "pot" => "none"}
    end

    test "a world without any has none" do
      assert Nooks.config(%{}) == nil
      assert Nooks.config(nil) == nil
      assert Nooks.config(%{"hangout" => %{"nooks" => %{"nooks" => []}}}) == nil
    end

    test "standing in one" do
      assert {:ok, {100, 200}} = Nooks.check(c(), 0, [120, 230])
      assert {:error, :away} = Nooks.check(c(), 0, [300, 200])
      assert {:error, :no_nook} = Nooks.check(c(), 3, [700, 200])
      assert {:error, :no_nook} = Nooks.check(c(), -1, [100, 200])
      assert {:error, :away} = Nooks.check(c(), 0, nil)
      # arranging reaches a little further
      assert {:ok, _} = Nooks.check_arrange(c(), 0, [200, 230])
    end

    test "a calm pace" do
      assert Nooks.allow?(nil, 5)
      refute Nooks.allow?(1_000, 1_500)
      assert Nooks.allow?(1_000, 2_000)
      assert Nooks.allow?(1_000, 1_300, :arrange)
      refute Nooks.allow?(1_000, 1_100, :arrange)
    end
  end

  describe "arranging" do
    test "only the authored choices, and a slot left out keeps what it had" do
      cur = %{"cushion" => "lilac", "rest" => "bench", "pot" => "none"}
      assert {:ok, %{"cushion" => "lilac", "rest" => "hammock", "pot" => "none"}} = Nooks.arrange(c(), %{"rest" => "hammock"}, cur)
      assert {:ok, %{"cushion" => "moss", "rest" => "none", "pot" => "fern"}} = Nooks.arrange(c(), %{"pot" => "fern"}, %{})
      assert {:error, :bad} = Nooks.arrange(c(), %{"rest" => "throne"}, cur)
      assert {:error, :bad} = Nooks.arrange(c(), %{"sofa" => "none"}, cur)
      assert {:error, :bad} = Nooks.arrange(c(), %{"rest" => 3}, cur)
      assert {:error, :bad} = Nooks.arrange(c(), "rest", cur)
    end

    test "a stored choice no longer on the list goes back to its default" do
      assert {:ok, %{"cushion" => "moss"}} = Nooks.arrange(c(), %{}, %{"cushion" => "gold", "old" => "x"})
      assert {:ok, a} = Nooks.arrange(c(), %{}, %{"old" => "x"})
      refute Map.has_key?(a, "old")
    end
  end

  describe "claiming" do
    test "a free nook is yours, at its defaults" do
      assert {:ok, claims, nil, row} = Nooks.claim(c(), %{}, 1, "u1", "Mossy Wren")
      assert row == %{nook: 1, by: "u1", name: "Mossy Wren", arrangement: Nooks.default_arrangement(c()), shelf: nil, show: []}
      assert claims == %{1 => row}
      assert Nooks.owned_by(claims, "u1") == 1
      assert Nooks.owned_by(claims, "u2") == nil
    end

    test "one each: claiming another lets the old one go" do
      {:ok, claims, nil, _} = Nooks.claim(c(), %{}, 0, "u1", "A")
      {:ok, claims, nil, _} = Nooks.claim(c(), claims, 1, "u2", "B")
      assert {:ok, claims, 0, _} = Nooks.claim(c(), claims, 2, "u1", "A")
      assert Map.keys(claims) |> Enum.sort() == [1, 2]
      assert claims[2].by == "u1"
    end

    test "someone else's, or your own, can't be claimed" do
      {:ok, claims, nil, _} = Nooks.claim(c(), %{}, 0, "u1", "A")
      assert {:error, :taken} = Nooks.claim(c(), claims, 0, "u2", "B")
      assert {:error, :yours} = Nooks.claim(c(), claims, 0, "u1", "A")
    end

    test "a nook is laid out the way you last had one" do
      mem = %{arrangement: %{"cushion" => "lilac", "rest" => "hammock", "pot" => "fern"}, shelf: %{"label" => "x"}}
      assert {:ok, _, nil, row} = Nooks.claim(c(), %{}, 0, "u1", "A", mem)
      assert row.arrangement == %{"cushion" => "lilac", "rest" => "hammock", "pot" => "fern"}
      # (this spec has no shelf slot: nothing stands on one)
      assert row.shelf == nil
      # a choice since taken off the list goes back to its default; a slot it never had comes at its default
      assert {:ok, _, nil, row} = Nooks.claim(c(), %{}, 0, "u1", "A", %{arrangement: %{"cushion" => "gold"}, shelf: nil})
      assert row.arrangement == %{"cushion" => "moss", "rest" => "none", "pot" => "none"}
      assert {:ok, _, nil, row} = Nooks.claim(c(), %{}, 0, "u1", "A", %{arrangement: "junk"})
      assert row.arrangement == Nooks.default_arrangement(c())
    end

    test "a remembered shelf stands on the shelf again" do
      shelf_core = put_in(@core, ["hangout", "nooks", "slots"], [%{"key" => "shelf", "choices" => ["none", "shelf"]}])
      cfg = Nooks.config(shelf_core)
      mem = %{arrangement: %{"shelf" => "shelf"}, shelf: %{"label" => "a hedge seed"}}
      assert {:ok, _, nil, %{shelf: %{"label" => "a hedge seed"}}} = Nooks.claim(cfg, %{}, 0, "u1", "A", mem)
      mem = %{arrangement: %{"shelf" => "none"}, shelf: %{"label" => "a hedge seed"}}
      assert {:ok, _, nil, %{shelf: nil}} = Nooks.claim(cfg, %{}, 0, "u1", "A", mem)
    end

    test "letting it go" do
      {:ok, claims, nil, _} = Nooks.claim(c(), %{}, 1, "u1", "A")
      assert {%{}, 1} = Nooks.release(claims, "u1")
      assert {^claims, nil} = Nooks.release(claims, "u2")
    end

    test "a calm pace for letting go" do
      assert Nooks.allow?(1_000, 1_300, :release)
      refute Nooks.allow?(1_000, 1_100, :release)
    end
  end

  describe "while you're here, and 3 minutes after" do
    @g 180_000
    @k {"w", "u1"}

    test "the grace is 3 minutes, from config" do
      assert Nooks.grace_ms() == 180_000
    end

    test "leaving starts a grace; the nook is freed only when it's over" do
      a = Nooks.away_new() |> Nooks.arrive(@k, :tab1)
      assert Nooks.here?(a, @k)
      {a, deadline} = Nooks.depart(a, @k, :tab1, true, 1_000, @g)
      assert deadline == 1_000 + @g
      refute Nooks.here?(a, @k)
      assert {[], ^a} = Nooks.due(a, 1_000 + @g - 1)
      assert Nooks.next_deadline(a) == 1_000 + @g
      {over, a} = Nooks.due(a, 1_000 + @g)
      assert over == [@k]
      assert Nooks.next_deadline(a) == nil
    end

    test "coming back within the grace cancels it" do
      {a, _} = Nooks.away_new() |> Nooks.arrive(@k, :tab1) |> Nooks.depart(@k, :tab1, true, 0, @g)
      a = Nooks.arrive(a, @k, :tab2)
      assert {[], _} = Nooks.due(a, 10 * @g)
    end

    test "with two tabs (or devices), the grace starts only when the last one goes" do
      a = Nooks.away_new() |> Nooks.arrive(@k, :tab1) |> Nooks.arrive(@k, :tab2) |> Nooks.arrive(@k, :tab2)
      {a, nil} = Nooks.depart(a, @k, :tab1, true, 0, @g)
      assert Nooks.here?(a, @k)
      assert {[], _} = Nooks.due(a, 10 * @g)
      {a, d} = Nooks.depart(a, @k, :tab2, true, 5, @g)
      assert d == 5 + @g
      assert {[@k], _} = Nooks.due(a, 5 + @g)
    end

    test "someone without a nook leaves no grace behind" do
      {a, nil} = Nooks.away_new() |> Nooks.arrive(@k, :tab1) |> Nooks.depart(@k, :tab1, false, 0, @g)
      assert a == Nooks.away_new()
    end

    test "after a restart every stored claim gets a fresh grace, unless its owner is here" do
      a = Nooks.away_new() |> Nooks.start_grace(@k, 100, @g)
      assert {[@k], _} = Nooks.due(a, 100 + @g)
      b = Nooks.away_new() |> Nooks.arrive({"w", "u2"}, :tab) |> Nooks.start_grace({"w", "u2"}, 100, @g)
      assert Nooks.next_deadline(b) == nil
    end
  end

  describe "the shelf" do
    @cards [
      {"seed", %{"keepsake" => %{"label" => "a hedge seed", "color" => [0.4, 0.7, 0.4]}}},
      {"stone", %{"keepsake" => %{"label" => "an answering stone", "color" => [0.8, 0.5, 0.3, 1.0]}}},
      {"bare", %{}}
    ]

    test "the favourite keepsake, else the newest find with a keepsake" do
      assert Nooks.shelf_find(["stone", "seed"], @cards) == %{"label" => "an answering stone", "color" => [0.8, 0.5, 0.3]}
      assert Nooks.shelf_find(["gone", "seed"], @cards) == %{"label" => "a hedge seed", "color" => [0.4, 0.7, 0.4]}
      # the newest find has no keepsake card: a plain curio
      assert Nooks.shelf_find([], @cards) == nil
      assert Nooks.shelf_find([], Enum.take(@cards, 2)) == %{"label" => "an answering stone", "color" => [0.8, 0.5, 0.3]}
      assert Nooks.shelf_find([], []) == nil
    end
  end

  test "views, by nook" do
    claims = %{
      2 => %{nook: 2, by: "b", name: "B", arrangement: %{}, shelf: nil},
      0 => %{nook: 0, by: "a", name: "A", arrangement: %{"pot" => "fern"}, shelf: %{"label" => "x"}}
    }

    assert [%{nook: 0, by: "a", name: "A", arrangement: %{"pot" => "fern"}, shelf: %{"label" => "x"}, show: []}, %{nook: 2}] =
             Nooks.views(claims)

  end

  test "what was on show comes back with a claim laid out from memory" do
    remembered = %{arrangement: %{"cushion" => "lilac"}, shelf: nil, show: ["whittle:fox"]}
    {:ok, _claims, nil, row} = Nooks.claim(c(), %{}, 0, "u1", "A", remembered)
    assert row.show == ["whittle:fox"]
    assert Nooks.view(row).show == ["whittle:fox"]
    assert Nooks.view(Map.delete(row, :show)).show == []
  end
end
