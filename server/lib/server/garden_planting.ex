defmodule Server.GardenPlanting do
  @moduledoc """
  One planting in a world's NIGHT GARDEN (Dozewood, `Server.Garden` / `Server.GardenBed`): which spot, what it
  will be, who planted it (their id and the generated name on its tag, as it was then) and when (`planted_at`,
  unix ms: the client works out how far it has grown from that). One row per spot; a spot's next planting
  replaces the row of the last.
  """
  use Ecto.Schema

  schema "garden_plantings" do
    field :world_id, :string
    field :spot, :integer
    field :user_id, :binary_id
    field :name, :string
    field :kind, :string
    field :planted_at, :integer
    timestamps(type: :utc_datetime_usec)
  end
end
