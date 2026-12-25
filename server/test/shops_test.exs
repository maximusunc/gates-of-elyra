defmodule Server.ShopsTest do
  @moduledoc "The new Bazaar's shops (Server.Shops), its items (Server.Catalog), and when a keeper steps out (Server.KeeperRounds)."
  use Server.DataCase, async: true

  alias Server.{Accounts, Catalog, Economy, Hotbar, KeeperRounds, Shops, WorldItems}

  @rounds %{
    "slot_s" => 270, "min_slots" => 6, "speed" => 46, "sign_s" => 3.6, "unsign_s" => 2.4, "still" => %{"weekday" => 2},
    "terraces" => [
      %{"salt" => 11, "keepers" => [
        %{"shop" => "tea", "trips" => [%{"path" => [[0, 0], [30, 40], [130, 40]], "stay" => [40, 120], "face" => [0, 1]}]},
        %{"shop" => "rods", "trips" => [%{"path" => [[0, 0], [0, 200]], "stay" => [30, 160]}, %{"path" => [[0, 0], [90, 0]], "stay" => [60, 60]}]}
      ]},
      %{"salt" => 5, "keepers" => for(i <- 1..7, do: %{"shop" => "s#{i}", "trips" => [%{"path" => [[0, 0], [i * 20, 0]], "stay" => [50, 200]}]})}
    ]
  }
  @core %{"rounds" => @rounds, "shops" => [%{"id" => "tinker", "at" => [100, 100]}, %{"id" => "tea", "at" => [0, 0], "reach" => 50}]}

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
    {:ok, a} = Accounts.resolve_token("shop-#{System.unique_integer([:positive])}")
    a.user_id
  end

  test "every item is its own: ids and keys, ids kept clear of the worlds'" do
    items = Catalog.items()
    assert length(Enum.uniq_by(items, & &1["id"])) == length(items)
    assert length(Enum.uniq_by(items, & &1["key"])) == length(items)

    for i <- items do
      assert i["id"] in 2000..3999, i["key"]
      assert i["key"] =~ ~r/^[a-z][a-z0-9_]{0,23}$/, i["key"]
      assert length(i["color"]) == 3 and i["desc"] != ""
    end
  end

  test "everything a shop asks for, makes or buys is a real item, and everything it asks for can be found or made" do
    seed()
    made = for {_, s} <- Shops.all(), e <- s["entries"], k <- [e["makes"] | Enum.map(e["makes_one_of"] || [], &hd/1)], k, uniq: true, do: k

    for {id, s} <- Shops.all() do
      assert length(Enum.uniq_by(s["entries"], & &1["id"])) == length(s["entries"]), id
      keys = Enum.flat_map(s["entries"], fn e -> [e["makes"] | Map.keys(e["needs"] || %{})] end) ++ Map.keys(s["buys"]["prices"] || %{})
      keys = keys |> Enum.reject(&is_nil/1) |> Enum.uniq()
      assert keys -- Map.keys(Catalog.definitions(keys)) == [], id

      for e <- s["entries"], {k, _} <- e["needs"] || %{}, i = Catalog.get(k), do: assert(i["source"] || k in made, "#{id} asks for #{k}")
    end

    for i <- Catalog.items(), do: assert(i["source"] || i["key"] in made, "nobody sells #{i["key"]}")
  end

  test "no deal makes money: what a shop makes is never worth more than what went into it, sold anywhere" do
    seed()
    best = fn key -> d = Catalog.definitions([key])[key]; Shops.all() |> Enum.map(fn {_, s} -> Shops.price(s, d) || 0 end) |> Enum.max() |> max(d.base_attributes["sell"] || 0) end

    for {id, s} <- Shops.all(), e <- s["entries"], e["makes"] do
      cost = (e["coins"] || 0) + Enum.sum(for {k, n} <- e["needs"] || %{}, do: n * best.(k))
      assert best.(e["makes"]) * (e["count"] || 1) <= cost, "#{id}: #{e["id"]}"
    end
  end

  test "a tool is made once, in one ledgered go, and lands on the hotbar" do
    seed()
    uid = player()
    shop = Shops.get("tinker")
    assert {:error, :not_enough} = Shops.buy(uid, shop, "hammer")
    for {k, n} <- [{"stone", 3}, {"wood", 2}], do: Economy.grant_stack(uid, WorldItems.ids([k])[k], n)
    {:ok, _} = Economy.grant_currency(uid, "coins", 100)
    before = Economy.balance(uid, "coins")
    assert {:ok, %{key: "hammer", count: 1, balance: b}} = Shops.buy(uid, shop, "hammer", 5)
    assert b == before - 35
    assert Economy.owned_quantity(uid, 243) == 0
    assert Catalog.id("hammer") in Hotbar.slots(uid)
    assert {:error, :have} = Shops.buy(uid, shop, "hammer")
    assert Economy.ledger_balance(uid, "coins") == Economy.balance(uid, "coins")
    assert Enum.find(Shops.view(uid, shop).entries, &(&1.id == "hammer")).owned
  end

  test "too poor: what you brought stays with you" do
    seed()
    uid = player()
    {:ok, _} = Economy.sink_currency(uid, "coins", Economy.balance(uid, "coins"))
    {:ok, _} = Economy.grant_stack(uid, 243, 2)
    assert {:error, :insufficient_funds} = Shops.buy(uid, Shops.get("tinker"), "pan")
    assert Economy.owned_quantity(uid, 243) == 2
    assert {:error, :no_entry} = Shops.buy(uid, Shops.get("carpenter"), "house")
  end

  test "several at once, and a geode nobody knows the inside of" do
    seed()
    uid = player()
    {:ok, _} = Economy.grant_currency(uid, "coins", 200)
    assert {:ok, %{count: 6}} = Shops.buy(uid, Shops.get("baker"), "pet_biscuit", 3)
    assert Economy.owned_quantity(uid, Catalog.id("pet_biscuit")) == 6
    {:ok, _} = Economy.grant_stack(uid, Catalog.id("geode"), 1)
    assert {:ok, %{key: "crystal_plum"}} = Shops.buy(uid, Shops.get("tinker"), "crack_geode", 1, 0.0)
    assert Shops.weighted([["a", 1], ["b", 1]], 0.99) == "b"
  end

  test "a shop pays its own price for what it wants, and nothing for what it doesn't" do
    seed()
    uid = player()
    {:ok, _} = Economy.grant_stack(uid, Catalog.id("clay"), 3)
    assert {:ok, %{coins: 9, left: 0}} = Shops.sell(uid, Shops.get("potter"), Catalog.id("clay"), :all)
    {:ok, _} = Economy.grant_stack(uid, Catalog.id("wing_moonlace"), 1)
    assert {:error, :not_bought_here} = Shops.sell(uid, Shops.get("gardener"), Catalog.id("wing_moonlace"), 1)
    assert {:error, :not_bought_here} = Shops.sell(uid, Shops.get("potter"), 200, 1)
  end

  test "only at the counter, and only while the keeper is in" do
    assert {:ok, %{"id" => "tinker"}} = Shops.at(@core, "tinker", [150, 120], 0)
    assert {:error, :away} = Shops.at(@core, "tinker", [300, 100], 0)
    assert {:error, :away} = Shops.at(@core, "tinker", nil, 0)
    assert {:error, :no_shop} = Shops.at(@core, "potter", [100, 100], 0)
    gone = Enum.find(0..200_000, &KeeperRounds.out?(@core, "tea", &1 * 1000)) * 1000
    assert {:error, :keeper_out} = Shops.at(@core, "tea", [0, 0], gone)
  end

  test "keepers: one away from a terrace at a time, one to four minutes, never twice in twenty, nobody on market day" do
    ids = for i <- 1..7, do: "s#{i}"
    day = 86_400
    first = 20_000 * day
    # four days that aren't market day, a look every second
    seen =
      for s <- first..(first + 4 * day - 1), Integer.mod(div(s, day), 7) != 2, reduce: %{} do
        acc ->
          out = Enum.filter(ids, &KeeperRounds.out?(@core, &1, s * 1000))
          assert length(out) <= 1
          Enum.reduce(out, acc, fn id, a -> Map.update(a, id, [s], &[s | &1]) end)
      end

    assert map_size(seen) == 7

    for {_id, times} <- seen do
      runs = times |> Enum.reverse() |> Enum.chunk_while([], fn t, acc -> if acc == [] or t == hd(acc) + 1, do: {:cont, [t | acc]}, else: {:cont, acc, [t]} end, fn acc -> {:cont, acc, []} end)
      for r <- runs, do: assert(length(r) in 50..240)
      starts = Enum.map(runs, &List.last/1)
      for [a, b] <- Enum.chunk_every(starts, 2, 1, :discard), do: assert(b - a >= 20 * 60)
    end

    market = 7 * 2860 + 2
    for s <- 0..(day - 1)//5, id <- ["tea", "rods"], do: refute(KeeperRounds.out?(@core, id, (market * day + s) * 1000))
  end

  test "the client works a trip out the same way (the shared vectors)" do
    path = Path.expand("../../gates-of-elyra/tests/world_fixtures/keeper_rounds_vectors.json", __DIR__)

    if System.get_env("WRITE_VECTORS") == "1" do
      cases =
        for i <- 0..399, id <- ["tea", "rods", "s3", "s7"] do
          ms = 1_760_000_000_000 + i * 97_531
          t = KeeperRounds.trip(@core, id, ms)
          [id, ms, t && [t.trip, t.elapsed_ms, t.total_ms, t.walk_ms, t.stay_ms]]
        end

      kept = Enum.filter(cases, &List.last/1) ++ Enum.take_every(Enum.reject(cases, &List.last/1), 20)
      File.write!(path, Jason.encode!(%{rounds: @rounds, cases: kept}))
    end

    %{"rounds" => rounds, "cases" => cases} = path |> File.read!() |> Jason.decode!()
    assert Enum.count(cases, &List.last/1) > 60

    for [id, ms, want] <- cases do
      t = KeeperRounds.trip(%{"rounds" => rounds}, id, ms)
      assert (t && [t.trip, t.elapsed_ms, t.total_ms, t.walk_ms, t.stay_ms]) == want
    end
  end

  test "the bar can be arranged" do
    uid = player()
    Hotbar.place(uid, 10)
    Hotbar.place(uid, 11)
    assert Hotbar.put(uid, 0, 11) == [11, 10, nil, nil, nil]
    assert Hotbar.put(uid, 4, 2021) == [11, 10, nil, nil, 2021]
    assert Hotbar.put(uid, 0, nil) == [nil, 10, nil, nil, 2021]
    assert Hotbar.put(uid, 9, 10) == [nil, 10, nil, nil, 2021]
  end

  test "a day's rewards are counted" do
    uid = player()
    assert {0, nil} = Economy.rewards_today(uid, "hedge_maze")
    {:ok, _} = Economy.grant_currency(uid, "coins", 3, txn_type: "reward", context: %{"source" => "hedge_maze"})
    assert {1, s} = Economy.rewards_today(uid, "hedge_maze")
    assert s >= 0 and s < 60
    assert {0, nil} = Economy.rewards_today(uid, "salamander_hunt")
  end
end
