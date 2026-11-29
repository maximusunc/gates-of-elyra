defmodule Server.NookActivities do
  @moduledoc """
  YOUR NOOK's ACTIVITIES (Dozewood, docs/dozewood-replay-design.md, "Nook activities, as built"): sitting in your own
  nook you can settle in and read one of the wood's storybooks, and more. What you are doing is relayed to everyone in
  the world in your identity (`activity`), so their screen draws it: one short string, the kind and up to two details,
  ":"-separated ("read:lamp_round").

  This module is the RULES, pure (no Ecto, no Phoenix), tested on its own (test/nook_activities_test.exs).
  """

  @kinds ["read", "knit", "whittle", "watch"]
  @max_len 40
  @max_part 16

  @doc "The kinds of activity."
  def kinds, do: @kinds

  @doc """
  A relayed activity, checked (it comes from the client, so it's untrusted): the string if it is a known kind followed
  by at most two parts of `[a-z0-9_]` (1..16 each), 40 bytes at most; else nil. The client's `NookActivities.valid`
  is the same rule.
  """
  @spec activity(term()) :: String.t() | nil
  def activity(s) when is_binary(s) and byte_size(s) in 1..@max_len do
    case String.split(s, ":") do
      [kind | parts] when kind in @kinds and length(parts) <= 2 ->
        if Enum.all?(parts, &part?/1), do: s, else: nil

      _ ->
        nil
    end
  end

  def activity(_), do: nil

  defp part?(p), do: byte_size(p) in 1..@max_part and Regex.match?(~r/\A[a-z0-9_]+\z/, p)

  # ── making things (knitting, whittling) ──
  # A piece takes `seconds` of sitting at it. What's half-made is kept per piece (`wip`: key -> ms done), so you can stop
  # (stand up, Stop, leave) and carry on later, any piece in any order. While you work, `running` is %{key, since}; the
  # time is added in when you stop. When enough time has gone in, the piece is yours (`made`: key -> how many), and
  # can be put on show in your nook (`show`, at most `spots` keys). A key is "knit:<piece>:<colour>" or
  # "whittle:<subject>", each from the spec's authored lists.

  @slack_ms 3_000
  @max_wip 12
  @max_show 4
  @craft_kinds ["knit", "whittle"]

  @doc "How much earlier than its due time a finish is honoured (the client counts the time too; latency)."
  def slack_ms, do: @slack_ms

  @doc """
  What can be made in a world, from its spec core's `hangout.nooks.activities`: `%{kinds: %{kind => %{need_ms, keys}},
  spots}` (`keys` every piece that kind can make), or nil for a world that can't make anything.
  """
  @spec crafts(map() | nil) :: map() | nil
  def crafts(core) when is_map(core) do
    case get_in(core, ["hangout", "nooks", "activities"]) do
      %{} = a ->
        kinds =
          for kind <- @craft_kinds, c = Map.get(a, kind), is_map(c), keys = craft_keys(kind, c), keys != [], into: %{} do
            secs = Map.get(c, "seconds", 180)
            {kind, %{need_ms: round(if(is_number(secs) and secs > 0, do: secs, else: 180) * 1000), keys: keys}}
          end

        spots =
          case get_in(a, ["show", "spots"]) do
            n when is_integer(n) and n > 0 -> min(n, @max_show)
            _ -> 0
          end

        if kinds == %{}, do: nil, else: %{kinds: kinds, spots: spots}

      _ ->
        nil
    end
  end

  def crafts(_), do: nil

  defp craft_keys("knit", c) do
    for p <- keys_of(Map.get(c, "pieces")), col <- keys_of(Map.get(c, "colors")), do: "knit:#{p}:#{col}"
  end

  defp craft_keys("whittle", c), do: for(s <- keys_of(Map.get(c, "subjects")), do: "whittle:#{s}")

  defp keys_of(list) when is_list(list) do
    list
    |> Enum.flat_map(fn
      %{"key" => k} when is_binary(k) -> [k]
      _ -> []
    end)
    |> Enum.filter(&part?/1)
    |> Enum.uniq()
  end

  defp keys_of(_), do: []

  @doc "The kind a piece's key belongs to, if it's one this world can make: `{:ok, kind}` or `:error`."
  @spec craft_kind(map() | nil, term()) :: {:ok, String.t()} | :error
  def craft_kind(%{kinds: kinds}, key) when is_binary(key) do
    Enum.find_value(kinds, :error, fn {kind, %{keys: keys}} -> if key in keys, do: {:ok, kind} end)
  end

  def craft_kind(_, _), do: :error

  @doc "How long piece `key` takes (ms), or nil."
  def need_ms(crafts, key) do
    case craft_kind(crafts, key) do
      {:ok, kind} -> crafts.kinds[kind].need_ms
      :error -> nil
    end
  end

  @doc """
  Start (or carry on with) piece `key` at `now`: `{:ok, wip, running}`, or `{:error, :bad}` for a piece this world can't
  make. Anything already running is stopped first (its time kept). Starting a piece adds it to `wip` (at 0); there are
  at most #{@max_wip} pieces on the go, the one touched longest ago is let go to make room.
  """
  @spec start(map() | nil, map(), map() | nil, term(), integer()) :: {:ok, map(), map()} | {:error, :bad}
  def start(crafts, wip, running, key, now) do
    case craft_kind(crafts, key) do
      {:ok, _} ->
        wip = stop(crafts, wip, running, now)
        wip = if Map.has_key?(wip, key), do: wip, else: Map.put(trim(wip), key, 0)
        {:ok, wip, %{key: key, since: now}}

      :error ->
        {:error, :bad}
    end
  end

  defp trim(wip) when map_size(wip) < @max_wip, do: wip
  defp trim(wip), do: wip |> Enum.sort_by(fn {_k, ms} -> ms end) |> Enum.drop(1) |> Map.new()

  @doc "Stop working at `now`: `wip` with the time since `running` started added in (never past the piece's time)."
  @spec stop(map() | nil, map(), map() | nil, integer()) :: map()
  def stop(crafts, wip, %{key: key, since: since}, now) do
    case need_ms(crafts, key) do
      nil -> wip
      need -> Map.put(wip, key, min(need, Map.get(wip, key, 0) + max(0, now - since)))
    end
  end

  def stop(_crafts, wip, _running, _now), do: wip

  @doc "How much of piece `key` is done at `now` (ms), counting the running stretch if it's the one running."
  def done_ms(crafts, wip, running, key, now) do
    case running do
      %{key: ^key} -> Map.get(stop(crafts, wip, running, now), key, 0)
      _ -> Map.get(wip, key, 0)
    end
  end

  @doc """
  Finish piece `key` at `now` (it must be the one running, with its time in, give or take `slack_ms`): `{:ok, wip,
  made}` (it's off the needles, onto `made`), or `{:error, :not_working}` / `{:error, :not_yet, left_ms}`.
  """
  @spec finish(map() | nil, map(), map() | nil, map(), term(), integer()) ::
          {:ok, map(), map()} | {:error, :not_working} | {:error, :not_yet, integer()}
  def finish(crafts, wip, running, made, key, now) do
    case {running, need_ms(crafts, key)} do
      {%{key: ^key}, need} when is_integer(need) ->
        done = done_ms(crafts, wip, running, key, now)

        if done + @slack_ms >= need,
          do: {:ok, Map.delete(wip, key), Map.update(made, key, 1, &(&1 + 1))},
          else: {:error, :not_yet, need - done}

      _ ->
        {:error, :not_working}
    end
  end

  @doc """
  What to put on show in the nook (`keys`), checked: things you have made (`made`), each once, at most `spots`:
  `{:ok, keys}` or `{:error, :bad}`.
  """
  @spec show(map(), term(), non_neg_integer()) :: {:ok, [String.t()]} | {:error, :bad}
  def show(made, keys, spots) when is_list(keys) do
    if length(keys) <= spots and keys == Enum.uniq(keys) and
         Enum.all?(keys, &(is_binary(&1) and Map.get(made, &1, 0) > 0)),
       do: {:ok, keys},
       else: {:error, :bad}
  end

  def show(_made, _keys, _spots), do: {:error, :bad}

  @doc "A stored show list, kept only to what's still made and the spots there are (a restart, a spec change)."
  def keep_show(made, keys, spots) when is_list(keys),
    do: keys |> Enum.filter(&(Map.get(made || %{}, &1, 0) > 0)) |> Enum.uniq() |> Enum.take(spots)

  def keep_show(_made, _keys, _spots), do: []
end
