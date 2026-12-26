defmodule Server.LandTest do
  @moduledoc """
  The net, the hammer and the spade (docs/shops-kit.md): Server.LandSpots against the client's vectors, and what each tool's
  server code will and won't give over the channel.
  """
  use Server.ChannelCase, async: false
  alias Server.{Accounts, Catalog, Economy, Effects, Harvest, LandSpots, LedgerEntry, Repo, UserSocket, World, Worlds}

  @vectors Path.expand("../../gates-of-elyra/tests/world_fixtures/land_vectors.json", __DIR__)
  @client Path.expand("../../gates-of-elyra/data/land.json", __DIR__)

  setup do
    Server.Fishing.seed_definitions()
    Server.Harvest.seed_definitions()
    Server.Circuit.seed_definitions()
    Catalog.seed_definitions()
    Server.ItemHook.registry()
    Harvest.reset()
    Effects.reset()
    :ok
  end

  defp nearly(a, b), do: abs(a - b) < 0.001

  describe "the shared places" do
    setup do
      v = @vectors |> File.read!() |> Jason.decode!()
      %{v: v, spec: v["spec"]}
    end

    test "the numbers are the client's" do
      assert File.read!(@client) == File.read!(Path.expand("../priv/land.json", __DIR__))
    end

    test "wings, rocks and buried spots come out as they do on a screen", %{v: v, spec: spec} do
      w = LandSpots.net_world(spec)
      assert w.slots == v["slots"]

      for row <- v["wings"] do
        got = LandSpots.wing(w, row["slot"], trunc(row["period"]))

        case row["wing"] do
          nil ->
            assert got == nil

          want ->
            assert got.kind == want["kind"]
            assert nearly(got.x, want["x"]) and nearly(got.y, want["y"])
            at = LandSpots.flight(w, row["slot"], trunc(row["period"]), got, trunc(row["ms"]))
            assert nearly(at.x, row["at"]["x"]) and nearly(at.y, row["at"]["y"])
            assert at.settled == row["at"]["settled"]
            assert LandSpots.period_of(w, row["slot"], trunc(row["ms"])) == row["period"]
        end
      end

      assert Enum.map(LandSpots.rocks(spec), & &1.id) == v["rocks"]
      s = LandSpots.spade_world(spec)

      for row <- v["buried"] do
        case {LandSpots.buried(s, trunc(row["day"]), trunc(row["cx"]), trunc(row["cy"])), row["at"]} do
          {nil, nil} -> :ok
          {{x, y}, [wx, wy]} -> assert nearly(x, wx) and nearly(y, wy)
          other -> flunk("buried #{inspect(row)}: #{inspect(other)}")
        end
      end
    end

    test "worlds that have a tool off" do
      assert LandSpots.off?(%{"world_id" => "home:abc"}, "net")
      assert LandSpots.off?(%{"world_id" => "ebbmere"}, "spade")
      assert LandSpots.off?(%{"world_id" => "vale", "items_off" => ["hammer"]}, "hammer")
      refute LandSpots.off?(%{"world_id" => "vale"}, "spade")
    end
  end

  # ── over the channel ──

  defp seed_world(core) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{world_id: world_id, slug: "ld-#{System.unique_integer([:positive])}", name: "Land",
        display_types: ["2d"], version: 1, spec: %{"core" => core, "profiles" => %{"2d" => %{}}}})

    world_id
  end

  defp join_world(world_id) do
    token = "ld-#{System.unique_integer([:positive])}"
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, _, socket} = subscribe_and_join(socket, "world:" <> world_id, %{})
    {:ok, account} = Accounts.resolve_token(token)
    {socket, account.user_id}
  end

  # (the channel keeps whole pixels, near enough)
  defp stand_at(socket, world_id, user_id, {x, y}) do
    {x, y} = {round(x) * 1.0, round(y) * 1.0}
    push(socket, "state", %{"p" => [x, y]})
    wait_until(fn -> match?([a, b] when abs(a - x) <= 1 and abs(b - y) <= 1, Map.get(World.snapshot(world_id), user_id, %{})["p"]) end)
  end

  defp wait_until(f, tries \\ 50) do
    cond do
      f.() -> :ok
      tries == 0 -> flunk("condition never held")
      true -> Process.sleep(10) && wait_until(f, tries - 1)
    end
  end

  defp own(uid, key), do: {:ok, _} = Economy.grant_stack(uid, Catalog.id(key), 1)
  defp count(uid, id), do: Economy.owned_quantity(uid, id)

  @land %{"world_id" => "kit_test", "bounds" => %{"min" => [-1600, -1200], "max" => [1600, 1200]},
          "trees" => [[0, 0, "vale_boulder"], [100, 80], [-300, 200], [500, -300], [-600, -400]]}

  # A slot with something settled on it right now (and not about to lift), with its period and where it is.
  defp settled_wing(core) do
    w = LandSpots.net_world(core)
    now = System.system_time(:millisecond)

    Enum.find_value(0..(w.slots - 1), fn slot ->
      p = LandSpots.period_of(w, slot, now)

      with %{} = wing <- LandSpots.wing(w, slot, p),
           %{settled: true} = at <- LandSpots.flight(w, slot, p, wing, now),
           do: {slot, p, wing, {at.x, at.y}},
           else: (_ -> nil)
    end) || (Process.sleep(1000) && settled_wing(core))
  end

  test "a settled one is caught by whoever's by it, once, and not from last period or from afar" do
    w = seed_world(@land)
    {socket, uid} = join_world(w)
    {slot, period, wing, {x, y}} = settled_wing(@land)
    catch_it = fn p -> push(socket, "i:net:catch", %{"slot" => slot, "period" => p}) end

    stand_at(socket, w, uid, {x + 10.0, y})
    catch_it.(period)
    refute_push "i:net:caught", _
    own(uid, "net")
    Process.sleep(550)

    catch_it.(period - 1)
    assert_push "i:net:missed", %{reason: "flew"}

    stand_at(socket, w, uid, {x + 400.0, y})
    Process.sleep(550)
    catch_it.(period)
    assert_push "i:net:missed", %{reason: "away"}

    stand_at(socket, w, uid, {x + 10.0, y})
    Process.sleep(550)
    catch_it.(period)
    kind = wing.kind
    assert_push "i:net:caught", %{key: ^kind, n: 1, count: 1}
    assert_broadcast "harvested", %{id: id}
    assert id == "net:#{slot}:#{period}"
    assert count(uid, Catalog.id(kind)) == 1

    Process.sleep(550)
    catch_it.(period)
    assert_push "i:net:missed", %{reason: "gone"}
    assert count(uid, Catalog.id(kind)) == 1
  end

  test "rocks give after a few taps, three in time or four out of it, then rest for everyone" do
    w = seed_world(@land)
    {socket, uid} = join_world(w)
    own(uid, "hammer")
    stand_at(socket, w, uid, {400.0, 400.0})

    tap = fn good ->
      Process.sleep(300)
      push(socket, "i:hammer:strike", %{"rock" => "k0", "good" => good})
    end

    tap.(false)
    assert_push "i:hammer:no", %{reason: "away"}
    stand_at(socket, w, uid, {30.0, 0.0})
    tap.(false)
    assert_push "i:hammer:struck", %{progress: 4, need: 12}
    tap.(true)
    assert_push "i:hammer:struck", %{progress: 8}
    tap.(true)
    assert_push "i:hammer:broke", %{rock: "k0", got: [%{key: "stone", n: n} | _]}
    assert n in 1..2
    assert count(uid, 243) == n
    assert_broadcast "harvested", %{id: "k0"}

    tap.(true)
    assert_push "i:hammer:no", %{reason: "worked"}

    Harvest.reset()
    for good <- [false, false, false], do: tap.(good)
    assert_push "i:hammer:struck", %{progress: 4}
    assert_push "i:hammer:struck", %{progress: 7}
    assert_push "i:hammer:struck", %{progress: 10}
    refute_push "i:hammer:broke", _, 50
    tap.(false)
    assert_push "i:hammer:broke", _
  end

  test "digging finds a buried spot once a day each, and nothing anywhere else" do
    w = seed_world(@land)
    {socket, uid} = join_world(w)
    own(uid, "spade")
    sw = LandSpots.spade_world(@land)
    day = Server.DayClock.today()

    {cx, cy, {x, y}} =
      Enum.find_value(for(cx <- -5..4, cy <- -4..3, do: {cx, cy}), fn {cx, cy} ->
        with {x, y} <- LandSpots.buried(sw, day, cx, cy), do: {cx, cy, {x, y}}
      end)

    dig = fn ->
      Process.sleep(1250)
      push(socket, "i:spade:dig", %{})
    end

    stand_at(socket, w, uid, {0.0, 0.0})
    dig.()
    assert_push "i:spade:empty", _

    stand_at(socket, w, uid, {x + 5.0, y})
    dig.()
    assert_push "i:spade:found", %{key: key, spot: spot, n: 1}
    assert spot == "#{day}:#{cx}:#{cy}"
    assert count(uid, Catalog.id(key)) == 1

    dig.()
    assert_push "i:spade:empty", %{spot: ^spot}
  end

  test "there is only so much in a day" do
    w = seed_world(@land)
    {socket, uid} = join_world(w)
    own(uid, "hammer")
    stand_at(socket, w, uid, {30.0, 0.0})
    cap = LandSpots.cfg()["daily_cap"]

    for _ <- 1..cap do
      Repo.insert!(%LedgerEntry{txn_type: "gather", to_user: uid, asset_kind: "item", asset_ref: "x", amount: 1,
        context: %{"source" => "hammer"}, correlation_id: Ecto.UUID.generate()})
    end

    push(socket, "i:hammer:strike", %{"rock" => "k0"})
    assert_push "i:hammer:no", %{reason: "enough"}
  end

  test "a strengthening meal gives one more" do
    w = seed_world(@land)
    {socket, uid} = join_world(w)
    own(uid, "hammer")
    Effects.start(uid, "strong", 60_000)
    stand_at(socket, w, uid, {30.0, 0.0})

    for _ <- 1..3 do
      Process.sleep(300)
      push(socket, "i:hammer:strike", %{"rock" => "k0", "good" => true})
    end

    assert_push "i:hammer:broke", %{got: [%{n: n} | _]}
    assert n >= 2
  end
end
