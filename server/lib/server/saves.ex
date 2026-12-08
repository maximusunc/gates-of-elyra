defmodule Server.Saves do
  @moduledoc """
  The persistence boundary for a player's companion: an opaque blob keyed by the internal `user_id` (the
  token is resolved to a user_id once, at connect; see `Server.Accounts`). Keeps Repo access out of the
  channel. The server is the sole authority — there is no local game save — so `load/1` is what a
  returning player gets and `store/2` is the canonical write.

  The blob stays OPAQUE: the server stores and returns it without interpreting a field. (How the player
  looks is not here: that is `Server.Look`, checked by the rig's rules.)
  """
  alias Server.{Companion, Repo}

  @doc """
  The saved companion for a user: `nil` for a brand-new player who has not saved one yet (the account
  exists, but no companion row does).
  """
  @spec load(Ecto.UUID.t()) :: %{companion: map() | nil}
  def load(user_id) when is_binary(user_id) do
    companion = Repo.get_by(Companion, user_id: user_id)
    %{companion: companion && companion.data}
  end

  @doc """
  Upsert a player's companion blob (last write wins). `nil` is coerced to `%{}` to satisfy the NOT
  NULL jsonb column.
  """
  @spec store(Ecto.UUID.t(), map() | nil) :: {:ok, map()} | {:error, Ecto.Changeset.t()}
  def store(user_id, companion) when is_binary(user_id) do
    case upsert_companion(user_id, companion || %{}) do
      {:ok, c} -> {:ok, %{companion: c}}
      {:error, changeset} -> {:error, changeset}
    end
  end

  defp upsert_companion(user_id, data) do
    %Companion{}
    |> Companion.changeset(%{user_id: user_id, data: data})
    |> Repo.insert(
      on_conflict: {:replace, [:data, :updated_at]},
      conflict_target: :user_id
    )
  end
end
