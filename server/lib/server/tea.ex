defmodule Server.Tea do
  @moduledoc """
  DROWSE-TEA (Dozewood, docs/dozewood-replay-design.md, "Third pass", B; issue #182): a thing to make, carry and
  share. Herbs grow wild in the wood (a world spec's `pickups`, picked up like the Riverbank's stones through
  `Server.Harvest`, and back a few minutes later for everyone); the kettle over the Hollow Fire brews two of them
  into a **cup of drowse-tea**, a real item in your inventory like fish or wood: it sits on your hotbar, can be
  traded, poured for someone (`give`), and carried to any world. Sipping one while seated is the sink.

  What a cup does is the client's (your companion gets drowsy faster at a nap spot for a while); nothing here
  depends on it, so a cup is never needed for anything.

  The rules are pure functions (`herbs/0`, `pick/2`, `kettle/1`, `near?/3`, `allow?/3`); `brew/2`, `sip/1` and
  `give/2` are each ONE ledgered transaction through `Server.Economy`, so nothing is lost or made from nothing.
  Tested on its own (test/tea_test.exs) for the pure part; the channel's tests cover the rest.
  """

  alias Server.{Economy, Hotbar, ItemDefinition, Repo}

  @cup_id 248

  # The herbs, by the pickup `kind` that gives them. Fishmonger buys them for a coin (`sell`).
  @herbs [
    %{id: 245, kind: "drowsy_blossom", name: "Drowsy Blossom", color: [0.86, 0.80, 1.0]},
    %{id: 246, kind: "moss_mint", name: "Moss-mint", color: [0.52, 0.80, 0.62]},
    %{id: 247, kind: "sleepbud", name: "Lilac Sleepbud", color: [0.72, 0.58, 0.90]}
  ]

  # Herbs a cup takes when a world's spec doesn't say (its `hangout.tea.herbs`), and the most it may ask.
  @default_per_cup 2
  @max_per_cup 6

  # How near the kettle you must stand (the client offers "Brew" a little nearer), and how near someone you must
  # be to pour them a cup. Generous: positions arrive at ~20 Hz.
  @kettle_reach 90.0
  @give_reach 180.0

  # Between one player's brews, sips and pours (ms): a calm pace, not a flood.
  @gaps %{brew: 800, sip: 2_500, give: 800}

  def cup_id, do: @cup_id
  def herbs, do: @herbs
  def herb_ids, do: Enum.map(@herbs, & &1.id)
  def give_reach, do: @give_reach

  @doc "What a herb pickup of this kind gives (an item definition id), or nil."
  def herb_item(kind), do: Enum.find_value(@herbs, fn h -> if h.kind == kind, do: h.id end)

  @doc "The herb pickups' kinds, to their item ids (folded into Server.Harvest's pickups)."
  def pickup_items, do: Map.new(@herbs, &{&1.kind, &1.id})

  @doc "The herbs and the cup, as item definitions."
  def item_defs do
    herbs =
      for h <- @herbs do
        %{
          item_def_id: h.id,
          name: h.name,
          category: "material",
          slot: nil,
          stackable: true,
          base_attributes: %{"key" => h.kind, "color" => h.color, "sell" => 1}
        }
      end

    cup = %{
      item_def_id: @cup_id,
      name: "Cup of Drowse-tea",
      category: "drink",
      slot: "hand",
      stackable: true,
      base_attributes: %{"key" => "drowse_tea", "use" => "sip", "color" => [0.84, 0.66, 0.46]}
    }

    herbs ++ [cup]
  end

  @doc "Upsert the herbs' and the cup's item definitions (idempotent)."
  def seed_definitions do
    for attrs <- item_defs() do
      # (struct/1 rather than %ItemDefinition{}, so this module compiles on its own for its standalone test)
      struct(ItemDefinition)
      |> ItemDefinition.changeset(attrs)
      |> Repo.insert!(
        on_conflict: {:replace, [:name, :category, :slot, :stackable, :base_attributes]},
        conflict_target: :item_def_id
      )
    end

    :ok
  end

  # ── the rules (pure) ──

  @doc """
  A world's kettle: `%{at: {x, y}, per_cup: n}` from its spec core's `hangout.tea` (`kettle` [x, y], `herbs`), or
  nil for a world without one.
  """
  @spec kettle(map() | nil) :: map() | nil
  def kettle(core) when is_map(core) do
    case get_in(core, ["hangout", "tea"]) do
      %{"kettle" => [x, y]} = t when is_number(x) and is_number(y) ->
        per =
          case Map.get(t, "herbs") do
            n when is_integer(n) -> n |> max(1) |> min(@max_per_cup)
            _ -> @default_per_cup
          end

        # THE WORLD KIT: which items go in (item keys: the world's own, `Server.WorldItems`); [] for Dozewood's herbs.
        %{at: {x, y}, per_cup: per, ingredients: keys(Map.get(t, "ingredients"))}

      _ ->
        nil
    end
  end

  def kettle(_core), do: nil

  @doc false
  def keys(list) when is_list(list), do: list |> Enum.filter(&(is_binary(&1) and &1 != "")) |> Enum.uniq() |> Enum.take(8)
  def keys(_), do: []

  @doc """
  The item ids a recipe's ingredient keys stand for (the world kit's `ingredients` / `seed_items`): Dozewood's herbs
  when there are no keys, else every key that names an item (unknown ones left out).
  """
  @spec ingredient_ids([String.t()]) :: [integer()]
  def ingredient_ids([]), do: herb_ids()
  def ingredient_ids(keys), do: keys |> Server.WorldItems.ids() |> Map.values() |> Enum.sort()

  @doc "Whether `pos` ([x, y]) is near enough the kettle to brew."
  @spec at_kettle?(map() | nil, list() | nil) :: boolean()
  def at_kettle?(%{at: {x, y}}, pos), do: near?(pos, [x, y], @kettle_reach)
  def at_kettle?(_kettle, _pos), do: false

  @doc "Whether two positions ([x, y]) are within `r` of each other (false if either is missing)."
  @spec near?(list() | nil, list() | nil, number()) :: boolean()
  def near?([ax, ay], [bx, by], r) when is_number(ax) and is_number(ay) and is_number(bx) and is_number(by),
    do: (ax - bx) * (ax - bx) + (ay - by) * (ay - by) <= r * r

  def near?(_a, _b, _r), do: false

  @doc """
  Which herbs a cup takes from what you hold (`%{item_id => quantity}`): `n` in all, drawn from the biggest
  stacks first (ties by id), so a brew never strips a rare kind while you have plenty of another. `{:ok,
  [{item_id, count}]}` (by id) or `{:error, :not_enough}`.
  """
  @spec pick(%{integer() => integer()}, pos_integer(), [integer()]) ::
          {:ok, [{integer(), pos_integer()}]} | {:error, :not_enough}
  def pick(holdings, n, ids \\ herb_ids()) when is_map(holdings) and is_integer(n) and n > 0 do
    held = for id <- Enum.sort(Enum.uniq(ids)), q = max(Map.get(holdings, id, 0), 0), q > 0, do: {id, q}

    if Enum.reduce(held, 0, fn {_, q}, acc -> acc + q end) < n do
      {:error, :not_enough}
    else
      taken =
        Enum.reduce(1..n, Map.new(held), fn _, left ->
          {id, _} = Enum.max_by(Enum.sort(left), fn {id, q} -> {q, -id} end)
          Map.update!(left, id, &(&1 - 1))
        end)

      used =
        for {id, q} <- held, d = q - Map.get(taken, id, 0), d > 0, do: {id, d}

      {:ok, Enum.sort(used)}
    end
  end

  @doc "Whether one player's `act` (:brew, :sip or :give) may go ahead `now` (monotonic ms), after their last at `last`."
  @spec allow?(atom(), integer() | nil, integer()) :: boolean()
  def allow?(_act, nil, _now), do: true
  def allow?(act, last, now), do: now - last >= Map.fetch!(@gaps, act)

  # ── the moves (one ledgered transaction each) ──

  @doc """
  Brew a cup at a kettle that takes `per_cup` herbs: the herbs consumed (`pick/2`), the cup granted and put on the
  hotbar. `{:ok, %{cups, used}}` (how many cups you now hold, and which herbs went in) or `{:error, :not_enough}`.
  """
  @spec brew(Ecto.UUID.t(), pos_integer(), [integer()]) :: {:ok, map()} | {:error, atom()}
  def brew(user_id, per_cup, ids \\ herb_ids()) do
    correlation_id = Ecto.UUID.generate()
    opts = [txn_type: "craft", context: %{"recipe" => "drowse_tea"}, correlation_id: correlation_id]
    holdings = Map.new(ids, &{&1, Economy.owned_quantity(user_id, &1)})

    with {:ok, used} <- pick(holdings, per_cup, ids) do
      Repo.transaction(fn ->
        for {id, n} <- used do
          case Economy.consume(user_id, id, n, opts) do
            {:ok, _} -> :ok
            {:error, reason} -> Repo.rollback(reason)
          end
        end

        case Economy.grant_stack(user_id, @cup_id, 1, opts) do
          {:ok, _} -> :ok
          {:error, reason} -> Repo.rollback(reason)
        end

        Hotbar.place(user_id, @cup_id)
        %{cups: Economy.owned_quantity(user_id, @cup_id), used: for({id, n} <- used, do: %{item_def_id: id, quantity: n})}
      end)
    end
  end

  @doc """
  The item id of a drink by its key: the cup of drowse-tea (`"drowse_tea"`), or any world's own item of category
  "drink" (Lingerlong's bar, `Server.WorldItems`). nil for anything else, so only a drink can be sipped.
  """
  @spec drink_id(term()) :: integer() | nil
  def drink_id("drowse_tea"), do: @cup_id

  def drink_id(key) when is_binary(key) and byte_size(key) in 1..32 do
    import Ecto.Query, only: [from: 2]

    from(d in ItemDefinition,
      where: fragment("?->>'key'", d.base_attributes) == ^key and d.category == "drink",
      select: d.item_def_id,
      limit: 1
    )
    |> Repo.one()
  end

  def drink_id(_key), do: nil

  @doc "Sip a drink (the sink; the cup of drowse-tea unless another drink's id is given). `{:ok, left}` or `{:error, :not_enough}`. The last one leaves the hotbar."
  @spec sip(Ecto.UUID.t(), integer()) :: {:ok, non_neg_integer()} | {:error, atom()}
  def sip(user_id, item_id \\ @cup_id) do
    case Economy.consume(user_id, item_id, 1, txn_type: "consume", context: %{"source" => "sip"}) do
      {:ok, 0} ->
        Hotbar.remove(user_id, item_id)
        {:ok, 0}

      other ->
        other
    end
  end

  @doc """
  Pour a cup for someone: one cup out of `from`'s inventory and into `to`'s, in one transaction under one
  correlation id (a gift, ledgered both ways), and onto their hotbar. `{:ok, left}` (cups `from` still holds) or
  `{:error, :not_enough}`.
  """
  @spec give(Ecto.UUID.t(), Ecto.UUID.t()) :: {:ok, non_neg_integer()} | {:error, atom()}
  def give(from, to) do
    correlation_id = Ecto.UUID.generate()
    opts = [txn_type: "gift", context: %{"item" => "drowse_tea", "from" => from, "to" => to}, correlation_id: correlation_id]

    Repo.transaction(fn ->
      left =
        case Economy.consume(from, @cup_id, 1, opts) do
          {:ok, left} -> left
          {:error, reason} -> Repo.rollback(reason)
        end

      case Economy.grant_stack(to, @cup_id, 1, opts) do
        {:ok, _} -> :ok
        {:error, reason} -> Repo.rollback(reason)
      end

      if left == 0, do: Hotbar.remove(from, @cup_id)
      Hotbar.place(to, @cup_id)
      left
    end)
  end
end
