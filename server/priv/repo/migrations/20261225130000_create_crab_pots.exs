defmodule Server.Repo.Migrations.CreateCrabPots do
  @moduledoc """
  THE CRAB POTS in the water (`Server.CrabPot`): one row per player across every world, so a pot floats on for
  everyone after its owner leaves and after a restart. `dropped_at` is unix ms.
  """
  use Ecto.Migration

  def change do
    create table(:crab_pots, primary_key: false) do
      add :user_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all), primary_key: true
      add :world_id, :text, null: false
      add :x, :float, null: false
      add :y, :float, null: false
      add :name, :text, null: false
      add :dropped_at, :bigint, null: false
    end

    create index(:crab_pots, [:world_id])
  end
end
