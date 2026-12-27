defmodule Server.DashboardTest do
  @moduledoc """
  The private dashboard: play time as the world channel records it (`Server.PlayTime`), what's worked out from it
  and the rest of the database (`Server.Dashboard.Stats`), its own little web server, and that the game's web
  server has no way to it.
  """
  use Server.ChannelCase, async: false
  import Ecto.Query
  import Plug.Test

  alias Server.{
    Accounts,
    Dashboard,
    Discoveries,
    Economy,
    PlayTime,
    PlayVisit,
    Repo,
    Saves,
    UserSocket,
    Worlds
  }

  alias Server.Dashboard.Stats

  defp token, do: "dash-#{System.unique_integer([:positive])}"

  defp user(t \\ token()) do
    {:ok, account} = Accounts.resolve_token(t)
    account.user_id
  end

  defp seed_world(name, secret \\ nil) do
    id = Ecto.UUID.generate()
    core = if secret, do: %{"secret" => %{"id" => secret, "position" => [0, 0]}}, else: %{}

    {:ok, _} =
      Worlds.upsert(%{
        world_id: id,
        slug: "dash-#{System.unique_integer([:positive])}",
        name: name,
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => core, "profiles" => %{"2d" => %{}}}
      })

    id
  end

  # A visit from `from` to `to` minutes ago (`to` nil: still going, last heard from just now).
  defp visit(user, world, from, to) do
    now = DateTime.utc_now()
    at = &DateTime.add(now, -&1 * 60, :second)

    Repo.insert!(%PlayVisit{
      user_id: user,
      world_id: world,
      started_at: at.(from),
      last_at: at.(to || 0),
      ended_at: to && at.(to)
    })
  end

  defp row(user), do: Enum.find(Stats.players(), &(&1.id == user))

  describe "recording" do
    test "a stay in a world is one visit, opened on joining, kept going, and closed on leaving" do
      w = seed_world("Testmere")
      t = token()
      {:ok, socket} = connect(UserSocket, %{"token" => t})
      {:ok, _, ch} = subscribe_and_join(socket, "world:" <> w, %{})
      assert_push("load", _)
      id = user(t)

      assert [%{world_id: ^w, ended_at: nil} = opened] =
               Repo.all(from(v in PlayVisit, where: v.user_id == ^id))

      assert row(id).here == "Testmere"

      send(ch.channel_pid, :still_here)
      :sys.get_state(ch.channel_pid)
      going = Repo.get!(PlayVisit, opened.id)
      assert DateTime.compare(going.last_at, opened.last_at) == :gt
      assert going.ended_at == nil

      Process.unlink(ch.channel_pid)
      watched = Process.monitor(ch.channel_pid)
      leave(ch)
      assert_receive {:DOWN, ^watched, _, _, _}, 1_000
      assert %{ended_at: %DateTime{}} = Repo.get!(PlayVisit, opened.id)
      assert row(id).here == nil
    end

    test "a visit that can't be written never troubles the player" do
      ExUnit.CaptureLog.capture_log(fn ->
        assert PlayTime.arrive("not an id", "somewhere") == nil
      end)

      assert PlayTime.still_here(nil) == :ok
      assert PlayTime.leave(nil) == :ok
    end
  end

  describe "sittings" do
    test "visits close together are one sitting, and a longer gap starts another" do
      id = user()
      w = seed_world("A")
      visit(id, w, 200, 170)
      # travelled at once, then was gone four minutes
      visit(id, "home:" <> id, 170, 160)
      visit(id, w, 156, 146)
      # an hour later
      visit(id, w, 80, 70)

      assert %{sittings: 2} = p = row(id)
      assert_in_delta p.seconds, 60 * 60, 1
      assert_in_delta p.average, 30 * 60, 1

      assert [latest, first] = Stats.player(id).sittings
      assert_in_delta latest.seconds, 10 * 60, 1
      assert_in_delta first.seconds, 50 * 60, 1
      assert first.worlds == ["A", "Home"]
    end

    test "a short visit inside a longer one doesn't cut the sitting in two" do
      id = user()
      w = seed_world("A")
      visit(id, w, 120, 30)
      visit(id, w, 119, 118)
      visit(id, w, 28, 20)
      assert row(id).sittings == 1
    end

    test "time played before any of this was recorded counts in the total, not in the average" do
      id = user()

      Repo.query!("UPDATE accounts SET play_seconds_before = 7200 WHERE user_id = $1", [
        Ecto.UUID.dump!(id)
      ])

      assert %{seconds: 7200.0, sittings: 0, average: nil} = row(id)
      visit(id, seed_world("A"), 30, 20)
      p = row(id)
      assert_in_delta p.seconds, 7800, 1
      assert_in_delta p.average, 600, 1
    end

    test "somebody cut off when the server went down isn't here for ever" do
      id = user()
      v = visit(id, seed_world("A"), 30, nil)
      assert row(id).here == "A"

      Repo.update_all(from(x in PlayVisit, where: x.id == ^v.id),
        set: [last_at: DateTime.add(DateTime.utc_now(), -200, :second)]
      )

      assert row(id).here == nil
    end
  end

  test "a player's coins, secrets, bond and friends" do
    id = user()
    friend = user()
    before = Stats.overview(30, nil).secrets
    w = seed_world("Hidden", "dash_secret")
    {:ok, _} = Economy.grant_currency(id, "coins", 30)
    {:ok, _} = Economy.sink_currency(id, "coins", 50)

    {:ok, :new} =
      Discoveries.record(id, "dash_secret", w, card: %{"keepsake" => %{"label" => "a bell"}})

    Saves.store(id, %{"met" => true, "bond" => 0.375, "own" => %{"species" => "fox"}})

    for {a, b} <- [{id, friend}, {friend, id}],
        do:
          Repo.query!(
            "INSERT INTO friendships (user_id, friend_id, inserted_at) VALUES ($1, $2, now())",
            Enum.map([a, b], &Ecto.UUID.dump!/1)
          )

    assert %{coins: 100, secrets: 1, bond: 0.375, animal: "fox", met: true, friends: 1} = row(id)
    assert %{coins: 120, secrets: 0, bond: nil, animal: nil, met: false} = row(friend)

    all = Stats.overview(30, nil)
    assert all.secrets == before + 1
    assert %{found: 1, name: "Hidden"} = Enum.find(all.worlds, &(&1.id == w))

    assert %{earned: 150, spent: 50, secrets: [%{world: "Hidden", keepsake: "a bell"}]} =
             Stats.player(id)

    assert Stats.player(Ecto.UUID.generate()) == nil
    assert Stats.player("nonsense") == nil
  end

  test "the demo account a server is seeded with isn't a player" do
    demo = user(Server.Seeds.demo_token())
    real = user()
    ids = Enum.map(Stats.players(), & &1.id)
    assert real in ids
    refute demo in ids
    assert List.last(Stats.overview(7, "UTC").daily).new == 1
  end

  test "nonsense in a companion's save reads as nothing" do
    odd = user()
    Saves.store(odd, %{"bond" => "lots", "own" => ["?"]})
    assert %{bond: nil, animal: nil, met: true} = row(odd)
    big = user()
    Saves.store(big, %{"bond" => 7})
    assert row(big).bond == 1
  end

  test "each day has who played and for how long, split at midnight, and empty days are there too" do
    id = user()
    midnight = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000])
    at = &DateTime.add(midnight, &1, :second)
    # an hour before midnight to a minute past it, the day before yesterday into yesterday
    Repo.insert!(%PlayVisit{
      user_id: id,
      world_id: "x",
      started_at: at.(-86_400 - 3600),
      last_at: at.(-86_400 + 60),
      ended_at: at.(-86_400 + 60)
    })

    assert [first, _, _, _, two_ago, yesterday, today] = Stats.overview(7, "Etc/UTC").daily
    assert {first.players, first.seconds, first.new} == {0, 0.0, 0}
    assert today.day == Date.to_iso8601(Date.utc_today())
    assert {two_ago.players, two_ago.seconds} == {1, 3600.0}
    assert {yesterday.players, yesterday.seconds} == {1, 60.0}
    assert today.new == 1

    # In a zone two hours ahead it was all on one day.
    ahead = Stats.overview(7, "Etc/GMT-2").daily
    assert ahead |> Enum.map(& &1.seconds) |> Enum.reject(&(&1 == 0)) == [3660.0]

    assert %{tz: "UTC"} = Stats.overview(7, "Nowhere/At_all")
    assert length(Stats.overview(0, "UTC").daily) == 3
  end

  test "worlds count only what's in range, and everyone's homes as one" do
    [a, b] = [user(), user()]
    w = seed_world("Range")
    visit(a, w, 60 * 24 * 20, 60 * 24 * 20 - 30)
    visit(a, "home:" <> a, 50, 40)
    visit(b, "home:" <> a, 50, 40)

    find = fn days, id -> Enum.find(Stats.overview(days, "UTC").worlds, &(&1.id == id)) end
    assert %{seconds: +0.0, visits: 0} = find.(7, w)
    assert_in_delta find.(30, w).seconds, 1800, 1
    assert_in_delta find.(0, w).seconds, 1800, 1
    assert %{name: "Homes", players: 2, visits: 2, found: nil} = find.(7, "home")
    assert "A friend's home" in Enum.map(Stats.player(b).worlds, & &1.name)
  end

  describe "the web server" do
    defp fetch(path, method \\ :get),
      do: Dashboard.Router.call(conn(method, path), Dashboard.Router.init([]))

    test "serves the page, its files and the numbers, and lets nothing be kept or framed" do
      page = fetch("/")
      assert page.status == 200
      assert page.resp_body =~ "Gates of Elyra stats"
      assert Plug.Conn.get_resp_header(page, "cache-control") == ["no-store"]
      assert [csp] = Plug.Conn.get_resp_header(page, "content-security-policy")
      assert csp =~ "default-src 'self'"
      assert fetch("/app.js").status == 200
      assert fetch("/style.css").status == 200

      id = user()
      stats = fetch("/api/stats?days=7&tz=Europe/London")
      assert stats.status == 200

      assert %{"players" => players, "days" => 7, "tz" => "Europe/London"} =
               Jason.decode!(stats.resp_body)

      assert Enum.any?(players, &(&1["id"] == id))
      assert Jason.decode!(fetch("/api/stats?days=lots").resp_body)["days"] == 30
      assert Jason.decode!(fetch("/api/players/#{id}").resp_body)["id"] == id
      assert fetch("/api/players/nobody").status == 404
    end

    test "never says anything a login could be made of" do
      t = token()
      user(t)
      body = fetch("/api/stats").resp_body

      for secret <- [t, Server.Devices.hash_token(t), "token", "friend_code", "recovery"],
          do: refute(body =~ secret)
    end

    test "has nothing that changes anything" do
      for method <- [:post, :put, :patch, :delete],
          path <- ["/", "/api/stats"],
          do: assert(fetch(path, method).status == 404)
    end
  end

  test "the game's web server has no way to it, and neither process runs the other" do
    for path <- [
          "/api/stats",
          "/api/players/#{user()}",
          "/dashboard",
          "/app.js",
          "/style.css",
          "/dashboard/index.html"
        ] do
      assert Server.Endpoint.call(conn(:get, path), Server.Endpoint.init([])).status == 404
    end

    assert Server.Application.children(:dashboard) == [Server.Repo, Server.Dashboard]
    refute Server.Dashboard in Server.Application.children(:game)
    assert Server.Endpoint in Server.Application.children(:game)
  end
end
