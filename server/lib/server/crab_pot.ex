defmodule Server.CrabPot do
  @moduledoc """
  A CRAB POT in the water (docs/shops-kit.md): one row per player, across every world, so it floats on for
  everyone after they've gone and after a restart. `dropped_at` is unix ms; it holds something once `ripe_ms/0`
  have passed, and waiting longer is neither better nor worse.
  """
  use Ecto.Schema
  import Ecto.Query
  alias Server.{Catalog, Repo}

  @primary_key {:user_id, :binary_id, autogenerate: false}
  schema "crab_pots" do
    field :world_id, :string
    field :x, :float
    field :y, :float
    field :name, :string
    field :dropped_at, :integer
  end

  @doc "How long a pot takes to hold something (ms): the item's `ripe_s`, or the config's say (tests)."
  def ripe_ms,
    do: Application.get_env(:server, __MODULE__, [])[:ripe_ms] || Catalog.attr("crab_pot", "ripe_s", 600) * 1000

  def get(user_id), do: Repo.get(__MODULE__, user_id)

  @doc "Every pot floating in a world."
  def in_world(world_id), do: Repo.all(from(p in __MODULE__, where: p.world_id == ^world_id))

  @doc "Set a player's pot down (they have none)."
  def insert!(user_id, world_id, [x, y], name, now),
    do: Repo.insert!(%__MODULE__{user_id: user_id, world_id: world_id, x: x / 1, y: y / 1, name: name, dropped_at: now})

  @doc "Take a player's pot out of the water: `:ok`, or `{:error, :gone}` if it wasn't there."
  def lift(user_id) do
    case Repo.delete_all(from(p in __MODULE__, where: p.user_id == ^user_id)) do
      {1, _} -> :ok
      _ -> {:error, :gone}
    end
  end

  @doc "What a pot's owner and everyone else is told about it, at `now` (unix ms)."
  def view(%__MODULE__{} = p, now),
    do: %{by: p.user_id, name: p.name, at: [p.x, p.y], ripe_in_ms: max(0, p.dropped_at + ripe_ms() - now)}
end
