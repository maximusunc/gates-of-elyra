defmodule Server.Catalog do
  @moduledoc """
  THE SHOPS' ITEMS (docs/shops-kit.md): everything the new Bazaar sells, and everything its tools find, as data in
  `priv/items/*.json`. Read when the server is compiled; seeded as item definitions with the rest (`Server.Seeds`).

  An item: `id` (2000..3999), `key` (lower_snake_case), `name`, `category`, `color` ([r, g, b] 0..1), `desc` (one line),
  and maybe `use` (what Use does with it: the name of a `Server.ItemHook` / an `ItemDirector`), `sell` (what the
  fishmonger pays, if it's a fish or a material), `stackable`, `source` (where it's found, for the tests), and `attrs`
  (whatever its own code needs: a rod's ring, a brew's effect).

  Every key in `attrs`, with `use` and `desc`, is in the bag the client is sent, so the client keeps no copy of any of this.
  """
  alias Server.{ItemDefinition, Repo}

  @files Path.wildcard(Path.join(__DIR__, "../../priv/items/*.json"))
  for f <- @files, do: @external_resource(f)
  @items @files |> Enum.sort() |> Enum.flat_map(&(&1 |> File.read!() |> Jason.decode!() |> Map.fetch!("items")))
  @by_key Map.new(@items, &{&1["key"], &1})
  @by_id Map.new(@items, &{&1["id"], &1})

  @doc "Every item, as written in the files."
  def items, do: @items

  @doc "One item by its key, or nil."
  def get(key), do: Map.get(@by_key, key)

  @doc "One item by its definition id, or nil."
  def by_id(id), do: Map.get(@by_id, id)

  @doc "An item's definition id by its key, or nil."
  def id(key), do: @by_key[key]["id"]

  @doc "One of an item's own attributes (`attrs`), or `default`."
  def attr(key, name, default \\ nil), do: get_in(@by_key, [key, "attrs", name]) || default

  @doc "The keys of the items whose `use` is `use`."
  def keys_for(use), do: for(i <- @items, i["use"] == use, do: i["key"])

  @doc "The item definitions these become."
  def item_defs do
    for i <- @items do
      attrs =
        Map.merge(i["attrs"] || %{}, %{"key" => i["key"], "color" => i["color"], "desc" => i["desc"]})
        |> put_some("use", i["use"])
        |> put_some("sell", i["sell"])

      %{
        item_def_id: i["id"],
        name: i["name"],
        category: i["category"],
        slot: if(i["use"], do: "hand"),
        stackable: i["stackable"] != false,
        base_attributes: attrs
      }
    end
  end

  defp put_some(m, _k, nil), do: m
  defp put_some(m, k, v), do: Map.put(m, k, v)

  @doc "Upsert them (idempotent)."
  def seed_definitions do
    for attrs <- item_defs() do
      %ItemDefinition{}
      |> ItemDefinition.changeset(attrs)
      |> Repo.insert!(
        on_conflict: {:replace, [:name, :category, :slot, :stackable, :base_attributes]},
        conflict_target: :item_def_id
      )
    end

    :ok
  end

  @doc "Definitions by key, of any item in the game (these, a world's own, the older ones): `%{key => definition}`."
  @spec definitions([String.t()]) :: %{String.t() => ItemDefinition.t()}
  def definitions([]), do: %{}

  def definitions(keys) do
    import Ecto.Query, only: [from: 2]

    from(d in ItemDefinition, where: fragment("?->>'key'", d.base_attributes) in ^keys)
    |> Repo.all()
    |> Map.new(&{&1.base_attributes["key"], &1})
  end
end
