defmodule Server.WorldItems do
  @moduledoc """
  THE WORLD KIT's items (docs/world-kit.md, "Items a world adds"): a world declares the small things that are its
  own (a herb, a shell, a petal, a pebble) in its spec core's `items`, instead of a new item module per world.

      "items": [
        {"id": 1201, "key": "eb_cockle", "name": "Cockle Shell", "category": "material",
         "color": [0.92, 0.84, 0.74], "sell": 1, "pickup": "a cockle shell"}
      ]

    * `id`: an item definition id from the world's own block (docs/world-kit.md lists them; 1000..9999, never a
      built-in's). `key`: lower_snake_case, unique across every world (prefix it with the world's two letters).
    * `category`: "material" (a thing to gather, brew, plant or sell), "trinket" or "food"; "drink" (held in the hand
      and sipped while you sit, anywhere: `Server.Tea.sip/2`; Lingerlong's bar pours them); or "fish" / "rare_fish" for
      a world's own catch (its spec's `fishing.catches`, `Server.Fishing.catches_for/1`): a fish sells to the
      fishmonger, a rare fish goes in the tank at home.
    * `color`: [r, g, b] 0..1, the item's tint (its icon, and the pickup lying on the ground).
    * `sell`: what the fishmonger pays for one (0 or missing: she won't buy it).
    * `pickup`: what the thing is called lying on the ground; with it, the world's `pickups` may use the key as a
      `kind` (picked up like the Riverbank's stones, back after a while for everyone; `Server.Harvest`).

  Every world's items are upserted as item definitions when the seed worlds are (`Server.Seeds`); `check_unique/1`
  refuses two worlds giving the same id or key (and the test suite checks the committed seeds).

  Pure functions apart from `seed/1`.
  """

  alias Server.{ItemDefinition, Repo}

  @min_id 1000
  @max_id 9999
  @categories ~w(material trinket food drink fish rare_fish)
  @max_items 32

  @doc "The items a spec core declares, validated (bad entries are dropped): `[%{id, key, name, category, color, sell, pickup}]`."
  @spec from_core(map() | nil) :: [map()]
  def from_core(core) when is_map(core) do
    case Map.get(core, "items") do
      list when is_list(list) ->
        list
        |> Enum.flat_map(&parse/1)
        |> Enum.uniq_by(& &1.id)
        |> Enum.uniq_by(& &1.key)
        |> Enum.take(@max_items)

      _ ->
        []
    end
  end

  def from_core(_core), do: []

  defp parse(%{"id" => id, "key" => key, "name" => name} = it)
       when is_integer(id) and id >= @min_id and id <= @max_id and is_binary(key) and is_binary(name) do
    if Regex.match?(~r/^[a-z][a-z0-9_]{0,31}$/, key) and byte_size(name) in 1..40 do
      category = if it["category"] in @categories, do: it["category"], else: "material"

      [
        %{
          id: id,
          key: key,
          name: name,
          category: category,
          color: color(it["color"]),
          sell: if(is_integer(it["sell"]) and it["sell"] > 0, do: it["sell"], else: nil),
          pickup: if(is_binary(it["pickup"]) and it["pickup"] != "", do: it["pickup"], else: nil)
        }
      ]
    else
      []
    end
  end

  defp parse(_), do: []

  defp color([r, g, b]) when is_number(r) and is_number(g) and is_number(b), do: [r, g, b]
  defp color(_), do: [0.8, 0.8, 0.8]

  @doc "A spec core's pickup kinds that give its own items: `%{key => item_def_id}`."
  @spec pickup_items(map() | nil) :: %{String.t() => integer()}
  def pickup_items(core), do: for(%{pickup: p} = it <- from_core(core), p != nil, into: %{}, do: {it.key, it.id})

  @doc "An item as an item definition's attributes (what `Server.Seeds` upserts)."
  @spec item_def(map()) :: map()
  def item_def(it) do
    attrs = %{"key" => it.key, "color" => it.color}
    attrs = if it.sell, do: Map.put(attrs, "sell", it.sell), else: attrs
    attrs = if it.pickup, do: Map.put(attrs, "pickup", it.pickup), else: attrs
    attrs = if it.category == "drink", do: Map.put(attrs, "use", "sip"), else: attrs

    %{
      item_def_id: it.id,
      name: it.name,
      category: it.category,
      slot: if(it.category == "drink", do: "hand", else: nil),
      stackable: true,
      base_attributes: attrs
    }
  end

  @doc """
  Every world's items together, from `[{world, core}]`: `{:ok, items}`, or `{:error, message}` naming the first id or
  key that two worlds both claim.
  """
  @spec check_unique([{String.t(), map()}]) :: {:ok, [map()]} | {:error, String.t()}
  def check_unique(worlds) do
    Enum.reduce_while(worlds, {:ok, [], %{}, %{}}, fn {world, core}, {:ok, acc, ids, keys} ->
      Enum.reduce_while(from_core(core), {:ok, acc, ids, keys}, fn it, {:ok, acc, ids, keys} ->
        cond do
          Map.has_key?(ids, it.id) -> {:halt, {:error, "item id #{it.id} is in both #{ids[it.id]} and #{world}"}}
          Map.has_key?(keys, it.key) -> {:halt, {:error, "item key #{it.key} is in both #{keys[it.key]} and #{world}"}}
          true -> {:cont, {:ok, [it | acc], Map.put(ids, it.id, world), Map.put(keys, it.key, world)}}
        end
      end)
      |> case do
        {:ok, _, _, _} = ok -> {:cont, ok}
        err -> {:halt, err}
      end
    end)
    |> case do
      {:ok, items, _, _} -> {:ok, Enum.reverse(items)}
      err -> err
    end
  end

  @doc "Upsert these items' definitions (idempotent)."
  @spec seed([map()]) :: :ok
  def seed(items) do
    for it <- items do
      struct(ItemDefinition)
      |> ItemDefinition.changeset(item_def(it))
      |> Repo.insert!(
        on_conflict: {:replace, [:name, :category, :slot, :stackable, :base_attributes]},
        conflict_target: :item_def_id
      )
    end

    :ok
  end

  @doc "The item definition ids of these keys (any item, built-in or a world's): `%{key => id}`, missing ones left out."
  @spec ids([String.t()]) :: %{String.t() => integer()}
  def ids([]), do: %{}

  def ids(keys) when is_list(keys) do
    import Ecto.Query, only: [from: 2]

    from(d in ItemDefinition,
      where: fragment("?->>'key'", d.base_attributes) in ^keys,
      select: {fragment("?->>'key'", d.base_attributes), d.item_def_id}
    )
    |> Repo.all()
    |> Map.new()
  end
end
