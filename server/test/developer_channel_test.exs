defmodule Server.DeveloperChannelTest do
  @moduledoc """
  Who may use Developer mode (issue 205): the server says so on join and the moment it changes, and refuses the
  developers' things to everyone else. And recovery words, asked for over the channel.
  """
  use Server.ChannelCase, async: false
  import ExUnit.CaptureIO
  alias Server.{Accounts, Admin, Economy, Recovery, Saves, UserSocket, Worlds}

  setup do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "devs-#{System.unique_integer([:positive])}",
        name: "Developers",
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => %{}, "profiles" => %{"2d" => %{}}}
      })

    token = "devs-#{System.unique_integer([:positive])}"
    {:ok, account} = Accounts.resolve_token(token)
    %{world: world_id, token: token, uid: account.user_id}
  end

  defp enter(ctx) do
    {:ok, socket} = connect(UserSocket, %{"token" => ctx.token})
    {:ok, _, socket} = subscribe_and_join(socket, "world:" <> ctx.world, %{})
    socket
  end

  defp allow(uid, yes), do: capture_io(fn -> assert Admin.developer(uid, yes) == :ok end)

  # Everything the channel was sent before this has been dealt with.
  defp settle(socket), do: :sys.get_state(socket.channel_pid)

  test "nobody is a developer until the console says so, and then at once", ctx do
    enter(ctx)
    assert_push "account", %{developer: false, words_made_ms: nil}
    allow(ctx.uid, true)
    assert_push "account", %{developer: true}
    allow(ctx.uid, false)
    assert_push "account", %{developer: false}
    assert capture_io(fn -> assert Admin.developer("Nobody Atall", true) == {:error, :not_found} end) =~ "No player"
  end

  test "a met companion can't be started over, except by a developer", ctx do
    Saves.store(ctx.uid, %{"met" => true, "bond" => 0.7})
    socket = enter(ctx)
    assert_push "load", _

    push(socket, "save", %{"companion" => %{"met" => false}})
    settle(socket)
    assert Saves.load(ctx.uid).companion == %{"met" => true, "bond" => 0.7}
    push(socket, "save", %{"companion" => %{"met" => true, "bond" => 0.8}})
    settle(socket)
    assert Saves.load(ctx.uid).companion["bond"] == 0.8

    allow(ctx.uid, true)
    push(socket, "save", %{"companion" => %{"met" => false}})
    settle(socket)
    assert Saves.load(ctx.uid).companion == %{"met" => false}
  end

  test "Fill my bag needs a server that offers it AND a developer", ctx do
    Application.put_env(:server, :dev_tools, true)
    on_exit(fn -> Application.delete_env(:server, :dev_tools) end)
    socket = enter(ctx)
    before = Economy.balance(ctx.uid, "coins")
    push(socket, "i:dev:stock", %{})
    assert_push "i:dev:refused", %{reason: "not_here"}
    assert Economy.balance(ctx.uid, "coins") == before

    allow(ctx.uid, true)
    push(socket, "i:dev:stock", %{})
    assert_push "i:dev:stocked", %{}, 2_000
  end

  test "recovery words arrive once, and the account says when they were made", ctx do
    socket = enter(ctx)
    assert_push "account", %{words_made_ms: nil}
    push(socket, "recovery_words", %{})
    assert_push "recovery_words", %{words: words}, 2_000
    assert {:ok, ^words} = Recovery.parse(Enum.join(words, " "))
    assert_push "account", %{words_made_ms: ms}
    assert is_integer(ms)
  end
end
