defmodule Server.Nook do
  @moduledoc """
  One player's NOOK in a world (Dozewood, `Server.Nooks` / `Server.NookWood`): which hollow they hold now (`nook`, or
  nil while they hold none), their generated name (kept fresh on each visit), and how they last furnished one there
  (`arrangement`, slot -> choice; `shelf`, the find on its shelf), so claiming any nook again lays it out the same way.
  A claim lasts while they're in the world, plus 3 minutes after they leave (`Server.NookWood`).
  """
  use Ecto.Schema

  schema "nooks" do
    field :world_id, :string
    field :nook, :integer
    field :user_id, :binary_id
    field :name, :string
    field :arrangement, :map, default: %{}
    field :shelf, :map
    # what they've made here (knitting, whittling: piece key -> how many), what's half-made (key -> ms done) and what's
    # on show in their nook (Server.NookActivities)
    field :made, :map, default: %{}
    field :wip, :map, default: %{}
    field :show, {:array, :string}, default: []
    timestamps(type: :utc_datetime_usec)
  end
end
