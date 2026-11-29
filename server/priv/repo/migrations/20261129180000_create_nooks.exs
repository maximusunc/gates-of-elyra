defmodule Server.Repo.Migrations.CreateNooks do
  @moduledoc """
  Dozewood's NOOKS (Server.NookWood, issue #186): one row per world and PLAYER. `nook` is the small hollow they hold
  right now (nil while they hold none: a claim lasts while they're in the world, plus 3 minutes after they leave, or
  until they let it go), and `arrangement` / `shelf` are how they last furnished one there (slot -> one of the spec's
  authored choices; the find on its shelf), so claiming any nook again lays it out the same way. At most one player
  per nook.
  """
  use Ecto.Migration

  def change do
    create table(:nooks) do
      add :world_id, :text, null: false
      add :nook, :integer
      add :user_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all), null: false
      add :name, :text, null: false
      add :arrangement, :map, null: false, default: %{}
      add :shelf, :map
      timestamps(type: :utc_datetime_usec)
    end

    # (several players may hold none: Postgres lets NULLs repeat in a unique index)
    create unique_index(:nooks, [:world_id, :nook])
    create unique_index(:nooks, [:world_id, :user_id])
  end
end
