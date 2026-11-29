defmodule Server.DreamBook do
  @moduledoc """
  The persistence boundary for a player's DREAM-BOOK (Dozewood's Deep Night, issue #189): the flowers they have
  pressed. Server-canonical: a page is only written by the channel's `press_flower`, after `Server.MoonFlowers` has
  judged the press. The book is shown as a page of the journal (`view/1` rides the `journal` push).

  `lines/1` is the quiet thread of ODD NIGHTS (issue #190): each odd night you were present for is an "odd:<day>" page,
  and the book shows that many of `Server.OddNights.thread/0`'s twelve lines, in order.
  """
  import Ecto.Query
  alias Server.{DreamPage, Repo}

  @doc "Press `page` into `user_id`'s book: `{:ok, :new}` the first time, `{:ok, :already}` after."
  @spec press(Ecto.UUID.t(), String.t()) :: {:ok, :new | :already}
  def press(user_id, page) when is_binary(user_id) and is_binary(page) do
    row = %{user_id: user_id, page: page, inserted_at: DateTime.utc_now()}

    case Repo.insert_all(DreamPage, [row], on_conflict: :nothing, conflict_target: [:user_id, :page]) do
      {1, _} -> {:ok, :new}
      {0, _} -> {:ok, :already}
    end
  end

  @doc "Every page of a player's book, oldest first."
  @spec pages(Ecto.UUID.t()) :: [String.t()]
  def pages(user_id) when is_binary(user_id) do
    Repo.all(
      from(p in DreamPage,
        where: p.user_id == ^user_id,
        order_by: [asc: p.inserted_at, asc: p.page],
        select: p.page
      )
    )
  end

  @doc "The quiet thread's lines (Odd Nights): one of the twelve for each odd night in the book, in order."
  @spec lines(Ecto.UUID.t()) :: [String.t()]
  def lines(user_id) when is_binary(user_id),
    do: user_id |> pages() |> Server.OddNights.count() |> Server.OddNights.lines()

  @doc "The book as the journal shows it: `%{pages: [page], lines: [line]}` (the odd nights' own pages left out)."
  @spec view(Ecto.UUID.t()) :: map()
  def view(user_id) do
    pages = pages(user_id)
    odd = Server.OddNights.count(pages)

    %{
      pages: Enum.reject(pages, &String.starts_with?(&1, "odd:")),
      lines: Server.OddNights.lines(odd)
    }
  end
end
