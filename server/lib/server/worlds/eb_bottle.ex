defmodule Server.Worlds.EbBottle do
  @moduledoc """
  One MESSAGE BOTTLE sent out on Ebbmere's ebb (docs/worlds/ebbmere.md, `Server.Worlds.EbBottles`): who sent it (their
  id and their generated name as it was then), what it says (`parts`, indices into the spec's authored phrase lists, and
  `doodle`, one of its drawings: never typed words), when and on which tide it went out, and who found it.
  """
  use Ecto.Schema

  schema "eb_bottles" do
    field :world_id, :string
    field :sender_id, :binary_id
    field :sender_name, :string
    field :parts, {:array, :integer}
    field :doodle, :integer, default: 0
    field :sent_at, :integer
    field :sent_cycle, :integer
    field :sent_day, :integer
    field :found_by, :binary_id
    field :found_name, :string
    field :found_at, :integer
    field :told, :boolean, default: false
    timestamps(type: :utc_datetime_usec)
  end
end
