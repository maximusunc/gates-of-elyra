defmodule Server.Repo.Migrations.CreateGardenPlantings do
  @moduledoc """
  Dozewood's NIGHT GARDEN (Server.GardenBed): what is growing in each world's shared bed, so a planting survives a
  server restart. One row per world and spot, replaced when the spot is planted again; rows whose flower has
  wilted away are swept. `planted_at` is unix ms (the clients work out the growth from it).
  """
  use Ecto.Migration

  def change do
    create table(:garden_plantings) do
      add :world_id, :text, null: false
      add :spot, :integer, null: false
      add :user_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all), null: false
      add :name, :text, null: false
      add :kind, :text, null: false
      add :planted_at, :bigint, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:garden_plantings, [:world_id, :spot])
  end
end
