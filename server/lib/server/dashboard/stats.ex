defmodule Server.Dashboard.Stats do
  @moduledoc """
  The questions the private dashboard asks the database (`Server.Dashboard`). Reads only; every time it gives
  is unix ms, every length of time is seconds.

  A **sitting** is one go at playing: a player's visits to worlds (`play_visits`, `Server.PlayTime`) joined up,
  as long as they were never away for more than 10 minutes. Its length is the time they were in a world, so the
  gaps aren't counted. Travelling, a dropped connection or a phone put down for a moment is all one sitting.

  What a companion's save says (`bond`, its animal) is the client's own word, so anything odd in it reads as
  nothing rather than breaking the page.
  """
  alias Server.Repo

  @gap_minutes 10
  # A visit is touched once a minute; one quiet for longer than this was cut off when the server went down.
  @here_seconds 150

  # Every sitting there has been: user_id, started_at, last_at, seconds, worlds (in the order they were visited).
  @sittings """
  marked AS (
    SELECT v.*, CASE WHEN started_at <= max(last_at) OVER (PARTITION BY user_id ORDER BY started_at, id
        ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) + interval '#{@gap_minutes} minutes' THEN 0 ELSE 1 END AS fresh
    FROM play_visits v
  ),
  numbered AS (
    SELECT m.*, sum(fresh) OVER (PARTITION BY user_id ORDER BY started_at, id) AS n FROM marked m
  ),
  sittings AS (
    SELECT user_id, min(started_at) AS started_at, max(last_at) AS last_at,
           sum(extract(epoch FROM last_at - started_at))::float8 AS seconds,
           array_agg(world_id ORDER BY started_at, id) AS worlds
    FROM numbered GROUP BY user_id, n
  )
  """

  # Accounts (`a`) that are people: not the demo one that comes with every server (Server.Seeds).
  @people "NOT EXISTS (SELECT 1 FROM devices d WHERE d.user_id = a.user_id AND d.token_hash = '#{Server.Devices.hash_token(Server.Seeds.demo_token())}')"

  @here "ended_at IS NULL AND last_at > (now() AT TIME ZONE 'utc') - interval '#{@here_seconds} seconds'"

  # Where a visit was, with everybody's homes counting as one place.
  @place "CASE WHEN world_id LIKE 'home:%' THEN 'home' ELSE world_id END"

  @doc """
  Everything on the front page. `days` is how far back the charts and the worlds go (0 for all of it); `tz` is
  the time zone whose midnights split the days.
  """
  @spec overview(non_neg_integer(), String.t() | nil) :: map()
  def overview(days, tz) do
    tz = known_zone(tz)
    since = since(days, tz)
    players = players()

    %{
      now: System.system_time(:millisecond),
      days: days,
      tz: tz,
      secrets: Enum.count(secrets()),
      players: players,
      daily: daily(since, tz),
      worlds: worlds(since, players)
    }
  end

  @doc "Every player there is, with what they've done, most recently seen first."
  @spec players() :: [map()]
  def players do
    rows("""
    WITH #{@sittings},
    played AS (
      SELECT user_id, count(*) AS sittings, sum(seconds) AS seconds, avg(seconds) AS average, max(last_at) AS last_at
      FROM sittings GROUP BY user_id
    ),
    here AS (
      SELECT DISTINCT ON (user_id) user_id, world_id FROM play_visits WHERE #{@here} ORDER BY user_id, started_at DESC
    ),
    seen AS (SELECT user_id, max(last_seen_at) AS at FROM devices GROUP BY user_id),
    found AS (SELECT user_id, count(*) AS n FROM discoveries GROUP BY user_id),
    friends AS (SELECT user_id, count(*) AS n FROM friendships GROUP BY user_id)
    SELECT a.user_id::text AS id, a.display_name AS name,
           #{ms("a.inserted_at")} AS joined,
           #{ms("greatest(p.last_at, seen.at)")} AS last_played,
           h.world_id AS here_id, #{world_name("h.world_id", "a.user_id")} AS here,
           a.play_seconds_before AS before,
           coalesce(p.seconds, 0) + a.play_seconds_before AS seconds,
           coalesce(p.sittings, 0) AS sittings, p.average AS average,
           coalesce(m.balance, 0) AS coins, coalesce(f.n, 0) AS secrets, coalesce(fr.n, 0) AS friends,
           c.data AS companion
    FROM accounts a
    LEFT JOIN played p USING (user_id)
    LEFT JOIN here h USING (user_id)
    LEFT JOIN seen USING (user_id)
    LEFT JOIN found f USING (user_id)
    LEFT JOIN friends fr USING (user_id)
    LEFT JOIN player_currencies m ON m.user_id = a.user_id AND m.currency_type = 'coins'
    LEFT JOIN (
      SELECT user_id, jsonb_build_object('met', data->'met', 'bond', data->'bond', 'animal', data#>'{own,species}') AS data
      FROM companions
    ) c ON c.user_id = a.user_id
    WHERE #{@people}
    ORDER BY (h.world_id IS NOT NULL) DESC, greatest(p.last_at, seen.at) DESC NULLS LAST, a.inserted_at DESC
    """)
    |> Enum.map(&with_companion/1)
  end

  @doc """
  How many people played each day since `since`, for how long, and the most there were online at once (`peak`), with
  the empty days left in.
  """
  @spec daily(NaiveDateTime.t() | nil, String.t()) :: [map()]
  def daily(since, tz) do
    rows(
      """
      WITH days AS (
        SELECT d::date AS day, (d AT TIME ZONE $2) AT TIME ZONE 'utc' AS starts,
               ((d + interval '1 day') AT TIME ZONE $2) AT TIME ZONE 'utc' AS ends
        FROM generate_series(
          date_trunc('day', (coalesce($1::timestamp, (SELECT min(started_at) FROM play_visits), now() AT TIME ZONE 'utc')
            AT TIME ZONE 'utc') AT TIME ZONE $2),
          date_trunc('day', now() AT TIME ZONE $2), interval '1 day') d
      ),
      #{online("''")},
      played AS (
        SELECT d.day, count(DISTINCT v.user_id) AS players,
               sum(extract(epoch FROM least(v.last_at, d.ends) - greatest(v.started_at, d.starts)))::float8 AS seconds
        FROM play_visits v #{on_days("v.started_at", "v.last_at")}
        WHERE $1::timestamp IS NULL OR v.last_at >= $1::timestamp
        GROUP BY d.day
      ),
      peaks AS (
        #{peaks("d.day", "greatest(o.starts, d.starts)", "least(o.ends, d.ends)", "online o " <> on_days("o.starts", "o.ends"))}
      )
      SELECT d.day::text AS day, coalesce(v.players, 0) AS players, coalesce(v.seconds, 0) AS seconds,
             coalesce(p.peak, 0) AS peak,
             (SELECT count(*) FROM accounts a WHERE #{@people} AND a.inserted_at >= d.starts AND a.inserted_at < d.ends) AS new
      FROM days d
      LEFT JOIN peaks p ON p.of = d.day
      LEFT JOIN played v ON v.day = d.day
      ORDER BY d.day
      """,
      [since, tz]
    )
  end

  @doc """
  Every world: how many of `players` are there now, how long people have spent there since `since`, how many of them,
  the most there at once (`peak`), and how many have ever found its secret. Everybody's homes count as one.
  """
  @spec worlds(NaiveDateTime.t() | nil, [map()]) :: [map()]
  def worlds(since, players) do
    # Counted from the players themselves, so it always adds up to the number online.
    here = players |> Enum.filter(& &1.here_id) |> Enum.frequencies_by(&place(&1.here_id))
    found = rows("SELECT discovery_id AS id, count(*) AS n FROM discoveries GROUP BY discovery_id") |> Map.new(&{&1.id, &1.n})
    secret_of = Map.new(secrets(), &{&1.world_id, &1.id})

    rows(
      """
      WITH spent AS (
        SELECT #{@place} AS world_id,
               sum(extract(epoch FROM last_at - greatest(started_at, coalesce($1::timestamp, started_at))))::float8 AS seconds,
               count(*) AS visits, count(DISTINCT user_id) AS players
        FROM play_visits WHERE $1::timestamp IS NULL OR last_at >= $1::timestamp
        GROUP BY 1
      ),
      #{online(@place)},
      peaks AS (
        #{peaks("place", "greatest(starts, coalesce($1::timestamp, starts))", "ends", "online")}
      ),
      known AS (
        SELECT world_id::text AS world_id, name FROM world_definitions WHERE status = 'active'
        UNION ALL SELECT 'home', 'Homes'
      )
      SELECT world_id AS id, coalesce(k.name, 'A world that''s gone') AS name, coalesce(s.seconds, 0) AS seconds,
             coalesce(s.visits, 0) AS visits, coalesce(s.players, 0) AS players, coalesce(p.peak, 0) AS peak
      FROM known k FULL JOIN spent s USING (world_id) LEFT JOIN peaks p ON p.of = world_id
      ORDER BY 3 DESC, 2
      """,
      [since]
    )
    |> Enum.map(fn w ->
      secret = secret_of[w.id]
      Map.merge(w, %{found: secret && Map.get(found, secret, 0), here: Map.get(here, w.id, 0)})
    end)
  end

  @doc "One player closer up: their latest sittings, where their time goes, what they've found, and their coins. Nil if there's nobody by that id."
  @spec player(String.t()) :: map() | nil
  def player(id) do
    with {:ok, uuid} <- Ecto.UUID.dump(String.downcase(id)),
         [about] <- about(uuid) do
      Map.merge(about, %{
        id: String.downcase(id),
        sittings: sittings_of(uuid),
        worlds:
          rows(
            """
            SELECT #{world_name("v.world_id", "v.user_id")} AS name,
                   sum(extract(epoch FROM last_at - started_at))::float8 AS seconds, count(*) AS visits
            FROM play_visits v WHERE user_id = $1 GROUP BY 1 ORDER BY 2 DESC
            """,
            [uuid]
          ),
        secrets:
          rows(
            """
            SELECT d.discovery_id AS id, #{ms("d.inserted_at")} AS at,
                   coalesce(w.name, d.card->>'world_name', d.discovery_id) AS world, d.card#>>'{keepsake,label}' AS keepsake
            FROM discoveries d LEFT JOIN world_definitions w ON w.spec#>>'{core,secret,id}' = d.discovery_id
            WHERE d.user_id = $1 ORDER BY d.inserted_at DESC
            """,
            [uuid]
          )
      })
    else
      _ -> nil
    end
  end

  defp about(uuid) do
    rows(
      """
      SELECT a.play_seconds_before AS before, h.house IS NOT NULL AS house, coalesce(array_length(h.tank, 1), 0) AS tank,
             (SELECT count(*) FROM devices d WHERE d.user_id = a.user_id AND d.revoked_at IS NULL) AS devices,
             (SELECT coalesce(sum(amount), 0)::bigint FROM economy_ledger l
               WHERE l.to_user = a.user_id AND l.asset_kind = 'currency' AND l.asset_ref = 'coins') AS earned,
             (SELECT coalesce(sum(amount), 0)::bigint FROM economy_ledger l
               WHERE l.from_user = a.user_id AND l.asset_kind = 'currency' AND l.asset_ref = 'coins') AS spent
      FROM accounts a LEFT JOIN homes h ON h.owner_id = a.user_id WHERE a.user_id = $1
      """,
      [uuid]
    )
  end

  defp sittings_of(uuid) do
    names = Map.new(rows("SELECT world_id::text AS id, name FROM world_definitions"), &{&1.id, &1.name})
    mine = "home:" <> Ecto.UUID.load!(uuid)

    rows(
      """
      WITH #{@sittings}
      SELECT #{ms("started_at")} AS started, seconds, worlds FROM sittings
      WHERE user_id = $1 ORDER BY started_at DESC LIMIT 20
      """,
      [uuid]
    )
    |> Enum.map(fn s ->
      worlds =
        Enum.map(s.worlds, fn
          ^mine -> "Home"
          "home:" <> _ -> "A friend's home"
          id -> names[id] || "A world that's gone"
        end)

      %{s | worlds: Enum.uniq(worlds)}
    end)
  end

  # When each person was online in each `place`, since $1: `online` (place, user_id, starts, ends). Somebody's visits
  # that overlap are one stretch, so a player with two connections for a moment is still one player. Whoever is here
  # is here until now, not until their visit was last touched.
  defp online(place) do
    """
    spells AS (
      SELECT #{place} AS place, user_id, id, started_at AS starts,
             CASE WHEN #{@here} THEN greatest(last_at, now() AT TIME ZONE 'utc') ELSE last_at END AS ends
      FROM play_visits WHERE $1::timestamp IS NULL OR last_at >= $1::timestamp
    ),
    joined AS (
      SELECT s.*, CASE WHEN starts <= max(ends) OVER (PARTITION BY place, user_id ORDER BY starts, id
          ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) THEN 0 ELSE 1 END AS fresh
      FROM spells s
    ),
    online AS (
      SELECT place, user_id, min(starts) AS starts, max(ends) AS ends
      FROM (SELECT j.*, sum(fresh) OVER (PARTITION BY place, user_id ORDER BY starts, id) AS n FROM joined j) j
      GROUP BY place, user_id, n
    )
    """
  end

  # Joins each stretch of time to the `days` (d) it touches, by working out which those are: comparing every stretch
  # with every day is far too slow once there's a year of them. $2 is the time zone.
  defp on_days(starts, ends) do
    day = &"date_trunc('day', #{&1} AT TIME ZONE 'utc' AT TIME ZONE $2)"

    "CROSS JOIN LATERAL generate_series(#{day.(starts)}, #{day.(ends)}, interval '1 day') touched " <>
      "JOIN days d ON d.day = touched::date"
  end

  # The most stretches of `from` going on at once, for each `of`: one up as each starts, one down as it ends.
  defp peaks(of, starts, ends, from) do
    """
    SELECT of, max(n)::bigint AS peak FROM (
      SELECT of, sum(step) OVER (PARTITION BY of ORDER BY at, step DESC) AS n FROM (
        SELECT #{of} AS of, #{starts} AS at, 1 AS step FROM #{from}
        UNION ALL SELECT #{of}, #{ends}, -1 FROM #{from}
      ) steps
    ) counts GROUP BY of
    """
  end

  defp place("home:" <> _), do: "home"
  defp place(world_id), do: world_id

  # The secret each open world hides.
  defp secrets do
    rows("""
    SELECT world_id::text AS world_id, spec#>>'{core,secret,id}' AS id FROM world_definitions
    WHERE status = 'active' AND spec#>>'{core,secret,id}' IS NOT NULL
    """)
  end

  defp with_companion(%{companion: save} = row) do
    # A save from before the first meeting existed says nothing of it, and is of a companion long since met.
    met = is_map(save) and save["met"] != false

    row
    |> Map.delete(:companion)
    |> Map.merge(%{
      met: met,
      bond: if(met and is_number(save["bond"]), do: save["bond"] |> max(0) |> min(1)),
      animal: if(met and is_binary(save["animal"]), do: save["animal"])
    })
  end

  # Midnight (in `tz`) at the start of the first of the last `days` days, in UTC as the database keeps it.
  defp since(0, _tz), do: nil

  defp since(days, tz) do
    [%{at: at}] =
      rows(
        """
        SELECT ((date_trunc('day', now() AT TIME ZONE $1) - make_interval(days => $2)) AT TIME ZONE $1) AT TIME ZONE 'utc' AS at
        """,
        [tz, days - 1]
      )

    at
  end

  defp known_zone(tz) when is_binary(tz) do
    case rows("SELECT name FROM pg_timezone_names WHERE name = $1", [tz]) do
      [_ | _] -> tz
      [] -> "UTC"
    end
  end

  defp known_zone(_), do: "UTC"

  # A world's name, as `who` would call it: their own home is Home.
  defp world_name(id, who) do
    """
    (CASE WHEN #{id} IS NULL THEN NULL
          WHEN #{id} = 'home:' || #{who}::text THEN 'Home'
          WHEN #{id} LIKE 'home:%' THEN 'A friend''s home'
          ELSE coalesce((SELECT wd.name FROM world_definitions wd WHERE wd.world_id::text = #{id}), 'A world that''s gone') END)
    """
  end

  defp ms(column), do: "(extract(epoch FROM #{column}) * 1000)::bigint"

  # Rows as maps keyed by the names the query gives its columns (all written in this file, so a small, fixed set).
  defp rows(sql, params \\ []) do
    %{columns: columns, rows: rows} = Repo.query!(sql, params)
    keys = Enum.map(columns, &String.to_atom/1)
    Enum.map(rows, fn row -> keys |> Enum.zip(row) |> Map.new() end)
  end
end
