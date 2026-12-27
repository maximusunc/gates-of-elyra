defmodule Server.RecoveryWords do
  @moduledoc "One player's six recovery words (Server.Recovery), as a slow hash. The words themselves are never stored."
  use Ecto.Schema

  @type t :: %__MODULE__{}

  @primary_key {:user_id, :binary_id, autogenerate: false}
  schema "recovery_words" do
    field :words_hash, :string
    field :made_at, :utc_datetime_usec
  end
end
