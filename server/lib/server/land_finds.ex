defmodule Server.LandFinds do
  @moduledoc """
  What the net, the hammer and the spade share on the server: what they hand over, the little extra a "strong" meal gives,
  and a cap per UTC day that a normal player never meets (counted from the ledger, so it holds across restarts).
  """
  import Ecto.Query, only: [from: 2]
  alias Server.{Catalog, Effects, ItemHook, LandSpots, LedgerEntry, Repo}

  @names %{"stone" => "River Stone", "spark" => "Spark"}

  @doc "Whether a player has had all `tool` gives today."
  def capped?(user_id, tool) do
    midnight = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000])

    n =
      from(l in LedgerEntry,
        where: l.to_user == ^user_id and l.inserted_at >= ^midnight and fragment("?->>'source'", l.context) == ^tool,
        select: count()
      )
      |> Repo.one()

    n >= LandSpots.cfg()["daily_cap"]
  end

  @doc "One more of whatever they tap, dig or catch, for someone who ate something strengthening."
  def extra(user_id), do: if(Effects.active?(user_id, "strong"), do: 1, else: 0)

  @doc """
  Give `n` of `key` from `tool`, ledgered: `%{key, name, n, count}`. The first thing of a find counts toward the day's cap
  (source = the tool); anything else that came with it doesn't (`extra?`).
  """
  def give(user_id, tool, key, n, extra? \\ false) do
    {:ok, count} = ItemHook.give(user_id, key, n, if(extra?, do: tool <> "+", else: tool))
    %{key: key, name: (Catalog.get(key) || %{})["name"] || @names[key] || key, n: n, count: count}
  end
end
