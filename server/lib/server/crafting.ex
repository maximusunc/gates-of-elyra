defmodule Server.Crafting do
  @moduledoc """
  THE LANTERN, the second usable item (docs/usable-items-design.md, U-11 and U-14), and the FIREFLY that goes into it.

  The tinker in the Bazaar makes a lantern (and an axe, `Server.Harvest`) from what you bring: her shop is data
  (`priv/shops/tinker.json`, `Server.Shops`). Sea-glass and driftwood are reeled up while fishing (`Server.Fishing`); a
  firefly comes down into the glass jar on a little table beside the secret at the end of each dark world, Steamhollow and
  Underroot (`at_firefly_jar?/2`). You can carry only ONE firefly at a time (`firefly_room?/1`): once it's gone into a
  lantern, another will come. A lantern goes on your hotbar; carried, it lights the dark worlds (Underroot, Steamhollow's
  fog) and glows softly everywhere else. It's never needed anywhere.
  """

  alias Server.{Economy, ItemDefinition, Repo}

  @lantern_id 4
  @firefly_id 250

  # How near a firefly jar you must stand.
  @reach 90.0

  def lantern_id, do: @lantern_id
  def firefly_id, do: @firefly_id

  @doc "Whether a user has room for a firefly: you carry at most one at a time."
  @spec firefly_room?(Ecto.UUID.t()) :: boolean()
  def firefly_room?(user_id), do: Economy.owned_quantity(user_id, @firefly_id) < 1

  @doc "The lantern and the firefly (driftwood and sea-glass are catches, defined with Server.Fishing)."
  def item_defs do
    [
      %{
        item_def_id: @lantern_id,
        name: "Lantern",
        category: "tool",
        slot: "hand",
        stackable: false,
        base_attributes: %{"key" => "lantern", "use" => "light", "color" => [1.0, 0.8, 0.42]}
      },
      %{
        item_def_id: @firefly_id,
        name: "Firefly",
        category: "material",
        slot: nil,
        stackable: true,
        base_attributes: %{"key" => "firefly", "color" => [1.0, 0.92, 0.5]}
      }
    ]
  end

  @doc "Upsert crafting's item definitions (idempotent)."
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

  @doc """
  Whether `pos` is at one of this world's firefly jars (a prop with `"firefly_jar": true`: the glass jar on a
  little table in a firefly glade, beside the secret in Steamhollow and in Underroot).
  """
  @spec at_firefly_jar?(map() | nil, list() | nil) :: boolean()
  def at_firefly_jar?(core, [x, y]) when is_map(core) and is_number(x) and is_number(y) do
    props = Map.get(core, "props", [])

    is_list(props) and
      Enum.any?(props, fn p ->
        is_map(p) and Map.get(p, "firefly_jar") == true and within?(Map.get(p, "position"), x, y, @reach)
      end)
  end

  def at_firefly_jar?(_core, _pos), do: false

  defp within?([px, py], x, y, r) when is_number(px) and is_number(py),
    do: :math.sqrt((x - px) * (x - px) + (y - py) * (y - py)) <= r

  defp within?(_p, _x, _y, _r), do: false
end
