defmodule Server.Nooks do
  @moduledoc """
  YOUR NOOK (Dozewood, docs/dozewood-replay-design.md, "Third pass", F; issue #186): a corner of the wood that is
  yours. A world's spec lists a handful of small hollows on the edge of the wood (`hangout.nooks`). Standing in a
  free one, a player can make it theirs (one per player per world: claiming another lets the old one go), and then
  furnish it from a short, authored, FREE list: each of a few fixed slots (a cushion, a lamp, a hammock or a bench,
  a shelf, a pot) offers three or four choices. Nothing is free-form and nothing is bought: a place to make yours,
  not a shop. Everyone sees every claimed nook, furnished, with a little tag naming its owner.

  A shared space, held lightly (the owner's decision, 2026-11-29): a claim lasts while its owner is in the world, plus
  `grace_ms` (3 minutes) after they leave, so a quick trip somewhere and back keeps it; after that it is free for
  anyone. Its owner can also let it go themselves (`release/2`). How they last had a nook here is remembered, so
  claiming one again (any one) lays it out the same way.

  This module is the RULES, pure (no Ecto, no Phoenix), tested on its own (test/nooks_test.exs). The shared,
  persisted state lives in `Server.NookWood`.

  A world opts in with its spec's `hangout.nooks` block: `nooks` ([%{"at" => [x, y]}, ...]) and `slots`
  ([%{"key", "choices" => [%{"key"}...], "default"}...]).

  Tunables (`config :server, Server.Nooks`; NOOK_GRACE_SECONDS in runtime.exs): `grace_ms`.
  """

  @defaults [grace_ms: 180_000]

  # How near a nook's middle you must stand to claim it (positions arrive at ~20 Hz; the client offers it nearer).
  @reach 64.0
  # ...and to arrange your own (you are somewhere in it, maybe sitting at its edge).
  @arrange_reach 120.0
  # Between one player's claims: calm, not a flood. Arranging is a sheet of quick taps, so its gap is short.
  @claim_gap_ms 1_000
  @arrange_gap_ms 250
  @max_nooks 24
  @max_slots 8
  @max_choices 8

  # ── config ──

  defp cfg(key),
    do: Keyword.get(Application.get_env(:server, __MODULE__, []), key, @defaults[key])

  @doc "How long (ms) a nook stays its owner's after they leave the world."
  @spec grace_ms() :: pos_integer()
  def grace_ms, do: cfg(:grace_ms)

  def reach, do: @reach

  # ── the world's nooks ──

  @doc """
  A world's nooks from its spec core's `hangout.nooks`: `%{spots: [{x, y}], slots: [%{key, choices: [key],
  default}]}`, or nil for a world without any. Malformed entries are skipped; a slot whose `default` isn't one of
  its choices defaults to its first choice.
  """
  @spec config(map() | nil) :: map() | nil
  def config(core) when is_map(core) do
    case get_in(core, ["hangout", "nooks"]) do
      %{"nooks" => list} = n when is_list(list) ->
        spots =
          list
          |> Enum.flat_map(fn
            %{"at" => [x, y]} when is_number(x) and is_number(y) -> [{x, y}]
            _ -> []
          end)
          |> Enum.take(@max_nooks)

        slots = n |> Map.get("slots", []) |> parse_slots()
        if spots == [], do: nil, else: %{spots: spots, slots: slots}

      _ ->
        nil
    end
  end

  def config(_core), do: nil

  defp parse_slots(list) when is_list(list) do
    list
    |> Enum.flat_map(fn
      %{"key" => key, "choices" => choices} = s when is_binary(key) and key != "" and is_list(choices) ->
        keys =
          choices
          |> Enum.flat_map(fn
            %{"key" => k} when is_binary(k) and k != "" -> [k]
            k when is_binary(k) and k != "" -> [k]
            _ -> []
          end)
          |> Enum.uniq()
          |> Enum.take(@max_choices)

        default = Map.get(s, "default")

        if keys == [],
          do: [],
          else: [%{key: key, choices: keys, default: if(default in keys, do: default, else: hd(keys))}]

      _ ->
        []
    end)
    |> Enum.uniq_by(& &1.key)
    |> Enum.take(@max_slots)
  end

  defp parse_slots(_), do: []

  @doc "A freshly claimed nook's furnishings: every slot at its default."
  @spec default_arrangement(map()) :: map()
  def default_arrangement(%{slots: slots}), do: Map.new(slots, &{&1.key, &1.default})

  @doc """
  An arrangement as asked for, checked against the spec's authored list: `{:ok, full}` (every slot, a slot left out
  keeps `current`'s choice, else its default) or `{:error, :bad}` (a slot or a choice that isn't on the list).
  """
  @spec arrange(map(), term(), map()) :: {:ok, map()} | {:error, :bad}
  def arrange(c, asked, current \\ %{})

  def arrange(%{slots: slots} = c, asked, current) when is_map(asked) do
    by_key = Map.new(slots, &{&1.key, &1})

    ok? =
      Enum.all?(asked, fn {k, v} ->
        case Map.get(by_key, k) do
          %{choices: choices} -> is_binary(v) and v in choices
          nil -> false
        end
      end)

    if ok? do
      base = Map.merge(default_arrangement(c), Map.take(current || %{}, Map.keys(by_key)))
      # (a stored choice since taken off the list goes back to the default)
      base = Map.new(base, fn {k, v} -> {k, if(v in by_key[k].choices, do: v, else: by_key[k].default)} end)
      {:ok, Map.merge(base, asked)}
    else
      {:error, :bad}
    end
  end

  def arrange(_c, _asked, _current), do: {:error, :bad}

  @doc "Whether `pos` ([x, y]) is in nook `i` (within `r`): `{:ok, {x, y}}` or `{:error, :no_nook | :away}`."
  @spec check(map() | nil, term(), list() | nil, number()) :: {:ok, tuple()} | {:error, atom()}
  def check(c, i, pos, r \\ @reach)

  def check(%{spots: spots}, i, pos, r) when is_integer(i) and i >= 0 do
    case Enum.at(spots, i) do
      nil -> {:error, :no_nook}
      {x, y} = at -> if within?(pos, x, y, r), do: {:ok, at}, else: {:error, :away}
    end
  end

  def check(_c, _i, _pos, _r), do: {:error, :no_nook}

  @doc "Whether `pos` is in reach of nook `i` to arrange it (a little looser than claiming)."
  def check_arrange(c, i, pos), do: check(c, i, pos, @arrange_reach)

  @doc "Whether a claim (arrangement, release) at `now_ms` is allowed, given the time of this player's last one (or nil)."
  @spec allow?(integer() | nil, integer(), :claim | :arrange | :release) :: boolean()
  def allow?(last, now, kind \\ :claim)
  def allow?(nil, _now_ms, _kind), do: true
  def allow?(last_ms, now_ms, :claim), do: now_ms - last_ms >= @claim_gap_ms
  def allow?(last_ms, now_ms, :arrange), do: now_ms - last_ms >= @arrange_gap_ms
  def allow?(last_ms, now_ms, :release), do: now_ms - last_ms >= @arrange_gap_ms

  # ── who has which ──
  # The world's claims are a map `%{nook_index => %{nook, by, name, arrangement, shelf}}`.

  @doc "The nook `user_id` holds in `claims`, or nil."
  @spec owned_by(map(), String.t()) :: integer() | nil
  def owned_by(claims, user_id) do
    Enum.find_value(claims, fn {i, c} -> if c.by == user_id, do: i end)
  end

  @doc """
  `user_id` claims nook `i`: `{:ok, claims, released, row}` (`released`: the nook they let go of, or nil; `row`: the
  new claim) or `{:error, :taken | :yours}`. One nook per player: claiming another lets the old one go.

  `remembered` is how this player last had a nook here (`%{arrangement, shelf}`, or nil): the new one is laid out the
  same way (checked against today's list; a choice since taken off it goes back to its default), else at the defaults.
  """
  @spec claim(map(), map(), integer(), String.t(), String.t(), map() | nil) ::
          {:ok, map(), integer() | nil, map()} | {:error, atom()}
  def claim(c, claims, i, user_id, name, remembered \\ nil) do
    held = Map.get(claims, i)

    cond do
      held != nil and held.by == user_id ->
        {:error, :yours}

      held != nil ->
        {:error, :taken}

      true ->
        old = owned_by(claims, user_id)
        {arrangement, shelf} = remembered_layout(c, remembered)
        show = if is_map(remembered), do: Map.get(remembered, :show, []), else: []
        row = %{nook: i, by: user_id, name: name, arrangement: arrangement, shelf: shelf, show: show || []}
        claims = claims |> Map.delete(old) |> Map.put(i, row)
        {:ok, claims, old, row}
    end
  end

  defp remembered_layout(c, %{arrangement: arr} = r) when is_map(arr) do
    case arrange(c, %{}, arr) do
      {:ok, full} -> {full, if(Map.get(full, "shelf", "none") == "none", do: nil, else: Map.get(r, :shelf))}
      _ -> {default_arrangement(c), nil}
    end
  end

  defp remembered_layout(c, _), do: {default_arrangement(c), nil}

  @doc "`user_id` lets their nook go: `{claims, freed}` (`freed`: the nook, or nil if they had none)."
  @spec release(map(), String.t()) :: {map(), integer() | nil}
  def release(claims, user_id) do
    case owned_by(claims, user_id) do
      nil -> {claims, nil}
      i -> {Map.delete(claims, i), i}
    end
  end

  # ── being here, and the grace after leaving ──
  # A claim lasts while its owner is in the world, plus `grace_ms` after they leave (another world, the game closed, a
  # dropped connection), so a quick trip somewhere and back keeps it. `away` is `%{here: %{key => [pid]}, graces:
  # %{key => deadline_ms}}`, `key` being `{world_id, user_id}`; a player may be here on more than one tab or device, and
  # the grace only starts when the last of them goes.

  @doc "Nobody here yet, no graces running."
  def away_new, do: %{here: %{}, graces: %{}}

  @doc "Session `pid` of `key` arrived: they're here (any grace running for them is cancelled)."
  @spec arrive(map(), term(), term()) :: map()
  def arrive(%{here: here, graces: graces}, key, pid) do
    pids = Map.get(here, key, [])
    %{here: Map.put(here, key, if(pid in pids, do: pids, else: [pid | pids])), graces: Map.delete(graces, key)}
  end

  @doc "Whether `key` has a session here."
  def here?(%{here: here}, key), do: Map.get(here, key, []) != []

  @doc """
  Session `pid` of `key` left at `now`. If it was their last one and they hold a nook (`owns?`), their grace starts:
  `{away, deadline | nil}`.
  """
  @spec depart(map(), term(), term(), boolean(), integer(), integer()) :: {map(), integer() | nil}
  def depart(%{here: here, graces: graces}, key, pid, owns?, now, grace) do
    pids = List.delete(Map.get(here, key, []), pid)
    here = if pids == [], do: Map.delete(here, key), else: Map.put(here, key, pids)

    if pids == [] and owns? do
      deadline = now + grace
      {%{here: here, graces: Map.put(graces, key, deadline)}, deadline}
    else
      {%{here: here, graces: graces}, nil}
    end
  end

  @doc "A grace for `key` (nobody here) starting at `now`, e.g. for a claim found in the table after a restart."
  @spec start_grace(map(), term(), integer(), integer()) :: map()
  def start_grace(%{graces: graces} = away, key, now, grace) do
    if here?(away, key), do: away, else: %{away | graces: Map.put(graces, key, now + grace)}
  end

  @doc "The graces that are over at `now` (their nooks to be freed), and `away` without them: `{[key], away}`."
  @spec due(map(), integer()) :: {[term()], map()}
  def due(%{graces: graces} = away, now) do
    {over, kept} = Enum.split_with(graces, fn {_k, d} -> d <= now end)
    {over |> Enum.map(&elem(&1, 0)) |> Enum.sort(), %{away | graces: Map.new(kept)}}
  end

  @doc "The soonest grace deadline, or nil."
  def next_deadline(%{graces: graces}) when map_size(graces) == 0, do: nil
  def next_deadline(%{graces: graces}), do: graces |> Map.values() |> Enum.min()

  # ── the shelf ──

  @doc """
  What stands on a nook's shelf: one of its owner's finds, as `%{"label", "color"}` (or nil, for a plain curio). The
  favourite keepsake if they have one (the first of `keepsakes` that is among `cards`), else their newest find.
  `cards` is `[{discovery_id, card}]` oldest first (`Server.Discoveries.cards/2`).
  """
  @spec shelf_find([String.t()], list()) :: map() | nil
  def shelf_find(keepsakes, cards) when is_list(cards) do
    card_map = Map.new(cards)

    card =
      case Enum.find(keepsakes || [], &Map.has_key?(card_map, &1)) do
        nil -> cards |> List.last() |> then(&(&1 && elem(&1, 1)))
        id -> card_map[id]
      end

    case card do
      %{} = c ->
        k = Map.get(c, "keepsake", %{})

        case Map.get(k, "label") do
          l when is_binary(l) and l != "" -> %{"label" => l, "color" => color(Map.get(k, "color"))}
          _ -> nil
        end

      _ ->
        nil
    end
  end

  def shelf_find(_keepsakes, _cards), do: nil

  defp color([r, g, b | _]) when is_number(r) and is_number(g) and is_number(b), do: [r, g, b]
  defp color(_), do: [0.8, 0.8, 0.86]

  @doc "A claim as the client sees it."
  @spec view(map()) :: map()
  def view(c),
    do: %{nook: c.nook, by: c.by, name: c.name, arrangement: c.arrangement, shelf: c.shelf, show: Map.get(c, :show, [])}

  @doc "Every claim as the client sees it, by nook."
  @spec views(map()) :: [map()]
  def views(claims), do: claims |> Map.values() |> Enum.sort_by(& &1.nook) |> Enum.map(&view/1)

  defp within?([px, py], x, y, r) when is_number(px) and is_number(py),
    do: (px - x) * (px - x) + (py - y) * (py - y) <= r * r

  defp within?(_pos, _x, _y, _r), do: false
end
