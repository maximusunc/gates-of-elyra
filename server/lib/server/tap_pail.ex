defmodule Server.TapPail do
  @moduledoc "One pail hanging on one big tree (Server.Items.TapPail)."
  use Ecto.Schema

  schema "tap_pails" do
    field :world_id, :string
    field :node, :string
    field :owner_id, :binary_id
    field :owner_name, :string
    field :gives, :string
    field :hung_at, :integer
    timestamps(type: :utc_datetime_usec)
  end
end
