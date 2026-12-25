defmodule Server.Furnish do
  @moduledoc """
  FURNISHING YOUR HOUSE (docs/shops-kit.md): the house has a set of SPOTS (the home template's `house.spots`, from
  tools/gen_home_house.py), and each takes one piece of furniture whose `attrs.fits` matches it, or nothing. What
  stands where is kept on the house record (`homes.house["placed"]`, spot id -> item definition id).

  A piece is in exactly one place: putting it in a spot takes it from the bag and taking it out puts it back, in one
  transaction through `Server.Economy`, as the fish tank does (`Server.Tank`). Every change first locks the home's
  row, so two asks at once can't use one piece twice.

  A house started BEFORE furnishing has no `"placed"` on its record: it keeps today's furniture, the carpenter's
  plain set (each spot's `legacy`), as pieces of its owner's. A house commissioned since starts with `"placed" => %{}`,
  so the marker tells them apart for good (`ensure/1` writes it down the first time the home is seen).

  Two spots have something of their own inside: the tank's (a great tank holds six fish: `Server.Tank`) and the glass
  garden's, which holds up to `attrs.capacity` rare winged things, put in and taken out like fish.
  """
  import Ecto.Query, only: [from: 2]
  alias Server.{Catalog, Economy, Home, Homes, HomeWorld, House, Repo, Tank}

  @wings_category "rare_wing"

  @doc "The house's spots, as the template names them."
  def spots(template \\ HomeWorld.template()), do: get_in(template, ["house", "spots"]) || []

  @doc "What stands where on a house record: `%{spot_id => item_def_id}`. An older house's is the plain set. Pure."
  @spec placed(map() | nil, map()) :: %{String.t() => integer()}
  def placed(%{"placed" => placed}, _template) when is_map(placed), do: placed
  def placed(house, template) when is_map(house), do: legacy(template)
  def placed(_none, _template), do: %{}

  defp legacy(template) do
    for %{"id" => spot, "legacy" => key} <- spots(template), into: %{}, do: {spot, Catalog.id(key)}
  end

  @doc "The rare wings in the glass garden: definition ids, in the order they went in."
  def wings(%{"wings" => w}) when is_list(w), do: w
  def wings(_), do: []

  @doc "What stands where, as the client is told it: `%{spot => %{key, name, item_def_id}}`. Pure."
  def placed_view(placed) do
    for {spot, id} <- placed, item = Catalog.by_id(id), item != nil, into: %{} do
      {spot, %{"key" => item["key"], "name" => item["name"], "item_def_id" => id}}
    end
  end

  @doc "The wings as the client draws them. Pure."
  def wings_view(ids) do
    for id <- ids, item = Catalog.by_id(id), item != nil do
      %{"item_def_id" => id, "key" => item["key"], "name" => item["name"], "color" => item["color"]}
    end
  end

  @doc "How many wings the glass garden in `placed` holds (0 with none out)."
  def wing_capacity(placed) do
    Enum.find_value(placed, 0, fn {_spot, id} ->
      case Catalog.by_id(id) do
        %{"key" => "glass_garden", "attrs" => %{"capacity" => n}} -> n
        _ -> nil
      end
    end)
  end

  @doc "Write the plain set down for a house from before furnishing. Safe to call any number of times."
  @spec ensure(Ecto.UUID.t()) :: :ok
  def ensure(owner_id) do
    case Homes.get(owner_id).house do
      %{"placed" => _} -> :ok
      nil -> :ok
      _ -> transaction(owner_id, fn _house, _template -> :ok end) && :ok
    end
  end

  @doc """
  Stand piece `item_def_id` (nil: nothing) in `spot_id`. `{:ok, house}`, or `{:error, reason}` with nothing moved:
  `:no_house`, `:building`, `:no_spot`, `:doesnt_fit`, `:not_enough` (they don't have one), `:too_many_fish` (the tank
  can't be made smaller than what's in it), `:not_empty` (something still lives in the glass garden).
  """
  @spec place(Ecto.UUID.t(), String.t(), integer() | nil) :: {:ok, map()} | {:error, atom()}
  def place(owner_id, spot_id, item_def_id) do
    transaction(owner_id, fn house, template ->
      spot = Enum.find(spots(template), &(&1["id"] == spot_id)) || Repo.rollback(:no_spot)

      if item_def_id != nil do
        item = Catalog.by_id(item_def_id)
        if item == nil or item["attrs"]["fits"] != spot["fits"], do: Repo.rollback(:doesnt_fit)
      end

      current = house["placed"][spot_id]

      if current == item_def_id do
        house
      else
        next = if item_def_id, do: Map.put(house["placed"], spot_id, item_def_id), else: Map.delete(house["placed"], spot_id)
        if spot["fits"] == "tank" and length(Tank.contents(owner_id)) > Tank.capacity_with(next), do: Repo.rollback(:too_many_fish)
        if spot["fits"] == "glass_garden" and wings(house) != [], do: Repo.rollback(:not_empty)
        if item_def_id, do: take_from_bag(owner_id, item_def_id, "furnish_place")
        if current, do: give_to_bag(owner_id, current, "furnish_away")
        save(owner_id, Map.put(house, "placed", next))
      end
    end)
  end

  @doc "Let one of the owner's rare wings into the glass garden. `{:error, :no_garden | :not_wing | :full | :not_enough}`."
  def put_wing(owner_id, item_def_id) do
    transaction(owner_id, fn house, _template ->
      room = wing_capacity(house["placed"])
      if room == 0, do: Repo.rollback(:no_garden)
      if (Catalog.by_id(item_def_id) || %{})["category"] != @wings_category, do: Repo.rollback(:not_wing)
      current = wings(house)
      if length(current) >= room, do: Repo.rollback(:full)
      take_from_bag(owner_id, item_def_id, "garden_in")
      save(owner_id, Map.put(house, "wings", current ++ [item_def_id]))
    end)
  end

  @doc "Take the winged thing at `index` back out into the bag. `{:error, :no_wing}`."
  def take_wing(owner_id, index) do
    transaction(owner_id, fn house, _template ->
      current = wings(house)
      if not is_integer(index) or index < 0 or index >= length(current), do: Repo.rollback(:no_wing)
      give_to_bag(owner_id, Enum.at(current, index), "garden_out")
      save(owner_id, Map.put(house, "wings", List.delete_at(current, index)))
    end)
  end

  @doc """
  Lock the home's row until the transaction ends, and read it afresh. Whoever changes what a home holds takes this
  first (Server.Tank too).
  """
  def lock(owner_id), do: Repo.one(from(h in Home, where: h.owner_id == ^owner_id, lock: "FOR UPDATE"))

  # A change to a built house: the row locked, an older house's plain set written down first.
  defp transaction(owner_id, change) do
    Repo.transaction(fn ->
      template = HomeWorld.template()
      home = lock(owner_id)
      house = home && home.house

      case House.state(house, House.now()) do
        "built" -> :ok
        "building" -> Repo.rollback(:building)
        _ -> Repo.rollback(:no_house)
      end

      house =
        if is_map(house["placed"]), do: house, else: save(owner_id, Map.put(house, "placed", legacy(template)))

      change.(house, template)
    end)
  end

  defp save(owner_id, house) do
    Homes.set_house(owner_id, house)
    house
  end

  defp take_from_bag(owner_id, id, type) do
    case Economy.consume(owner_id, id, 1, txn_type: type, context: %{"item_def_id" => id}) do
      {:ok, _} -> :ok
      {:error, reason} -> Repo.rollback(reason)
    end
  end

  defp give_to_bag(owner_id, id, type) do
    case Economy.grant_stack(owner_id, id, 1, txn_type: type, context: %{"item_def_id" => id}) do
      {:ok, _} -> :ok
      {:error, reason} -> Repo.rollback(reason)
    end
  end
end
