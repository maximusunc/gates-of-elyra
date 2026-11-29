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
  @ttl 30 * 86_400_000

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
      assert {:ok, claims, nil, row} = Nooks.claim(c(), %{}, 1, "u1", "Mossy Wren", 1_000, @ttl)
      assert row == %{nook: 1, by: "u1", name: "Mossy Wren", arrangement: Nooks.default_arrangement(c()), shelf: nil, visited: 1_000}
      assert claims == %{1 => row}
      assert Nooks.owned_by(claims, "u1") == 1
      assert Nooks.owned_by(claims, "u2") == nil
    end

    test "one each: claiming another lets the old one go" do
      {:ok, claims, nil, _} = Nooks.claim(c(), %{}, 0, "u1", "A", 1_000, @ttl)
      {:ok, claims, nil, _} = Nooks.claim(c(), claims, 1, "u2", "B", 1_000, @ttl)
      assert {:ok, claims, 0, _} = Nooks.claim(c(), claims, 2, "u1", "A", 2_000, @ttl)
      assert Map.keys(claims) |> Enum.sort() == [1, 2]
      assert claims[2].by == "u1"
    end

    test "someone else's, or your own, can't be claimed" do
      {:ok, claims, nil, _} = Nooks.claim(c(), %{}, 0, "u1", "A", 1_000, @ttl)
      assert {:error, :taken} = Nooks.claim(c(), claims, 0, "u2", "B", 2_000, @ttl)
      assert {:error, :yours} = Nooks.claim(c(), claims, 0, "u1", "A", 2_000, @ttl)
    end

    test "a nook whose owner hasn't been back for 30 days is free again" do
      {:ok, claims, nil, _} = Nooks.claim(c(), %{}, 0, "u1", "A", 1_000, @ttl)
      assert {:error, :taken} = Nooks.claim(c(), claims, 0, "u2", "B", 1_000 + @ttl - 1, @ttl)
      assert {:ok, claims2, nil, _} = Nooks.claim(c(), claims, 0, "u2", "B", 1_000 + @ttl, @ttl)
      assert claims2[0].by == "u2"
      refute Nooks.expired?(claims[0], 1_000 + @ttl - 1, @ttl)
      assert Nooks.expired?(claims[0], 1_000 + @ttl, @ttl)
    end

    test "pruning lapsed claims" do
      claims = %{
        0 => %{nook: 0, by: "a", visited: 0},
        1 => %{nook: 1, by: "b", visited: 10 * 86_400_000},
        2 => %{nook: 2, by: "c", visited: nil}
      }

      {kept, freed} = Nooks.prune(claims, 31 * 86_400_000, @ttl)
      assert Map.keys(kept) == [1]
      assert freed == [0, 2]
    end

    test "a visit is only written now and then" do
      assert Nooks.stale_visit?(%{visited: 0}, 3_600_000, 3_600_000)
      refute Nooks.stale_visit?(%{visited: 0}, 3_599_999, 3_600_000)
      refute Nooks.stale_visit?(nil, 10, 1)
    end

    test "the release time comes from config" do
      assert Nooks.release_ms() == 30 * 86_400_000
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
      2 => %{nook: 2, by: "b", name: "B", arrangement: %{}, shelf: nil, visited: 5},
      0 => %{nook: 0, by: "a", name: "A", arrangement: %{"pot" => "fern"}, shelf: %{"label" => "x"}, visited: 5}
    }

    assert [%{nook: 0, by: "a", name: "A", arrangement: %{"pot" => "fern"}, shelf: %{"label" => "x"}}, %{nook: 2}] =
             Nooks.views(claims)

    refute Map.has_key?(hd(Nooks.views(claims)), :visited)
  end
end
