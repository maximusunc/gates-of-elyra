defmodule Server.Repo.Migrations.DevelopersAndRecoveryWords do
  @moduledoc """
  Two things about WHO a player is:

    * `accounts.developer`: whether this player may use Developer mode (issue 205). Off for everyone, and
      set only from the server's console (`Server.Admin.developer/2`).
    * `recovery_words`: a player's six recovery words (issue 175), as a slow hash, never the words. One set each.
    * `link_codes.rescue`: a code made from the console for a player who has lost every device
      (`Server.Admin.rescue_code/1`): it lets a device in with nobody left to ask.
  """
  use Ecto.Migration

  def change do
    alter table(:accounts) do
      add :developer, :boolean, null: false, default: false
    end

    alter table(:link_codes) do
      add :rescue, :boolean, null: false, default: false
    end

    create table(:recovery_words, primary_key: false) do
      add :user_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all), primary_key: true
      add :words_hash, :text, null: false
      add :made_at, :utc_datetime_usec, null: false
    end

    create unique_index(:recovery_words, [:words_hash])
  end
end
