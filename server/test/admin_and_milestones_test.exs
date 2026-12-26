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
end
