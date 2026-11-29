defmodule Server.Repo.Migrations.CreateNooks do
  @moduledoc """
  Dozewood's NOOKS (Server.NookWood, issue #186): who has made which of a world's small hollows theirs, and how they
  have furnished it (`arrangement`: slot -> one of the spec's authored choices; `shelf`: the find on its shelf, if
  any). One row per world and nook, and at most one per world and player. `visited_at` (unix ms) is the owner's last
  time in the world: a nook unvisited for 30 days is freed (lazily, when the world's nooks are next read).
  """
  use Ecto.Migration

  def change do
    create table(:nooks) do
      add :world_id, :text, null: false
      add :nook, :integer, null: false
      add :user_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all), null: false
      add :name, :text, null: false
      add :arrangement, :map, null: false, default: %{}
      add :shelf, :map
      add :visited_at, :bigint, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:nooks, [:world_id, :nook])
    create unique_index(:nooks, [:world_id, :user_id])
  end
end
