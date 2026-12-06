defmodule Server.Worlds.LrKite do
  @moduledoc """
  LOFTREACH's YOUR OWN KITE and PAPER BIRDS (docs/worlds/loftreach.md, the owner's yes of 2026-12-06): the pure rules
  the hook (`Server.Worlds.Loftreach`) judges by, and the kite kept on its item.

    * A kite's LOOK is one choice from each of the spec's authored lists (`own_kite.shapes`, `colors`, `tails`), kept on
      the kite's inventory item as `"s.c.t"` (indices): `encode/1`, `decode/2`, `valid?/2`. The client's LrKite is held to
      the same vectors. Nothing is typed and nothing is drawn freehand.
    * Flying: who is flying what is shared, timed state in `Server.Lamps` (`"lr_fly:<user id>:<look>"`), so a newcomer
      is told on joining (`fliers/1`); landing puts the entry out (`land/2`).
    * Today's paper colour for a paper bird (`paper_today/3`, `Server.DayClock.shuffle`, the same as the client's).
  """
  import Ecto.Query
  alias Server.{DayClock, Economy, InventoryItem, Lamps, Repo}

  @fly "lr_fly:"

  @doc "A look as \"s.c.t\"."
  @spec encode([integer()]) :: String.t()
  def encode([s, c, t]) when is_integer(s) and is_integer(c) and is_integer(t), do: "#{s}.#{c}.#{t}"
  def encode(_), do: ""

  @doc "\"s.c.t\" back to `[s, c, t]`, or nil when it isn't a choice from lists of `sizes` ([shapes, colours, tails])."
  @spec decode(term(), [integer()]) :: [integer()] | nil
  def decode(s, sizes) when is_binary(s) do
    with [_, _, _] = parts <- String.split(s, "."),
         nums when length(nums) == 3 <- for(p <- parts, {n, ""} <- [Integer.parse(p)], do: n),
         true <- valid?(nums, sizes) do
      nums
    else
      _ -> nil
    end
  end

  def decode(_s, _sizes), do: nil

  @doc "Whether `look` is one whole choice from each list (`sizes` = [n shapes, n colours, n tails])."
  @spec valid?(term(), [integer()]) :: boolean()
  def valid?([_, _, _] = look, [_, _, _] = sizes) do
    Enum.zip(look, sizes) |> Enum.all?(fn {v, n} -> is_integer(v) and v >= 0 and v < n end)
  end

  def valid?(_look, _sizes), do: false

  @doc "The list sizes of a spec's `own_kite` block."
  @spec sizes(map()) :: [integer()]
  def sizes(cfg) when is_map(cfg), do: for(k <- ["shapes", "colors", "tails"], do: length(List.wrap(cfg[k])))
  def sizes(_), do: [0, 0, 0]

  @doc "Today's paper colour: an index into `n` papers (the same as the client's LrKite.paper_today), or -1."
  @spec paper_today(integer(), integer(), integer()) :: integer()
  def paper_today(day, n, salt) do
    case DayClock.shuffle(day, n, 1, salt) do
      [p | _] -> p
      _ -> -1
    end
  end

  # ── the kite on its item ──

  @doc "The look kept on `user_id`'s kite (item `kite_id`), \"s.c.t\", or nil when they have none."
  @spec look(Ecto.UUID.t(), integer()) :: String.t() | nil
  def look(user_id, kite_id) do
    case kite_row(user_id, kite_id) do
      nil -> nil
      row -> Map.get(row.attributes || %{}, "look") || "0.0.0"
    end
  end

  @doc """
  Make `user_id` a kite (item `kite_id`) in look `enc`: `cost` coins into the tin (a ledgered sink) and the kite onto
  their bag with its look on it, in ONE transaction. `{:ok, balance}`, `{:error, :have}` (they have one: restyle it),
  `{:error, :coins}`.
  """
  @spec make(Ecto.UUID.t(), integer(), String.t(), non_neg_integer(), map()) :: {:ok, integer()} | {:error, atom()}
  def make(user_id, kite_id, enc, cost, context) do
    Repo.transaction(fn ->
      if kite_row(user_id, kite_id), do: Repo.rollback(:have)
      opts = [txn_type: "buy", context: Map.put(context, "source", "lr_kite")]

      balance =
        if cost > 0 do
          case Economy.sink_currency(user_id, "coins", cost, opts) do
            {:ok, bal} -> bal
            {:error, _} -> Repo.rollback(:coins)
          end
        else
          Economy.balance(user_id, "coins")
        end

      case Economy.grant_item(user_id, kite_id, [attributes: %{"look" => enc}] ++ opts) do
        {:ok, _} -> balance
        {:error, _} -> Repo.rollback(:coins)
      end
    end)
  end

  @doc "Re-dress `user_id`'s kite in look `enc` (free). `:ok`, or `{:error, :none}` when they have no kite."
  @spec restyle(Ecto.UUID.t(), integer(), String.t()) :: :ok | {:error, :none}
  def restyle(user_id, kite_id, enc) do
    case kite_row(user_id, kite_id) do
      nil ->
        {:error, :none}

      row ->
        row |> InventoryItem.changeset(%{attributes: Map.put(row.attributes || %{}, "look", enc)}) |> Repo.update!()
        :ok
    end
  end

  defp kite_row(user_id, kite_id) do
    Repo.one(
      from(i in InventoryItem,
        where: i.user_id == ^user_id and i.item_def_id == ^kite_id and i.quantity > 0,
        order_by: [asc: i.inserted_at],
        limit: 1
      )
    )
  end

  # ── who is flying what (Server.Lamps) ──

  @doc "`user_id` is flying a kite in look `enc` in `world_id`, for up to `ms` (topped up each time they let it out)."
  @spec fly(String.t(), String.t(), String.t(), pos_integer()) :: :ok
  def fly(world_id, user_id, enc, ms) do
    land(world_id, user_id)
    Lamps.light(world_id, @fly <> user_id <> ":" <> enc, ms)
    :ok
  end

  @doc "`user_id`'s kite in `world_id` is down (every entry of theirs put out)."
  @spec land(String.t(), String.t()) :: :ok
  def land(world_id, user_id) do
    prefix = @fly <> user_id <> ":"
    for %{id: id} <- Lamps.lit(world_id), String.starts_with?(id, prefix), do: Lamps.light(world_id, id, 0)
    :ok
  end

  @doc "Every kite flying in `world_id` right now: `[%{by, look}]`."
  @spec fliers(String.t()) :: [map()]
  def fliers(world_id) do
    for %{id: @fly <> rest} <- Lamps.lit(world_id),
        [by, enc] <- [String.split(rest, ":", parts: 2)],
        do: %{by: by, look: enc}
  end
end
