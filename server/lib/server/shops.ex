defmodule Server.Shops do
  @moduledoc """
  THE SHOPS of the new Bazaar (docs/shops-kit.md, docs/bazaar-revamp-design.md): one set of rules for all of them. A shop
  is a file in `priv/shops/<id>.json`; where it stands is its world's spec (`shops: [{"id", "at": [x, y], "reach"}]`).

  A shop's `entries` are what it sells or makes: `coins` and `needs` (`%{key => how many}`, any item in the game) for
  `count` of `makes`. An entry may instead have

    * `makes_one_of`: `[[key, weight], ...]`, one of them, nobody knows which (a geode cracked open);
    * `unlock`: `"field:value"`, something to wear (`Server.Look`), sold once;
    * `special`: something with a window of its own (the carpenter's house). Shown, never bought here.

  `buys` is what it takes: `prices` (`%{key => coins}`: more than the fishmonger pays, for what this trade wants) and
  `categories` (everything of a kind, at the item's own `sell`).

  Every deal is ONE transaction through `Server.Economy`, ledgered, and only while you stand at the counter and its keeper is
  in (`Server.KeeperRounds`).
  """
  alias Server.{Catalog, Economy, Hotbar, KeeperRounds, Look, Repo}

  @files Path.wildcard(Path.join(__DIR__, "../../priv/shops/*.json"))
  for f <- @files, do: @external_resource(f)
  @shops @files |> Enum.map(&(&1 |> File.read!() |> Jason.decode!())) |> Map.new(&{&1["id"], &1})

  @reach 90.0
  @max_at_once 20
  @currency "coins"

  @doc "Every shop, by id."
  def all, do: @shops

  @doc "One shop, or nil."
  def get(id), do: Map.get(@shops, id)

  @doc "Where a shop stands in this world (its spec entry), or nil."
  def place(core, id) when is_map(core) do
    core |> Map.get("shops", []) |> List.wrap() |> Enum.find(&(is_map(&1) and &1["id"] == id))
  end

  def place(_core, _id), do: nil

  @doc """
  Whether somebody at `pos` can deal with shop `id` right now: `{:ok, shop}`, or `{:error, :no_shop | :away | :keeper_out}`.
  """
  def at(core, id, pos, now_ms) do
    shop = get(id)
    place = place(core, id)

    cond do
      shop == nil or place == nil -> {:error, :no_shop}
      not near?(pos, place["at"], place["reach"] || @reach) -> {:error, :away}
      KeeperRounds.out?(core, id, now_ms) -> {:error, :keeper_out}
      true -> {:ok, shop}
    end
  end

  defp near?([x, y], [sx, sy], r) when is_number(x) and is_number(y), do: (x - sx) * (x - sx) + (y - sy) * (y - sy) <= r * r
  defp near?(_pos, _at, _r), do: false

  @doc "A shop as its window shows it: names, pictures and colours filled in, and what this player already owns of it."
  def view(user_id, shop) do
    keys =
      Enum.flat_map(shop["entries"], fn e ->
        [e["makes"] | Map.keys(e["needs"] || %{})] ++ Enum.map(e["makes_one_of"] || [], &hd/1)
      end) ++ Map.keys(prices(shop))

    defs = keys |> Enum.reject(&is_nil/1) |> Enum.uniq() |> Catalog.definitions()
    unlocks = Look.unlocks(user_id)

    %{
      id: shop["id"],
      name: shop["name"],
      keeper: shop["keeper"],
      greeting: shop["greeting"],
      balance: Economy.balance(user_id, @currency),
      entries: Enum.flat_map(shop["entries"], &entry_view(&1, defs, unlocks, user_id)),
      buys: %{
        categories: get_in(shop, ["buys", "categories"]) || [],
        prices: for({k, p} <- prices(shop), defs[k], do: %{key: k, item_def_id: defs[k].item_def_id, coins: p})
      }
    }
  end

  defp entry_view(e, defs, unlocks, user_id) do
    base = %{
      id: e["id"],
      coins: e["coins"] || 0,
      count: e["count"] || 1,
      line: e["line"] || "",
      needs: for({k, n} <- e["needs"] || %{}, defs[k], do: Map.put(describe(defs[k]), :quantity, n)),
      owned: false
    }

    cond do
      e["special"] ->
        [Map.merge(base, %{special: e["special"], name: e["name"], key: e["icon"] || "", category: "", desc: ""})]

      e["unlock"] ->
        [Map.merge(base, %{unlock: e["unlock"], name: e["name"], key: e["icon"] || "", category: "clothes",
           color: e["color"], desc: e["desc"] || "", owned: e["unlock"] in unlocks})]

      e["makes_one_of"] ->
        [Map.merge(base, %{name: e["name"], key: e["icon"] || "", category: "material", desc: ""})]

      d = defs[e["makes"]] ->
        # (a tool is for keeping: one is enough, so its row says you have it)
        owned = d.category == "tool" and Economy.owned_quantity(user_id, d.item_def_id) > 0
        [base |> Map.merge(describe(d)) |> Map.put(:owned, owned)]

      true ->
        []
    end
  end

  defp describe(d) do
    a = d.base_attributes || %{}
    %{item_def_id: d.item_def_id, key: a["key"], name: d.name, category: d.category, color: a["color"], desc: a["desc"] || ""}
  end

  defp prices(shop), do: get_in(shop, ["buys", "prices"]) || %{}

  @doc """
  Buy entry `entry_id` of `shop`, `n` times over (once for a tool or something to wear). `{:ok, %{key, name, count, balance, unlock}}`
  or `{:error, reason}` with nothing moved: `:no_entry`, `:have`, `:not_enough` (something to bring), `:insufficient_funds`.
  `pick` is a 0..1 number, for what nobody knows beforehand.
  """
  def buy(user_id, shop, entry_id, n \\ 1, pick \\ :rand.uniform()) do
    e = Enum.find(shop["entries"], &(&1["id"] == entry_id))
    n = if is_integer(n), do: n |> max(1) |> min(@max_at_once), else: 1

    cond do
      e == nil or e["special"] -> {:error, :no_entry}
      e["unlock"] -> buy_unlock(user_id, shop, e)
      true -> buy_item(user_id, shop, e, n, pick)
    end
  end

  defp buy_unlock(user_id, shop, e) do
    if e["unlock"] in Look.unlocks(user_id) do
      {:error, :have}
    else
      deal(user_id, shop, e, 1, fn _opts ->
        :ok = Look.unlock(user_id, e["unlock"])
        %{key: e["icon"] || "", name: e["name"], count: 1, unlock: e["unlock"]}
      end)
    end
  end

  defp buy_item(user_id, shop, e, n, pick) do
    key = if e["makes_one_of"], do: weighted(e["makes_one_of"], pick), else: e["makes"]
    d = Catalog.definitions([key])[key]
    tool = d != nil and d.category == "tool"
    n = if tool or e["makes_one_of"], do: 1, else: n

    cond do
      d == nil -> {:error, :no_entry}
      tool and Economy.owned_quantity(user_id, d.item_def_id) > 0 -> {:error, :have}
      true ->
        deal(user_id, shop, e, n, fn opts ->
          count = (e["count"] || 1) * n
          give(user_id, d, count, opts)
          if tool, do: Hotbar.place(user_id, d.item_def_id)
          %{key: key, name: d.name, count: count, unlock: nil}
        end)
    end
  end

  # One transaction: what you bring, then the coins, then what you get.
  defp deal(user_id, shop, e, n, get) do
    opts = [txn_type: "craft", context: %{"shop" => shop["id"], "entry" => e["id"]}, correlation_id: Ecto.UUID.generate()]
    needs = e["needs"] || %{}
    defs = Catalog.definitions(Map.keys(needs))

    Repo.transaction(fn ->
      for {k, q} <- needs do
        with %{item_def_id: id} <- defs[k], {:ok, _left} <- Economy.consume(user_id, id, q * n, opts) do
          :ok
        else
          nil -> Repo.rollback(:no_entry)
          {:error, reason} -> Repo.rollback(reason)
        end
      end

      coins = (e["coins"] || 0) * n

      balance =
        if coins > 0 do
          case Economy.sink_currency(user_id, @currency, coins, opts) do
            {:ok, b} -> b
            {:error, reason} -> Repo.rollback(reason)
          end
        else
          Economy.balance(user_id, @currency)
        end

      Map.put(get.(opts), :balance, balance)
    end)
  end

  defp give(user_id, d, count, opts) do
    result = if d.stackable, do: Economy.grant_stack(user_id, d.item_def_id, count, opts), else: Economy.grant_item(user_id, d.item_def_id, opts)

    case result do
      {:ok, _} -> :ok
      {:error, reason} -> Repo.rollback(reason)
    end
  end

  @doc "One of `[[key, weight], ...]`, by a 0..1 number."
  def weighted(list, pick) do
    total = Enum.reduce(list, 0, fn [_, w], t -> t + w end)
    target = min(max(pick, 0.0), 0.999_999) * total

    Enum.reduce_while(list, 0, fn [k, w], t -> if target < t + w, do: {:halt, k}, else: {:cont, t + w} end)
  end

  @doc "What this shop pays for one of an item definition, or nil if it doesn't want it."
  def price(shop, %{base_attributes: a, category: c}) do
    prices(shop)[a["key"]] || if(c in (get_in(shop, ["buys", "categories"]) || []), do: a["sell"])
  end

  def price(_shop, _d), do: nil

  @doc "Sell `quantity` (or `:all`) of an item to this shop. As `Server.Economy.sell/4`."
  def sell(user_id, shop, item_def_id, quantity) do
    case price(shop, Economy.item_definition(item_def_id)) do
      p when is_integer(p) and p > 0 -> Economy.sell(user_id, item_def_id, quantity, price: p)
      _ -> {:error, :not_bought_here}
    end
  end
end
