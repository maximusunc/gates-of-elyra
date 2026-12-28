defmodule Server.AdminAndMilestonesTest do
  @moduledoc """
  The playtest helpers: one `milestone=` log line per moment worth knowing (keyed by the player's id, nothing
  personal), and `Server.Admin`, the console helpers (find a player, grant coins, unstick them).
  """
  use Server.ChannelCase, async: false
  import ExUnit.CaptureLog
  import ExUnit.CaptureIO
  alias Server.{Accounts, Admin, Economy, Milestones, PlayerLocation, Profiles, Repo, UserSocket, Whereabouts, Worlds}

  setup do
    # The test config logs warnings only; let the milestones through for these tests.
    Logger.put_module_level(Milestones, :info)
    on_exit(fn -> Logger.delete_module_level(Milestones) end)
    :ok
  end

  defp seed_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "ms-#{System.unique_integer([:positive])}",
        name: "Testmere",
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => %{}, "profiles" => %{"2d" => %{}}}
      })

    world_id
  end

  defp user_id(token) do
    {:ok, account} = Accounts.resolve_token(token)
    account.user_id
  end

  defp quietly(f), do: capture_io(fn -> send(self(), {:result, f.()}) end) && receive(do: ({:result, r} -> r))

  test "a milestone line names the event and the player's id, and nothing else about them" do
    assert Milestones.line(:joined, "abc", world: "The Vale") == "milestone=joined player=abc world=The Vale"
    assert Milestones.line(:secret_found, "abc", secret: "x\ny") == "milestone=secret_found player=abc secret=x y"
    assert Milestones.ended({:shutdown, :closed}) == "dropped"
    assert Milestones.ended({:shutdown, :left}) == "left"
    assert Milestones.ended(%RuntimeError{}) == "crashed"
  end

  test "a new player, joining a world, meeting the companion and leaving are logged" do
    t = "ms-#{System.unique_integer([:positive])}"
    log = capture_log(fn -> user_id(t) end)
    id = user_id(t)
    assert log =~ "milestone=new_player player=#{id}"

    w = seed_world()
    {:ok, socket} = connect(UserSocket, %{"token" => t})

    log =
      capture_log(fn ->
        {:ok, _, ch} = subscribe_and_join(socket, "world:" <> w, %{})
        assert_push "load", _
        push(ch, "save", %{"companion" => %{"met" => false}})
        push(ch, "save", %{"companion" => %{"met" => true}})
        push(ch, "save", %{"companion" => %{"met" => true}})
        push(ch, "friends", %{})
        assert_push "friends", _
        Process.unlink(ch.channel_pid)
        ref = leave(ch)
        assert_reply ref, :ok
        Process.sleep(50)
      end)

    assert log =~ "milestone=joined player=#{id} world=Testmere"
    assert length(String.split(log, "milestone=companion_met player=#{id}")) == 2, "met is logged once"
    assert log =~ "milestone=left_world player=#{id} world=Testmere how=left"
  end

  test "find resolves a name, a friend code or an id" do
    id = user_id("ms-find-#{System.unique_integer([:positive])}")
    profile = Profiles.ensure(id)
    assert Admin.resolve(profile.name |> String.upcase()) in [{:ok, id}, {:error, :ambiguous}]
    assert Admin.resolve(profile.friend_code) == {:ok, id}
    assert Admin.resolve(id) == {:ok, id}
    assert Admin.resolve("Nobody Atall") == {:error, :not_found}
    assert Admin.resolve("Sixteen Letters!") == {:error, :not_found}, "a name as long as a raw id is still a name"
    assert quietly(fn -> Admin.find(id) end) == :ok
  end

  test "grant_coins adds to the wallet, through the ledger" do
    id = user_id("ms-coins-#{System.unique_integer([:positive])}")
    before = Economy.balance(id, "coins")
    assert quietly(fn -> Admin.grant_coins(id, 25) end) == :ok
    assert Economy.balance(id, "coins") == before + 25
    assert Economy.ledger_balance(id, "coins") == Economy.balance(id, "coins")
  end

  test "unstick walks a player back to the Gateway and forgets where they stood" do
    t = "ms-stuck-#{System.unique_integer([:positive])}"
    id = user_id(t)
    w = seed_world()
    Whereabouts.remember(id, w, [10.0, 20.0])
    {:ok, socket} = connect(UserSocket, %{"token" => t})
    {:ok, _, _ch} = subscribe_and_join(socket, "world:" <> w, %{})
    assert_push "load", _

    assert quietly(fn -> Admin.unstick(id) end) == :ok
    assert_push "sent_home", %{}
    assert Repo.get(PlayerLocation, id) == nil
  end

  defp printed(f), do: capture_io(fn -> send(self(), {:result, f.()}) end) |> then(&{&1, receive(do: ({:result, r} -> r))})

  test "rename gives a player any sensible name, at once, and nobody else's" do
    t = "ms-name-#{System.unique_integer([:positive])}"
    id = user_id(t)
    other = user_id("ms-name-#{System.unique_integer([:positive])}")
    Profiles.ensure(other)
    w = seed_world()
    {:ok, socket} = connect(UserSocket, %{"token" => t})
    {:ok, _, ch} = subscribe_and_join(socket, "world:" <> w, %{})
    assert_push "load", _
    push(ch, "identity", %{})
    code = Profiles.ensure(id).friend_code

    assert {out, :ok} = printed(fn -> Admin.rename(id, "  Zed   O'Quill ") end)
    assert out =~ "is Zed O'Quill now."
    assert_push "profile", %{name: "Zed O'Quill", friend_code: ^code}
    assert %{metas: [%{identity: %{"name" => "Zed O'Quill"}}]} = Server.Presence.list("world:" <> w)[id]
    assert Admin.resolve("zed o'quill") == {:ok, id}

    # Their own next identity still wears it.
    push(ch, "identity", %{"name" => "Somebody Else"})
    push(ch, "friends", %{})
    assert_push "friends", _
    assert %{metas: [%{identity: %{"name" => "Zed O'Quill"}}]} = Server.Presence.list("world:" <> w)[id]

    assert {_, {:error, :taken}} = printed(fn -> Admin.rename(other, "ZED O'QUILL") end)
    assert {_, :ok} = printed(fn -> Admin.rename(id, "Zed O'quill") end)

    for bad <- ["", "   ", String.duplicate("a", 21), "<b>Zed</b>", "Zed\u202Eevil", "A Wanderer", "-Zed"] do
      assert {_, {:error, :bad_name}} = printed(fn -> Admin.rename(id, bad) end)
    end
  end

  test "delete only shows who would go until it's told :forever, and then takes everything of theirs" do
    [gone, gone2, stays] = for _ <- 1..3, do: user_id("ms-del-#{System.unique_integer([:positive])}")
    for id <- [gone, gone2, stays], do: Profiles.ensure(id)
    {:ok, _} = Server.Friends.request(gone, stays)
    {:ok, _} = Server.Friends.accept(stays, gone)
    now = DateTime.utc_now()
    Repo.insert!(%Server.PlayVisit{user_id: gone, world_id: "w", started_at: DateTime.add(now, -600), last_at: now})
    {:ok, _} = Server.Discoveries.record(stays, "ms-secret", Ecto.UUID.generate(), together: true, with_ids: [gone])
    trade(gone, stays, 30)
    trade(stays, gone2, 5)
    trade(gone, gone2, 7)
    balance = Economy.balance(stays, "coins")
    assert balance == 120 + 30 - 5

    code = Profiles.ensure(gone).friend_code
    assert {out, :ok} = printed(fn -> Admin.delete([code, gone2, gone]) end)
    assert out =~ "would delete" and out =~ "played 10 min" and out =~ "Nothing is deleted yet"
    assert length(String.split(out, "joined ")) == 3, "each of the two once"
    assert Repo.get(Server.Account, gone)

    # One wrong name and nobody goes.
    assert {out, {:error, {:who, [{"Nobody Atall", :not_found}]}}} = printed(fn -> Admin.delete([gone, "Nobody Atall"], :forever) end)
    assert out =~ "Nobody was deleted"
    assert Repo.get(Server.Account, gone)

    Phoenix.PubSub.subscribe(Server.PubSub, Server.Friends.user_topic(stays))
    assert {out, :ok} = printed(fn -> Admin.delete([gone, gone2], :forever) end)
    assert out =~ "Deleted, for good"
    assert_receive {:friends_changed}

    # Nothing in the database still names them, but what a friend keeps of a find together.
    assert mentions([gone, gone2]) == [{"discoveries", "with_ids"}]
    assert Repo.get(Server.Account, stays)
    assert Server.Friends.friend_ids(stays) == []
    assert Economy.balance(stays, "coins") == balance
    assert Economy.ledger_balance(stays, "coins") == balance
    assert [%{with: ["a wanderer"]}] = Server.Discoveries.journal(stays)
  end

  test "every table that belongs to a player goes with them, or is seen to by Admin.delete" do
    %{rows: rows} =
      Repo.query!("""
      SELECT conrelid::regclass::text FROM pg_constraint
      WHERE contype = 'f' AND confrelid = 'accounts'::regclass AND confdeltype NOT IN ('c', 'n')
      """)

    assert rows |> List.flatten() |> Enum.uniq() == ["economy_ledger"], "a new table needs on_delete: :delete_all"
  end

  test "somebody who is playing isn't deleted" do
    t = "ms-busy-#{System.unique_integer([:positive])}"
    id = user_id(t)
    {:ok, socket} = connect(UserSocket, %{"token" => t})
    {:ok, _, _ch} = subscribe_and_join(socket, "world:" <> seed_world(), %{})
    assert_push "load", _
    assert {out, {:error, {:playing, [_]}}} = printed(fn -> Admin.delete(id, :forever) end)
    assert out =~ "playing right now"
    assert Repo.get(Server.Account, id)
  end

  test "a deleted player's device starts as somebody new" do
    t = "ms-again-#{System.unique_integer([:positive])}"
    id = user_id(t)
    assert {_, :ok} = printed(fn -> Admin.delete(id, :forever) end)
    assert user_id(t) != id
  end

  test "players lists everyone, the least played first, even with no name yet" do
    id = user_id("ms-list-#{System.unique_integer([:positive])}")
    played = user_id("ms-list-#{System.unique_integer([:positive])}")
    code = Profiles.ensure(played).friend_code
    now = DateTime.utc_now()
    Repo.insert!(%Server.PlayVisit{user_id: played, world_id: "w", started_at: DateTime.add(now, -120), last_at: now})
    assert {out, :ok} = printed(fn -> Admin.players() end)
    assert out =~ "(no name yet)"
    {a, _} = :binary.match(out, id)
    {b, _} = :binary.match(out, code)
    assert a < b

    # What they played before visits were recorded counts too, and the demo account isn't a player.
    Repo.query!("UPDATE accounts SET play_seconds_before = 3600 WHERE user_id = $1", [Ecto.UUID.dump!(id)])
    demo = user_id(Server.Seeds.demo_token())
    assert {out, :ok} = printed(fn -> Admin.players() end)
    assert out =~ "played 60 min"
    {a, _} = :binary.match(out, id)
    {b, _} = :binary.match(out, code)
    assert b < a
    refute out =~ demo
  end

  defp trade(from, to, coins),
    do: {:ok, _} = Economy.execute_trade(%{a: from, b: to, a_currency: %{"coins" => coins}})

  # Every {table, column} in the database holding one of these ids, as itself or inside text, json or a list.
  defp mentions(ids) do
    %{rows: columns} =
      Repo.query!("""
      SELECT c.table_name, c.column_name FROM information_schema.columns c JOIN information_schema.tables t USING (table_schema, table_name)
      WHERE c.table_schema = 'public' AND t.table_type = 'BASE TABLE' AND c.data_type IN ('uuid', 'text', 'character varying', 'jsonb', 'ARRAY')
      """)

    for [table, column] <- columns,
        %{rows: [[true]]} <- [Repo.query!(~s|SELECT EXISTS (SELECT 1 FROM "#{table}" WHERE "#{column}"::text ~ $1)|, [Enum.join(ids, "|")])],
        do: {table, column}
  end
end
