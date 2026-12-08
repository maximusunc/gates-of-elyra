defmodule Server.Repo.Migrations.RetireWardrobe do
  @moduledoc """
  Retires the paper-doll wardrobe and the Bazaar's colour shop (docs/player-appearance-design.md, "Player
  revamp", step 4): players are drawn from their rig LOOK now (`player_looks`, `Server.Look`), and every colour
  is free. Drops the old opaque `player_appearances` blob, the `wardrobe` of bought colours, and the colours'
  item definitions. The game is not live, so nothing is carried over.
  """
  use Ecto.Migration

  def up do
    drop(table(:wardrobe))
    drop(table(:player_appearances))
    execute("DELETE FROM item_definitions WHERE category = 'color'")
  end

  def down do
    create table(:player_appearances, primary_key: false) do
      add(:user_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all),
        primary_key: true
      )

      add(:data, :map, null: false, default: fragment("'{}'::jsonb"))
      timestamps(type: :utc_datetime_usec)
    end

    create table(:wardrobe, primary_key: false) do
      add(:user_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all),
        primary_key: true
      )

      add(:item_def_id, references(:item_definitions, column: :item_def_id, type: :integer),
        primary_key: true
      )

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end
  end
end
