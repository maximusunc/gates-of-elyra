defmodule Server.Nook do
  @moduledoc """
  One claimed NOOK in a world (Dozewood, `Server.Nooks` / `Server.NookWood`): which hollow, whose it is (their id
  and their generated name, kept fresh on each visit), how it is furnished (`arrangement`, slot -> choice; `shelf`,
  the find on its shelf) and when its owner was last in the world (`visited_at`, unix ms).
  """
  use Ecto.Schema

  schema "nooks" do
    field :world_id, :string
    field :nook, :integer
    field :user_id, :binary_id
    field :name, :string
    field :arrangement, :map, default: %{}
    field :shelf, :map
    field :visited_at, :integer
    timestamps(type: :utc_datetime_usec)
  end
end
