defmodule Server.Repo.Migrations.CreateDreamBookPages do
  @moduledoc """
  Dozewood's DREAM-BOOK (Server.DreamBook, issue #189): the flowers a player has pressed, one row each. `page` is
  "moon:<key>" (a moon-flower, found at deep night) or "garden:<kind>" (a Night Garden bloom). Pressing the same
  flower again is a no-op (the primary key), so a page is written once and kept for good.
  """
  use Ecto.Migration

  def change do
    create table(:dream_book_pages, primary_key: false) do
      add :user_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all), primary_key: true
      add :page, :text, primary_key: true
      add :inserted_at, :utc_datetime_usec, null: false
    end
  end
end
