defmodule Server.DreamPage do
  @moduledoc """
  One pressed flower in a player's DREAM-BOOK (Dozewood, `Server.DreamBook`): keyed by (user_id, page), so each
  flower is pressed once. `page` is "moon:<key>" or "garden:<kind>" (`Server.MoonFlowers.page/2`).
  """
  use Ecto.Schema

  @primary_key false
  schema "dream_book_pages" do
    field :user_id, :binary_id, primary_key: true
    field :page, :string, primary_key: true
    field :inserted_at, :utc_datetime_usec
  end
end
