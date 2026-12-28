defmodule Server.PlayVisit do
  @moduledoc "One player's stay in one world, from joining its channel to leaving it (`Server.PlayTime`)."
  use Ecto.Schema

  @type t :: %__MODULE__{}

  schema "play_visits" do
    field :user_id, :binary_id
    # A catalog world's id, or somebody's home ("home:<owner id>").
    field :world_id, :string
    field :started_at, :utc_datetime_usec
    field :last_at, :utc_datetime_usec
    field :ended_at, :utc_datetime_usec
  end
end
