defmodule Server.Recovery do
  @moduledoc """
  Recovery words (issue 175): how a player with ONE device gets their companion back after its storage is
  wiped, or the device is lost. No email and nothing personal: six plain words, made on a device they're
  signed in on (`make/1`), shown once and written down. Typed on any other device later (`redeem/4`, by way
  of `POST /link/redeem`, the same door as a "Link a device" code) they sign it in at once, with nobody to
  ask: whoever has the words IS the player.

    * The words come from `priv/recovery_words.txt` (about a thousand friendly ones), so a set is one of
      roughly 2^60. No two words there share their first four letters, so those alone say which was meant,
      and a slip further on ("lantren") still works.
    * Only a slow hash is kept (`Server.RecoveryWords`), so nobody can read them back, the server included.
      Making new ones replaces the old. They can be used again and again.
    * Wrong words count against the same limit as wrong codes (Server.LinkThrottle). A word that isn't in
      the list at all is a slip, not a guess: it's named, and doesn't count.
  """
  alias Server.{Device, Devices, LinkThrottle, RecoveryWords, Repo}

  @count 6
  @list_path Path.expand("../../priv/recovery_words.txt", __DIR__)
  @external_resource @list_path
  @words @list_path |> File.read!() |> String.split()
  @by_start Map.new(@words, &{String.slice(&1, 0, 4), &1})
  if map_size(@by_start) != length(@words), do: raise("two recovery words share their first four letters")

  # The same words must always give the same hash (they're how the player is found), so the salt is fixed;
  # the rounds are what make guessing slow for anyone holding a copy of the table.
  @salt "gates-of-elyra/recovery-words/1"
  @rounds 100_000

  @doc "How many words make a set."
  def count, do: @count

  @doc "Every word there is."
  def words, do: @words

  @doc "Make this player a fresh set, replacing any they had. The only time the words themselves are known."
  @spec make(Ecto.UUID.t()) :: %{words: [String.t()], made_at: DateTime.t()}
  def make(user_id) do
    # (seeded from :crypto, not the ordinary generator: these are a key)
    {words, _} =
      Enum.map_reduce(1..@count, :crypto.rand_seed_s(), fn _, rand ->
        {n, rand} = :rand.uniform_s(length(@words), rand)
        {Enum.at(@words, n - 1), rand}
      end)

    now = DateTime.utc_now()

    Repo.insert!(%RecoveryWords{user_id: user_id, words_hash: hash(words), made_at: now},
      on_conflict: {:replace, [:words_hash, :made_at]},
      conflict_target: :user_id
    )

    %{words: words, made_at: now}
  end

  @doc "When this player last made their words, or nil if they never have."
  @spec made_at(Ecto.UUID.t()) :: DateTime.t() | nil
  def made_at(user_id) do
    case Repo.get(RecoveryWords, user_id) do
      nil -> nil
      row -> row.made_at
    end
  end

  @doc "What was typed, as words of the list: any case, any spaces or commas between them."
  @spec parse(String.t()) :: {:ok, [String.t()]} | {:unknown_word, String.t()} | :wrong_words
  def parse(typed) do
    typed = typed |> String.downcase() |> String.split(~r/[^a-z]+/, trim: true)
    known = Enum.map(typed, &Map.get(@by_start, String.slice(&1, 0, 4)))
    stranger = Enum.find_index(known, &is_nil/1)

    cond do
      length(typed) != @count -> :wrong_words
      stranger -> {:unknown_word, typed |> Enum.at(stranger) |> String.slice(0, 16)}
      true -> {:ok, known}
    end
  end

  @doc """
  A device offers the words and a fresh token of its own: `:linked` (it's that player's now), or
  `:wrong_words`, `{:unknown_word, word}` or `:slow_down`. The same device asking again after it was let in
  (its answer got lost) hears `:linked` again.
  """
  @spec redeem(String.t(), term(), term(), term()) :: :linked | :wrong_words | {:unknown_word, String.t()} | :slow_down
  def redeem(typed, token, name, ip) do
    with false <- LinkThrottle.limited?(ip),
         {:ok, words} <- parse(typed),
         true <- is_binary(token) and token != "",
         %RecoveryWords{user_id: user_id} <- Repo.get_by(RecoveryWords, words_hash: hash(words)),
         :ok <- let_in(user_id, token, Devices.clean_name(name) || "New device") do
      :linked
    else
      true -> :slow_down
      {:unknown_word, _} = slip -> slip
      _ -> failed(ip)
    end
  end

  defp let_in(user_id, token, name) do
    case Devices.by_token(token) do
      nil -> with {:ok, _} <- Devices.add_making_room(user_id, Devices.hash_token(token), name), do: :ok
      %Device{user_id: ^user_id, revoked_at: nil} -> :ok
      _ -> :taken
    end
  end

  defp failed(ip) do
    LinkThrottle.fail(ip)
    :wrong_words
  end

  defp hash(words) do
    :crypto.pbkdf2_hmac(:sha256, Enum.join(words, " "), @salt, @rounds, 32) |> Base.encode16(case: :lower)
  end
end
