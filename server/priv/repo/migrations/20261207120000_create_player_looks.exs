defmodule Server.Repo.Migrations.CreatePlayerLooks do
  @moduledoc """
  The player's LOOK for the new rig (docs/player-appearance-design.md, "Player revamp", step 3), and the kinds and
  styles they own. Unlike the old `player_appearances` blob (client-owned, never read), a look is checked by the
  server (`Server.Look`) before it is stored: what's in `data` is always a clean look.

  `look_unlocks` holds what a player owns, one row each ("kind:dino", "style:inked"). Nothing is locked yet, so it
  stays empty until unlocking and buying (step 6). `player_appearances` was dropped when drawing switched over (step 4, RetireWardrobe).
  """
  use Ecto.Migration

  def change do
    create table(:player_looks, primary_key: false) do
      add(:user_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all),
        primary_key: true
      )

      add(:data, :map, null: false, default: fragment("'{}'::jsonb"))
      timestamps(type: :utc_datetime_usec)
    end

    create table(:look_unlocks, primary_key: false) do
      add(:user_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all),
        primary_key: true
      )

      add(:unlock, :text, primary_key: true)
      timestamps(type: :utc_datetime_usec, updated_at: false)
    end
  end
end
