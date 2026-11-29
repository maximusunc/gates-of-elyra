defmodule Server.Gestures do
  @moduledoc """
  The relay half of sitting together (Dozewood's Hollow Fire, docs/dozewood-replay-design.md, "Third pass", A).
  While you sit you can WAVE, YAWN or HUM, and everyone else in the world sees it over your avatar. Proximity
  chat is a separate, later effort; these are how you say hello for now.

  Nothing is kept: the client sends `gesture` with a kind, and the server relays `gestured` with who made it.
  Minimal and server-stamped, like every other relayed action:

    * the sender is the server's own id for the socket, so nobody can gesture as someone else;
    * only kinds the world's spec offers (`hangout.gestures`) are relayed (`offered?/2`), so a client cannot
      spray arbitrary events at the room;
    * a player may gesture at most once per `min_gap_ms` (`allow?/2`).

  The CHIMES beside Dozewood's fire ride the same kind of relay: `chime` with a tube number -> `chimed` with who
  rang it, only for a tube the world hangs (`chime?/2`), at most one per `chime_allow?/2`.

  Pure functions; the channel holds the socket state.
  """

  @min_gap_ms 900
  @max_kinds 8

  @doc "The gestures this world offers (its spec's `hangout.gestures`), or [] for none."
  @spec kinds(map()) :: [String.t()]
  def kinds(definition) do
    case get_in(definition.spec, ["core", "hangout", "gestures"]) do
      list when is_list(list) ->
        list |> Enum.filter(&(is_binary(&1) and byte_size(&1) in 1..16)) |> Enum.take(@max_kinds)

      _ ->
        []
    end
  end

  @doc "Whether this world offers the gesture `kind`."
  @spec offered?(map(), term()) :: boolean()
  def offered?(definition, kind) when is_binary(kind), do: kind in kinds(definition)
  def offered?(_definition, _kind), do: false

  @doc "Whether a gesture at `now_ms` is allowed, given the time of this player's last one (or nil)."
  @spec allow?(integer() | nil, integer()) :: boolean()
  def allow?(nil, _now_ms), do: true
  def allow?(last_ms, now_ms), do: now_ms - last_ms >= @min_gap_ms

  @chime_gap_ms 100

  @doc "How many chimes this world hangs (its spec's `hangout.chimes.count`, Dozewood's), or 0."
  @spec chimes(map()) :: non_neg_integer()
  def chimes(definition) do
    case get_in(definition.spec, ["core", "hangout", "chimes", "count"]) do
      n when is_integer(n) and n > 0 -> min(n, 16)
      _ -> 0
    end
  end

  @doc "Whether chime `i` hangs in this world."
  @spec chime?(map(), term()) :: boolean()
  def chime?(definition, i) when is_integer(i), do: i >= 0 and i < chimes(definition)
  def chime?(_definition, _i), do: false

  @doc "Whether a chime at `now_ms` is allowed, given this player's last (or nil): a quick run of notes, not a flood."
  @spec chime_allow?(integer() | nil, integer()) :: boolean()
  def chime_allow?(nil, _now_ms), do: true
  def chime_allow?(last_ms, now_ms), do: now_ms - last_ms >= @chime_gap_ms

  @doc "The relayed payload: who gestured and which gesture."
  @spec payload(String.t(), String.t()) :: map()
  def payload(by, kind), do: %{by: by, kind: kind}
end
