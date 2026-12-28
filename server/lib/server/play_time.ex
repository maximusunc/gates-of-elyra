defmodule Server.PlayTime do
  @moduledoc """
  Keeps track of when people play: one `play_visits` row per stay in a world. The world channel says when
  somebody arrives (`arrive/2`), that they're still there (`still_here/1`, once a minute) and that they've left
  (`leave/1`). A server that goes down mid-visit loses at most that last minute.

  Only ever written here, and read by the private dashboard (`Server.Dashboard.Stats`), which joins visits up
  into sittings. It counts being connected, so a game left open counts too.

  Nothing about play depends on it, so a write that fails is logged and let go, never raised: a visit that
  couldn't be opened is `nil`, and the other two do nothing with that.
  """
  import Ecto.Query
  require Logger
  alias Server.{PlayVisit, Repo}

  @every_ms 60_000

  @doc "How often a channel should say `still_here/1`, in ms."
  @spec every_ms() :: pos_integer()
  def every_ms, do: @every_ms

  @doc "`user_id` has come into `world_id`. Returns the visit to hand to the other two, or nil."
  @spec arrive(Ecto.UUID.t(), String.t()) :: integer() | nil
  def arrive(user_id, world_id) do
    now = DateTime.utc_now()

    quietly(fn ->
      Repo.insert!(%PlayVisit{user_id: user_id, world_id: world_id, started_at: now, last_at: now}).id
    end)
  end

  @doc "They're still there."
  @spec still_here(integer() | nil) :: :ok
  def still_here(visit), do: touch(visit, last_at: DateTime.utc_now())

  @doc "They've left."
  @spec leave(integer() | nil) :: :ok
  def leave(visit) do
    now = DateTime.utc_now()
    touch(visit, last_at: now, ended_at: now)
  end

  defp touch(nil, _set), do: :ok

  defp touch(visit, set) do
    quietly(fn -> Repo.update_all(from(v in PlayVisit, where: v.id == ^visit), set: set) end)
    :ok
  end

  defp quietly(write) do
    write.()
  rescue
    e ->
      Logger.warning("play time not written: #{Exception.message(e)}")
      nil
  end
end
