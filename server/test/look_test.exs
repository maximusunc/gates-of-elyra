defmodule Server.LookTest do
  @moduledoc "The rig look's rules, storage and channel (docs/player-appearance-design.md, \"Player revamp\", step 3)."
  use Server.ChannelCase, async: false
  alias Server.{Accounts, Look, Presence, UserSocket, Worlds}

  @client Path.expand("../../gates-of-elyra", __DIR__)

  test "the rules are the client's, word for word" do
    mine = File.read!(Path.expand("../priv/rig/options.json", __DIR__)) |> Jason.decode!()
    theirs = File.read!(Path.join(@client, "data/rig/options.json")) |> Jason.decode!()

    assert mine == theirs,
           "copy gates-of-elyra/data/rig/options.json to server/priv/rig/options.json"

    assert Look.rules() == mine
  end

  test "the shared vectors (the client's PlayerLook is held to the same)" do
    %{"cases" => cases} =
      File.read!(Path.join(@client, "tests/world_fixtures/look_vectors.json")) |> Jason.decode!()

    size = map_size(Look.defaults())

    for c <- cases do
      got = Look.clean(c["look"], Map.get(c, "unlocks", []), c["locked"])

      for {k, want} <- c["want"] do
        assert got[k] == want, "#{c["name"]}: #{k} is #{inspect(got[k])}, want #{inspect(want)}"
      end

      for k <- Map.get(c, "absent", []),
          do: refute(Map.has_key?(got, k), "#{c["name"]}: #{k} kept")

      assert map_size(got) == size, "#{c["name"]}: every field, and only those"
    end
  end

  test "cleaning a clean look changes nothing" do
    once = Look.clean(%{"kind" => "robot", "height" => 2, "skin" => "#ABCDEF", "beard" => "x"})
    assert Look.clean(once) == once
  end

  defp seed_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "lk-#{System.unique_integer([:positive])}",
        name: "Look",
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => %{}, "profiles" => %{"2d" => %{}}}
      })

    world_id
  end

  defp join_world(world_id, token) do
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, _, socket} = subscribe_and_join(socket, "world:" <> world_id, %{})
    {:ok, account} = Accounts.resolve_token(token)
    {socket, account.user_id}
  end

  test "stored cleaned, read back, and owned unlocks are kept" do
    {:ok, account} = Accounts.resolve_token("lk-store")
    uid = account.user_id
    assert Look.get(uid) == Look.clean(%{})

    {:ok, kept} =
      Look.put(uid, %{"kind" => "alien", "height" => 5, "top_color" => "#ABCDEF", "crown" => 1})

    assert kept["kind"] == "alien" and kept["height"] == 1.3 and kept["top_color"] == "#abcdef"
    refute Map.has_key?(kept, "crown")
    assert Look.get(uid) == kept

    assert Look.unlocks(uid) == []
    :ok = Look.unlock(uid, "kind:dino")
    :ok = Look.unlock(uid, "kind:dino")
    assert Look.unlocks(uid) == ["kind:dino"]
  end

  test "joining sends our look; set_look cleans it, answers and shows it to others" do
    w = seed_world()
    token = "lk-join"
    {socket, uid} = join_world(w, token)
    assert_push("load", %{look: look})
    assert look == Look.defaults()

    push(socket, "set_look", %{
      "look" => %{"kind" => "dino", "tail" => "dino", "skin" => "#7FB069", "hair" => "wig"}
    })

    assert_push("look", %{look: kept})
    assert kept["kind"] == "dino" and kept["skin"] == "#7fb069" and kept["hair"] == "bob"
    assert Look.get(uid) == kept

    # The identity we send can't claim another look: the server puts its own in.
    push(socket, "identity", %{
      "look" => %{"kind" => "robot"},
      "companion_form" => %{"species" => "fox"},
      "companion_mood" => [0.4, 3, -0.2]
    })

    wait = fn wait, n ->
      meta = Presence.list("world:" <> w)[uid].metas |> hd()

      cond do
        get_in(meta, [:identity, "companion_form"]) == %{"species" => "fox"} -> meta
        n == 0 -> flunk("identity never landed")
        true -> Process.sleep(10) && wait.(wait, n - 1)
      end
    end

    meta = wait.(wait, 50)
    assert meta.identity["look"] == kept
    # The companion's mood is passed on, each number kept within -1..1.
    assert meta.identity["companion_mood"] == [0.4, 1, -0.2]

    # A fresh join reads the stored look.
    Process.unlink(socket.channel_pid)
    leave(socket)
    {_again, ^uid} = join_world(w, token)
    assert_push("load", %{look: ^kept})
  end
end
