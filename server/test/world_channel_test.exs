defmodule Server.WorldChannelTest do
  @moduledoc """
  The per-world channel (`"world:" <> world_id`): spec delivery on join (version-aware), welcome +
  load, save persistence, and — the multi-world point — that Presence and the state relay are scoped
  per world. async: false + shared sandbox so channel processes can hit Postgres. Each test seeds its
  own world(s) with unique ids, so the on-demand `Server.World` processes are fresh.
  """
  use Server.ChannelCase, async: false
  alias Server.{Saves, UserSocket, Worlds}

  defp seed_world(version \\ 1) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "w-#{System.unique_integer([:positive])}",
        name: "W",
        display_types: ["2d"],
        version: version,
        spec: %{"core" => %{"hello" => true}, "profiles" => %{"2d" => %{}}}
      })

    world_id
  end

  # A world whose spec carries the salamander hunt, so reward claims in it are honoured.
  defp seed_hunt_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "hunt-#{System.unique_integer([:positive])}",
        name: "Riverbank",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{"goal" => %{"type" => "find_salamanders", "count" => 10}},
          "profiles" => %{"2d" => %{}}
        }
      })

    world_id
  end

  defp join_world(token, world_id, params \\ %{}) do
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, _reply, socket} = subscribe_and_join(socket, "world:" <> world_id, params)
    socket
  end

  describe "list_worlds" do
    test "returns the directory with live player counts, excluding the world we ask from" do
      t = "dir#{System.unique_integer([:positive])}"
      here = seed_world()
      busy = Ecto.UUID.generate()

      {:ok, _} =
        Worlds.upsert(%{
          world_id: busy,
          name: "Busy #{t}",
          blurb: "lively",
          tags: [t],
          display_types: ["2d"],
          version: 1,
          spec: %{"core" => %{}, "profiles" => %{"2d" => %{}}}
        })

      # Someone is already in the busy world, so it reports one player.
      _friend = join_world("u-dir-friend", busy)
      socket = join_world("u-dir", here)

      push(socket, "list_worlds", %{"q" => t, "req" => 7})
      assert_push "world_list", %{req: 7, offset: 0, more: false, worlds: [card]}
      assert card.world_id == busy
      assert card.name == "Busy #{t}"
      assert card.players == 1
      refute Map.has_key?(card, :spec)

      # The world we're standing in never lists itself.
      push(socket, "list_worlds", %{"q" => "", "req" => 8, "limit" => 100})
      assert_push "world_list", %{req: 8, worlds: worlds}
      refute Enum.any?(worlds, &(&1.world_id == here))
    end
  end

  describe "join" do
    test "joining an unknown world is rejected" do
      {:ok, socket} = connect(UserSocket, %{"token" => "u-unknown"})
      assert {:error, %{reason: "unknown_world"}} =
               subscribe_and_join(socket, "world:" <> Ecto.UUID.generate(), %{})
    end

    test "joining a known world delivers the spec, welcome (id == user_id), and load" do
      w = seed_world(3)
      socket = join_world("u-join", w)

      assert_push "world_spec", %{world_id: ^w, version: 3, spec: spec}
      assert spec == %{"core" => %{"hello" => true}, "profiles" => %{"2d" => %{}}}
      assert_push "welcome", %{id: id}
      assert id == socket.assigns.user_id
      assert_push "load", %{companion: nil} = load
      refute Map.has_key?(load, :appearance)
    end

    test "a matching known etag skips the spec body" do
      w = seed_world(3)
      etag = Worlds.etag(Worlds.get(w))
      _socket = join_world("u-cached", w, %{"known_etag" => etag})

      assert_push "world_spec_unchanged", %{world_id: ^w, version: 3, etag: ^etag}
      refute_push "world_spec", %{}
    end

    test "a stale known etag re-ships the full spec" do
      w = seed_world(3)
      _socket = join_world("u-stale", w, %{"known_etag" => "deadbeef"})

      assert_push "world_spec", %{world_id: ^w, version: 3, etag: etag}
      assert etag == Worlds.etag(Worlds.get(w))
    end

    test "a returning player's load carries their stored save (per-user, any world)" do
      w = seed_world()
      {:ok, socket} = connect(UserSocket, %{"token" => "u-returning"})
      uid = socket.assigns.user_id
      {:ok, _} = Saves.store(uid, %{"bond" => 0.7})

      {:ok, _reply, _socket} = subscribe_and_join(socket, "world:" <> w, %{})
      assert_push "load", %{companion: %{"bond" => 0.7}}
    end
  end

  describe "save" do
    test "a save frame persists under our user_id" do
      w = seed_world()
      {:ok, socket} = connect(UserSocket, %{"token" => "u-saver"})
      uid = socket.assigns.user_id
      {:ok, _reply, socket} = subscribe_and_join(socket, "world:" <> w, %{})
      assert_push "load", %{}

      push(socket, "save", %{"companion" => %{"bond" => 0.3}})
      _ = :sys.get_state(socket.channel_pid)

      assert Saves.load(uid) == %{companion: %{"bond" => 0.3}}
    end
  end

  describe "presence is per world" do
    test "two players in the SAME world see each other join" do
      w = seed_world()
      _s1 = join_world("same-1", w)
      assert_push "welcome", %{id: _}
      assert_push "load", %{}

      _s2 = join_world("same-2", w)
      assert_push "welcome", %{id: id2}
      assert_push "load", %{}

      assert_push "join", %{id: ^id2}
    end

    test "two players in DIFFERENT worlds never see each other" do
      w1 = seed_world()
      w2 = seed_world()

      _s1 = join_world("diff-1", w1)
      assert_push "welcome", %{id: _}
      _s2 = join_world("diff-2", w2)
      assert_push "welcome", %{id: _}

      # No cross-world join frame is ever delivered.
      refute_push "join", %{}
    end
  end

  describe "wallet" do
    test "joining pushes the economy snapshot: the wallet" do
      w = seed_world()
      _socket = join_world("u-shop", w)

      assert_push "economy", %{currency: "coins", balance: balance} = snap
      # A brand-new account is gifted starting coins on creation.
      assert balance >= 120
      refute Map.has_key?(snap, :colors)
    end
  end

  describe "salamander hunt reward" do
    test "finishing the hunt mints coins by how many were found, crediting the wallet" do
      w = seed_hunt_world()
      socket = join_world("u-hunter", w)
      assert_push "economy", %{balance: start}

      push(socket, "hunt_complete", %{"found" => 10})
      assert_push "hunt_reward", %{found: 10, amount: 10, balance: balance, currency: "coins"}
      assert balance == start + 10
    end

    test "a partial hunt earns the lower tier; fewer than six earns nothing" do
      w = seed_hunt_world()
      socket = join_world("u-hunter-partial", w)
      assert_push "economy", %{balance: start}

      push(socket, "hunt_complete", %{"found" => 7})
      assert_push "hunt_reward", %{found: 7, amount: 2, balance: b7}
      assert b7 == start + 2

      push(socket, "hunt_complete", %{"found" => 5})
      assert_push "hunt_reward", %{found: 5, amount: 0, balance: b5}
      assert b5 == start + 2
    end

    test "the reward can't be claimed from a world without the hunt" do
      w = seed_world()
      socket = join_world("u-nohunt", w)
      assert_push "economy", %{balance: start}

      push(socket, "hunt_complete", %{"found" => 10})
      assert_push "hunt_reward", %{found: 10, amount: 0, balance: balance}
      assert balance == start
    end
  end

  # A world with one flare-able glow-plant and one ordinary prop (the night world's blooms).
  defp seed_flare_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "glow-#{System.unique_integer([:positive])}",
        name: "Glow",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{
            "props" => [
              %{"id" => "bloom_1", "type" => "lumen_bloom", "flare" => true},
              %{"id" => "stone_1", "type" => "moonstone"}
            ]
          },
          "profiles" => %{"2d" => %{}}
        }
      })

    world_id
  end

  describe "glow-plant flare relay" do
    test "touching a flare-able prop lights it for everyone else in the world" do
      w = seed_flare_world()
      s1 = join_world("fl-1", w)
      assert_push "welcome", %{id: _}
      _s2 = join_world("fl-2", w)
      assert_push "welcome", %{id: _}

      push(s1, "flare", %{"prop" => "bloom_1"})
      assert_push "flared", %{prop: "bloom_1"}
    end

    test "a prop the spec doesn't mark flare-able is not relayed" do
      w = seed_flare_world()
      s1 = join_world("fl-3", w)
      assert_push "welcome", %{id: _}
      _s2 = join_world("fl-4", w)
      assert_push "welcome", %{id: _}

      push(s1, "flare", %{"prop" => "stone_1"})
      push(s1, "flare", %{"prop" => "no_such_prop"})
      refute_push "flared", %{}
    end

    test "the toucher isn't echoed their own flare" do
      w = seed_flare_world()
      s1 = join_world("fl-5", w)
      assert_push "welcome", %{id: _}

      push(s1, "flare", %{"prop" => "bloom_1"})
      refute_push "flared", %{}
    end
  end

  # A world that offers gestures while you sit (Dozewood's Hollow Fire).
  defp seed_gesture_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "fire-#{System.unique_integer([:positive])}",
        name: "Fire",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{"hangout" => %{"gestures" => ["wave", "yawn", "hum"]}},
          "profiles" => %{"2d" => %{}}
        }
      })

    world_id
  end

  describe "gesture relay (the Hollow Fire)" do
    test "a gesture the world offers is shown to everyone else, stamped with who made it" do
      w = seed_gesture_world()
      s1 = join_world("ge-1", w)
      assert_push "welcome", %{id: id1}
      _s2 = join_world("ge-2", w)
      assert_push "welcome", %{id: _}

      push(s1, "gesture", %{"kind" => "wave"})
      assert_push "gestured", %{by: ^id1, kind: "wave"}
    end

    test "a gesture the world doesn't offer, or a second one straight away, is not relayed" do
      w = seed_gesture_world()
      s1 = join_world("ge-3", w)
      assert_push "welcome", %{id: _}
      _s2 = join_world("ge-4", w)
      assert_push "welcome", %{id: _}

      push(s1, "gesture", %{"kind" => "dance"})
      push(s1, "gesture", %{"nope" => 1})
      refute_push "gestured", %{}
      push(s1, "gesture", %{"kind" => "hum"})
      assert_push "gestured", %{kind: "hum"}
      push(s1, "gesture", %{"kind" => "yawn"})
      refute_push "gestured", %{kind: "yawn"}
    end
  end

  # A world with Dozewood's Nightly Dream: four rotating landmarks, a gift of 3 coins each, once a day.
  defp seed_dream_world do
    world_id = Ecto.UUID.generate()
    keys = ["three_stones", "lantern_log", "toadstool_ring", "sleeper_stone"]
    rot = Enum.with_index(keys, fn k, i -> %{"key" => k, "position" => [i * 1000, 0]} end)

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "dream-#{System.unique_integer([:positive])}",
        name: "Dream",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{
            "secret" => %{
              "id" => "dream_lantern",
              "position" => [0, -5000],
              "radius" => 120,
              "reveal" => %{
                "type" => "dream",
                "landmark" => "crooked_arch",
                "spots" => [[0, 0], [1, 1], [2, 2], [3, 3]],
                "daily" => %{"rotating" => rot, "reward" => %{"coins" => 3}, "claim_radius" => 150}
              }
            }
          },
          "profiles" => %{"2d" => %{}}
        }
      })

    {world_id, keys}
  end

  describe "dream gifts (Dozewood's Nightly Dream)" do
    test "a gift from one of today's dreams pays once, and only standing at it" do
      {w, keys} = seed_dream_world()
      s = join_world("dg-1", w)
      assert_push "welcome", %{id: _}
      todays = Server.DreamAlmanac.today(Server.DreamAlmanac.today(), 4, "crooked_arch", keys) |> Enum.drop(1)
      [key | _] = todays
      i = Enum.find_index(keys, &(&1 == key))

      push(s, "dream_gift", %{"key" => key})
      assert_push "dream_gift_refused", %{reason: "away"}

      push(s, "state", %{"p" => [i * 1000, 20], "pf" => [0, 1], "c" => [i * 1000 + 20, 20], "cl" => [0, 1]})
      push(s, "dream_gift", %{"key" => key})
      assert_push "dream_gift_ok", %{key: ^key, amount: 3}
      push(s, "dream_gift", %{"key" => key})
      assert_push "dream_gift_refused", %{reason: "given"}

      resting = Enum.find(keys, &(&1 not in todays))
      push(s, "dream_gift", %{"key" => resting})
      assert_push "dream_gift_refused", %{reason: "not_today"}
      push(s, "dream_gift", %{"key" => "crooked_arch"})
      assert_push "dream_gift_refused", %{reason: "no_dream"}
    end
  end

  # A world with two hanging lamps (Dozewood's Lamp Round), and a hammock that isn't one.
  defp seed_lamp_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "lamps-#{System.unique_integer([:positive])}",
        name: "Lamps",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{
            "hangout" => %{"lamps" => %{"type" => "dz_hanging_lamp"}},
            "props" => [
              %{"id" => "lamp_a", "type" => "dz_hanging_lamp", "position" => [100, 0]},
              %{"id" => "lamp_b", "type" => "dz_hanging_lamp", "position" => [900, 0]},
              %{"id" => "hammock", "type" => "dz_hammock", "position" => [0, 0]}
            ]
          },
          "profiles" => %{"2d" => %{}}
        }
      })

    world_id
  end

  describe "the lamp round (Dozewood)" do
    setup do
      Server.Lamps.reset()
      :ok
    end

    test "a touch lights a lamp for everyone, and a newcomer is told it's warm" do
      w = seed_lamp_world()
      s1 = join_world("lamp-1", w)
      assert_push "welcome", %{id: _}
      assert_push "lamps", %{lit: [], warm_ms: 600_000}

      push(s1, "state", %{"p" => [110, 10], "pf" => [0, 1], "c" => [130, 10], "cl" => [0, 1]})
      push(s1, "light_lamp", %{"id" => "lamp_a"})
      assert_push "lamp_lit", %{id: "lamp_a", left_ms: 600_000}
      assert Server.Lamps.warm?(w, "lamp_a")

      _s2 = join_world("lamp-2", w)
      assert_push "lamps", %{lit: [%{id: "lamp_a", left_ms: left}]}
      assert left > 0 and left <= 600_000
    end

    test "only a lamp of this world, standing near it, and not too fast" do
      w = seed_lamp_world()
      s = join_world("lamp-3", w)
      assert_push "welcome", %{id: _}

      push(s, "light_lamp", %{"id" => "lamp_a"})
      assert_push "lamp_refused", %{id: "lamp_a", reason: "too_far"}

      # 40 px from lamp_a (within its 80 px reach), far from lamp_b, beside the hammock
      push(s, "state", %{"p" => [40, 0], "pf" => [0, 1], "c" => [60, 0], "cl" => [0, 1]})
      push(s, "light_lamp", %{"id" => "hammock"})
      assert_push "lamp_refused", %{reason: "no_lamp"}
      push(s, "light_lamp", %{"id" => "lamp_b"})
      assert_push "lamp_refused", %{reason: "too_far"}

      push(s, "light_lamp", %{"id" => "lamp_a"})
      assert_push "lamp_lit", %{id: "lamp_a"}
      push(s, "light_lamp", %{"id" => "lamp_a"})
      assert_push "lamp_refused", %{reason: "too_soon"}
      refute Server.Lamps.warm?(w, "lamp_b")
    end

    test "a world without lamps says nothing about them" do
      {w, _keys} = seed_dream_world()
      _s = join_world("lamp-4", w)
      assert_push "welcome", %{id: _}
      refute_push "lamps", %{}
    end
  end

  # A world with Dozewood's kettle (drowse-tea) and two herbs lying about.
  defp seed_tea_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "tea-#{System.unique_integer([:positive])}",
        name: "Tea",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{
            "hangout" => %{"tea" => %{"kettle" => [0, 0], "herbs" => 2}},
            "pickups" => [
              %{"id" => "herb_a", "kind" => "moss_mint", "position" => [500, 0]},
              %{"id" => "herb_b", "kind" => "sleepbud", "position" => [520, 0]}
            ]
          },
          "profiles" => %{"2d" => %{}}
        }
      })

    world_id
  end

  defp tea_user(token) do
    {:ok, account} = Server.Accounts.resolve_token(token)
    account.user_id
  end

  describe "drowse-tea (Dozewood)" do
    setup do
      Server.Fishing.seed_definitions()
      Server.Harvest.seed_definitions()
      Server.Tea.seed_definitions()
      Server.Harvest.reset()
      :ok
    end

    test "gather two herbs, brew at the kettle, sip: each a ledgered move" do
      w = seed_tea_world()
      s = join_world("tea-1", w)
      uid = tea_user("tea-1")
      assert_push "welcome", %{id: _}

      push(s, "state", %{"p" => [505, 0], "pf" => [0, 1], "c" => [520, 10], "cl" => [0, 1]})
      push(s, "gather", %{"id" => "herb_a"})
      assert_push "harvested", %{id: "herb_a"}
      assert_push "harvest_got", %{key: "moss_mint", name: "Moss-mint", total: 1}
      push(s, "gather", %{"id" => "herb_b"})
      assert_push "harvested", %{id: "herb_b"}
      assert Server.Economy.owned_quantity(uid, 246) == 1
      assert Server.Economy.owned_quantity(uid, 247) == 1

      push(s, "brew_tea", %{})
      assert_push "tea_refused", %{act: "brew", reason: "away"}

      push(s, "state", %{"p" => [20, 30], "pf" => [0, 1], "c" => [40, 30], "cl" => [0, 1]})
      push(s, "brew_tea", %{})
      assert_push "tea_brewed", %{cups: 1, used: used}
      assert length(used) == 2
      # (the join pushed an empty "hotbar" earlier, so read the bar itself)
      assert 248 in Server.Hotbar.slots(uid)
      assert Server.Economy.owned_quantity(uid, 246) == 0
      assert Server.Economy.owned_quantity(uid, 248) == 1

      push(s, "brew_tea", %{})
      assert_push "tea_refused", %{act: "brew", reason: reason}
      assert reason in ["too_soon", "not_enough"]

      push(s, "sip_tea", %{})
      assert_push "tea_sipped", %{left: 0}
      refute 248 in Server.Hotbar.slots(uid)
      assert Server.Economy.owned_quantity(uid, 248) == 0
    end

    test "a sip is seen by everyone else; with no cup it's refused" do
      w = seed_tea_world()
      s1 = join_world("tea-2", w)
      assert_push "welcome", %{id: id1}
      _s2 = join_world("tea-3", w)
      assert_push "welcome", %{id: _}

      push(s1, "sip_tea", %{})
      assert_push "tea_refused", %{act: "sip", reason: "not_enough"}

      {:ok, _} = Server.Economy.grant_stack(id1, Server.Tea.cup_id(), 2)
      push(s1, "sip_tea", %{})
      assert_push "tea_sipped", %{left: 1}
      assert_push "sipped", %{by: ^id1}
      push(s1, "sip_tea", %{})
      assert_push "tea_refused", %{act: "sip", reason: "too_soon"}
    end

    test "pour a cup for someone standing near: it's theirs, and they're told" do
      w = seed_tea_world()
      s1 = join_world("tea-4", w)
      a = tea_user("tea-4")
      s2 = join_world("tea-5", w)
      b = tea_user("tea-5")
      {:ok, _} = Server.Economy.grant_stack(a, Server.Tea.cup_id(), 1)

      push(s1, "give_tea", %{"to" => a})
      assert_push "tea_refused", %{act: "give", reason: "self"}
      push(s1, "give_tea", %{"to" => Ecto.UUID.generate()})
      assert_push "tea_refused", %{act: "give", reason: "not_here"}

      push(s1, "state", %{"p" => [0, 0], "pf" => [0, 1], "c" => [20, 0], "cl" => [0, 1]})
      push(s2, "state", %{"p" => [900, 0], "pf" => [0, 1], "c" => [920, 0], "cl" => [0, 1]})
      Process.sleep(50)
      push(s1, "give_tea", %{"to" => b})
      assert_push "tea_refused", %{act: "give", reason: "away"}

      push(s2, "state", %{"p" => [60, 0], "pf" => [0, 1], "c" => [80, 0], "cl" => [0, 1]})
      Process.sleep(50)
      push(s1, "give_tea", %{"to" => b})
      assert_push "tea_given", %{to: ^b, left: 0}
      assert_push "tea_poured", %{from: ^a}
      assert Server.Economy.owned_quantity(a, 248) == 0
      assert Server.Economy.owned_quantity(b, 248) == 1
      assert 248 in Server.Hotbar.slots(b)
    end

    test "a world without a kettle can't brew" do
      w = seed_world()
      s = join_world("tea-6", w)
      assert_push "welcome", %{id: _}
      push(s, "brew_tea", %{})
      assert_push "tea_refused", %{act: "brew", reason: "no_kettle"}
    end
  end

  # A world with Dozewood's Night Garden: three spots, a seed takes two herbs.
  defp seed_garden_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "garden-#{System.unique_integer([:positive])}",
        name: "Garden",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{
            "hangout" => %{
              "garden" => %{"spots" => [[0, 0], [14, 0], [28, 0]], "herbs" => 2, "kinds" => ["moonbell", "starcup"]}
            }
          },
          "profiles" => %{"2d" => %{}}
        }
      })

    world_id
  end

  describe "the night garden (Dozewood)" do
    setup do
      Server.Tea.seed_definitions()
      Server.GardenBed.reset()
      :ok
    end

    test "plant a seed with two herbs: everyone sees it, it's tagged, and a newcomer is told" do
      w = seed_garden_world()
      s1 = join_world("garden-1", w)
      assert_push "welcome", %{id: id1}
      assert_push "garden", %{full: true, plots: [], grow_ms: 3_600_000}
      {:ok, _} = Server.Economy.grant_stack(id1, 246, 1)
      {:ok, _} = Server.Economy.grant_stack(id1, 247, 2)

      push(s1, "state", %{"p" => [14, 20], "pf" => [0, 1], "c" => [30, 20], "cl" => [0, 1]})
      push(s1, "plant_seed", %{"spot" => 1})
      assert_push "garden", %{full: false, plots: [%{spot: 1, by: ^id1, name: name, kind: kind, at: at}]}
      assert is_binary(name) and name != ""
      assert kind in ["moonbell", "starcup"]
      assert is_integer(at)
      assert_push "inventory", %{}
      # two herbs, one at a time from the biggest stack (ties to the lower id): 247 (2), then 246 (1) over 247 (1)
      assert Server.Economy.owned_quantity(id1, 247) == 1
      assert Server.Economy.owned_quantity(id1, 246) == 0

      _s2 = join_world("garden-2", w)
      assert_push "garden", %{full: true, plots: [%{spot: 1, by: ^id1, name: ^name}]}

      # it survives the cache being forgotten (a restart): it's in the table
      Server.GardenBed.reset()
      assert [%{spot: 1, name: ^name}] = Server.GardenBed.snapshot(w)
    end

    test "refused: no herbs, too far, a taken spot, twice in a day, too fast" do
      w = seed_garden_world()
      s1 = join_world("garden-3", w)
      assert_push "welcome", %{id: a}
      s2 = join_world("garden-4", w)
      assert_push "welcome", %{id: b}

      push(s1, "plant_seed", %{"spot" => 0})
      assert_push "garden_refused", %{spot: 0, reason: "away"}

      push(s1, "state", %{"p" => [0, 10], "pf" => [0, 1], "c" => [20, 10], "cl" => [0, 1]})
      Process.sleep(1_050)
      push(s1, "plant_seed", %{"spot" => 0})
      assert_push "garden_refused", %{spot: 0, reason: "not_enough"}
      push(s1, "plant_seed", %{"spot" => 9})
      assert_push "garden_refused", %{reason: reason}
      assert reason in ["too_soon", "no_spot"]

      {:ok, _} = Server.Economy.grant_stack(a, 245, 4)
      {:ok, _} = Server.Economy.grant_stack(b, 245, 2)
      Process.sleep(1_050)
      push(s1, "plant_seed", %{"spot" => 0})
      assert_push "garden", %{full: false, plots: [%{spot: 0, by: ^a}]}
      Process.sleep(1_050)
      push(s1, "plant_seed", %{"spot" => 2})
      assert_push "garden_refused", %{spot: 2, reason: "today"}
      assert Server.Economy.owned_quantity(a, 245) == 2

      push(s2, "state", %{"p" => [0, 10], "pf" => [0, 1], "c" => [20, 10], "cl" => [0, 1]})
      Process.sleep(50)
      push(s2, "plant_seed", %{"spot" => 0})
      assert_push "garden_refused", %{spot: 0, reason: "taken"}
      assert Server.Economy.owned_quantity(b, 245) == 2
    end

    test "a world without a garden says nothing about one, and can't be planted" do
      w = seed_world()
      s = join_world("garden-5", w)
      assert_push "welcome", %{id: _}
      refute_push "garden", %{}
      push(s, "plant_seed", %{"spot" => 0})
      assert_push "garden_refused", %{reason: "no_garden"}
    end
  end

  # A world with three nooks in a row, 200 px apart (Dozewood's "Your Nook", issue #186).
  defp seed_nook_world(activities \\ nil) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "nooks-#{System.unique_integer([:positive])}",
        name: "Nooks",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{
            "hangout" => %{
              "nooks" => %{
                "nooks" => [%{"at" => [0, 0]}, %{"at" => [200, 0]}, %{"at" => [400, 0]}],
                "slots" => [
                  %{"key" => "cushion", "choices" => [%{"key" => "moss"}, %{"key" => "lilac"}, %{"key" => "none"}], "default" => "moss"},
                  %{"key" => "rest", "choices" => [%{"key" => "none"}, %{"key" => "hammock"}, %{"key" => "bench"}], "default" => "none"},
                  %{"key" => "shelf", "choices" => [%{"key" => "none"}, %{"key" => "shelf"}], "default" => "none"}
                ]
              }
              |> then(&if(activities, do: Map.put(&1, "activities", activities), else: &1))
            }
          },
          "profiles" => %{"2d" => %{}}
        }
      })

    world_id
  end

  defp stand(socket, [x, y]),
    do: push(socket, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 20, y], "cl" => [0, 1]})

  describe "nooks (Dozewood)" do
    setup do
      Server.NookWood.reset()
      :ok
    end

    test "claim a free nook: everyone sees it, at its defaults, with the owner's name; a newcomer is told" do
      w = seed_nook_world()
      s1 = join_world("nook-1", w)
      assert_push "welcome", %{id: id1}
      assert_push "nooks", %{full: true, nooks: []}

      stand(s1, [10, 5])
      Process.sleep(50)
      push(s1, "nook_claim", %{"nook" => 0})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0, by: ^id1, name: name, arrangement: arr, claimed: true}], freed: []}
      assert is_binary(name) and name != ""
      assert arr == %{"cushion" => "moss", "rest" => "none", "shelf" => "none"}

      _s2 = join_world("nook-2", w)
      assert_push "nooks", %{full: true, nooks: [%{nook: 0, by: ^id1, name: ^name}]}

      # it survives the memory being forgotten (a restart): it's in the table (with a fresh grace)
      Server.NookWood.reset()
      assert [%{nook: 0, by: ^id1}] = Server.NookWood.snapshot(w)
    end

    test "arrange it from the authored list; everyone sees the change" do
      w = seed_nook_world()
      s1 = join_world("nook-3", w)
      assert_push "welcome", %{id: id1}
      stand(s1, [0, 0])
      Process.sleep(50)
      push(s1, "nook_claim", %{"nook" => 0})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0}]}

      push(s1, "nook_arrange", %{"nook" => 0, "arrangement" => %{"rest" => "hammock", "cushion" => "lilac"}})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0, by: ^id1, arrangement: %{"rest" => "hammock", "cushion" => "lilac", "shelf" => "none"}}]}

      Process.sleep(300)
      push(s1, "nook_arrange", %{"nook" => 0, "arrangement" => %{"rest" => "throne"}})
      assert_push "nook_refused", %{nook: 0, reason: "bad"}

      # a shelf with nothing found yet: a plain curio (no shelf find)
      Process.sleep(300)
      push(s1, "nook_arrange", %{"nook" => 0, "arrangement" => %{"shelf" => "shelf"}})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0, shelf: nil, arrangement: %{"shelf" => "shelf", "rest" => "hammock"}}]}
    end

    test "one each: claiming another lets the old one go, and everyone is told it's free" do
      w = seed_nook_world()
      s1 = join_world("nook-4", w)
      assert_push "welcome", %{id: id1}
      stand(s1, [0, 0])
      Process.sleep(50)
      push(s1, "nook_claim", %{"nook" => 0})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0}]}

      stand(s1, [200, 0])
      Process.sleep(1_050)
      push(s1, "nook_claim", %{"nook" => 1})
      assert_push "nooks", %{full: false, nooks: [%{nook: 1, by: ^id1}], freed: [0]}
      assert [%{nook: 1}] = Server.NookWood.snapshot(w)
    end

    test "refused: away, someone else's, too fast, not yours to arrange, your own already" do
      w = seed_nook_world()
      s1 = join_world("nook-5", w)
      assert_push "welcome", %{id: _a}
      s2 = join_world("nook-6", w)
      assert_push "welcome", %{id: _b}

      push(s1, "nook_claim", %{"nook" => 2})
      assert_push "nook_refused", %{nook: 2, reason: "away"}

      stand(s1, [0, 0])
      Process.sleep(1_050)
      push(s1, "nook_claim", %{"nook" => 0})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0}]}
      push(s1, "nook_claim", %{"nook" => 0})
      assert_push "nook_refused", %{nook: 0, reason: reason}
      assert reason in ["too_soon", "yours"]
      Process.sleep(1_050)
      push(s1, "nook_claim", %{"nook" => 0})
      assert_push "nook_refused", %{nook: 0, reason: "yours"}

      stand(s2, [5, 0])
      Process.sleep(50)
      push(s2, "nook_claim", %{"nook" => 0})
      assert_push "nook_refused", %{nook: 0, reason: "taken"}
      push(s2, "nook_arrange", %{"nook" => 0, "arrangement" => %{"cushion" => "none"}})
      assert_push "nook_refused", %{nook: 0, reason: "not_yours"}
      push(s2, "nook_claim", %{"nook" => 7})
      assert_push "nook_refused", %{reason: r2}
      assert r2 in ["too_soon", "no_nook"]
    end

    test "it stays yours while you're here, and 3 minutes after you leave; coming back keeps it" do
      Application.put_env(:server, Server.Nooks, grace_ms: 300)
      on_exit(fn -> Application.put_env(:server, Server.Nooks, grace_ms: 180_000) end)
      w = seed_nook_world()
      s1 = join_world("nook-7", w)
      assert_push "welcome", %{id: id1}
      assert_push "nooks", %{full: true, nooks: []}
      stand(s1, [0, 0])
      Process.sleep(50)
      push(s1, "nook_claim", %{"nook" => 0})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0}]}
      s2 = join_world("nook-8", w)
      assert_push "welcome", %{id: _}

      # stepping out and back in within the grace: still ours
      Process.unlink(s1.channel_pid)
      leave(s1)
      Process.sleep(100)
      assert [%{nook: 0, by: ^id1}] = Server.NookWood.snapshot(w)
      s1b = join_world("nook-7", w)
      assert_push "nooks", %{full: true, nooks: [%{nook: 0, by: ^id1}]}
      Process.sleep(500)
      assert [%{nook: 0}] = Server.NookWood.snapshot(w)

      # gone for good: freed once the grace is over, and everyone still here is told
      Process.unlink(s1b.channel_pid)
      leave(s1b)
      Process.sleep(100)
      assert [%{nook: 0}] = Server.NookWood.snapshot(w)
      Process.sleep(400)
      assert Server.NookWood.snapshot(w) == []
      assert_push "nooks", %{full: false, nooks: [], freed: [0]}
      _ = s2
    end

    test "two sessions (a newer device taking over overlaps the old one a moment): let go only when the last leaves" do
      Application.put_env(:server, Server.Nooks, grace_ms: 200)
      on_exit(fn -> Application.put_env(:server, Server.Nooks, grace_ms: 180_000) end)
      w = seed_nook_world()
      s1 = join_world("nook-10", w)
      assert_push "welcome", %{id: id1}
      stand(s1, [0, 0])
      Process.sleep(50)
      push(s1, "nook_claim", %{"nook" => 0})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0, by: ^id1}]}

      # a second session of the same player in this world (NookWood watches whichever process visits)
      test_pid = self()

      other =
        spawn(fn ->
          Server.NookWood.visit(w, id1, "")
          send(test_pid, :visited)
          receive do: (:stop -> :ok)
        end)

      assert_receive :visited
      Process.unlink(s1.channel_pid)
      leave(s1)
      Process.sleep(400)
      Server.NookWood.sweep()
      assert [%{nook: 0}] = Server.NookWood.snapshot(w)

      send(other, :stop)
      Process.sleep(400)
      Server.NookWood.sweep()
      assert Server.NookWood.snapshot(w) == []
    end

    test "let it go: freed at once for everyone, and the next nook you make yours is laid out as you had it" do
      w = seed_nook_world()
      s1 = join_world("nook-11", w)
      assert_push "welcome", %{id: id1}
      stand(s1, [0, 0])
      Process.sleep(50)
      push(s1, "nook_claim", %{"nook" => 0})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0}]}
      push(s1, "nook_arrange", %{"nook" => 0, "arrangement" => %{"rest" => "hammock", "cushion" => "lilac"}})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0, arrangement: %{"rest" => "hammock"}}]}

      push(s1, "nook_release", %{})
      assert_push "nooks", %{full: false, nooks: [], freed: [0]}
      assert Server.NookWood.snapshot(w) == []
      Process.sleep(300)
      push(s1, "nook_release", %{})
      assert_push "nook_refused", %{nook: -1, reason: "none"}

      stand(s1, [200, 0])
      Process.sleep(1_050)
      push(s1, "nook_claim", %{"nook" => 1})
      assert_push "nooks", %{full: false, nooks: [%{nook: 1, by: ^id1, arrangement: %{"rest" => "hammock", "cushion" => "lilac"}}]}
    end

    test "a world without nooks says nothing about them, and can't be claimed" do
      w = seed_world()
      s = join_world("nook-9", w)
      assert_push "welcome", %{id: _}
      refute_push "nooks", %{}
      push(s, "nook_claim", %{"nook" => 0})
      assert_push "nook_refused", %{reason: "no_nooks"}
    end

    test "nook activities: knit something, sitting in your nook, and put it on show" do
      w = seed_nook_world(%{
        "knit" => %{"seconds" => 1, "pieces" => [%{"key" => "scarf"}], "colors" => [%{"key" => "moss"}]},
        "whittle" => %{"seconds" => 600, "subjects" => [%{"key" => "fox"}]},
        "show" => %{"spots" => 2}
      })

      s1 = join_world("nook-craft-1", w)
      assert_push "welcome", %{id: id1}
      assert_push "nook_work", %{made: %{}, wip: %{}, on: nil}

      # no nook yet
      stand(s1, [0, 0])
      Process.sleep(50)
      push(s1, "nook_work", %{"act" => "start", "key" => "knit:scarf:moss"})
      assert_push "nook_work_refused", %{reason: "no_nook"}

      Process.sleep(300)
      push(s1, "nook_claim", %{"nook" => 0})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0, by: ^id1, show: []}]}

      Process.sleep(300)
      push(s1, "nook_work", %{"act" => "start", "key" => "knit:throne:gold"})
      assert_push "nook_work_refused", %{reason: "bad"}

      Process.sleep(300)
      push(s1, "nook_work", %{"act" => "start", "key" => "knit:scarf:moss"})
      assert_push "nook_work", %{on: "knit:scarf:moss", need_ms: 1000}

      Process.sleep(300)
      push(s1, "nook_work", %{"act" => "finish", "key" => "knit:scarf:moss"})
      # finished: it's put out by the door by itself, for everyone to see
      assert_push "nooks", %{full: false, nooks: [%{nook: 0, show: ["knit:scarf:moss"]}]}

      assert_push "nook_work", %{
        made_key: "knit:scarf:moss",
        put_out: "knit:scarf:moss",
        made: %{"knit:scarf:moss" => 1},
        on: nil
      }

      # another just the same: made, but one is out already
      Process.sleep(300)
      push(s1, "nook_work", %{"act" => "start", "key" => "knit:scarf:moss"})
      assert_push "nook_work", %{on: "knit:scarf:moss"}
      Process.sleep(300)
      push(s1, "nook_work", %{"act" => "finish", "key" => "knit:scarf:moss"})
      assert_push "nook_work", %{made: %{"knit:scarf:moss" => 2}, put_out: nil}

      # a long one: too soon to finish, and it says how long is left
      Process.sleep(300)
      push(s1, "nook_work", %{"act" => "start", "key" => "whittle:fox"})
      assert_push "nook_work", %{on: "whittle:fox"}
      Process.sleep(300)
      push(s1, "nook_work", %{"act" => "finish", "key" => "whittle:fox"})
      assert_push "nook_work_refused", %{reason: "not_yet", left_ms: left}
      assert left > 590_000
      push(s1, "nook_work", %{"act" => "stop"})
      assert_push "nook_work", %{on: nil, wip: %{"whittle:fox" => done}}
      assert done > 0

      # on show: only what we've made; everyone sees it
      Process.sleep(300)
      push(s1, "nook_show", %{"show" => []})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0, show: []}]}
      Process.sleep(300)
      push(s1, "nook_show", %{"show" => ["whittle:fox"]})
      assert_push "nook_refused", %{reason: "bad"}
      Process.sleep(300)
      push(s1, "nook_show", %{"show" => ["knit:scarf:moss"]})
      assert_push "nooks", %{full: false, nooks: [%{nook: 0, show: ["knit:scarf:moss"]}]}

      # away from the nook: no knitting
      stand(s1, [200, 0])
      Process.sleep(350)
      push(s1, "nook_work", %{"act" => "start", "key" => "knit:scarf:moss"})
      assert_push "nook_work_refused", %{reason: "away"}

      # a newcomer is told what we have on show; we're told what we've made when we come back
      _s2 = join_world("nook-craft-2", w)
      assert_push "nooks", %{full: true, nooks: [%{nook: 0, show: ["knit:scarf:moss"]}]}
    end

    test "a light the companion carries rides your identity, checked" do
      w = seed_nook_world()
      a = join_world("carry-a", w)
      assert_push "welcome", %{id: _}
      b = join_world("carry-b", w)
      assert_push "welcome", %{id: _}

      push(b, "identity", %{"appearance" => %{}, "carry" => "ember"})
      assert_push "identity", %{"carry" => "ember"}
      push(b, "identity", %{"appearance" => %{}, "carry" => "flame"})
      assert_push "identity", %{"carry" => "flame"}

      # anything else is dropped, and the identity still goes out without it
      push(b, "identity", %{"appearance" => %{}, "carry" => "torch"})
      assert_push "identity", payload
      refute Map.has_key?(payload, "carry")
      _ = a
    end

    test "a companion perched on a chair or table rides your identity, checked" do
      w = seed_nook_world()
      a = join_world("perch-a", w)
      assert_push "welcome", %{id: _}
      b = join_world("perch-b", w)
      assert_push "welcome", %{id: _}

      push(b, "identity", %{"appearance" => %{}, "perch" => 22})
      assert_push "identity", %{"perch" => 22}
      push(b, "identity", %{"appearance" => %{}, "perch" => 9.6})
      assert_push "identity", %{"perch" => 10}

      # too high, below the floor or not a number: dropped, and the identity still goes out without it
      for bad <- [200, -1, "high"] do
        push(b, "identity", %{"appearance" => %{}, "perch" => bad})
        assert_push "identity", payload
        refute Map.has_key?(payload, "perch")
      end

      _ = a
    end

    test "nook activities: what you're doing in your nook rides your identity, checked" do
      w = seed_nook_world()
      a = join_world("nook-act-a", w)
      assert_push "welcome", %{id: _}
      b = join_world("nook-act-b", w)
      assert_push "welcome", %{id: _}

      push(b, "identity", %{"appearance" => %{}, "activity" => "read:lamp_round"})
      assert_push "identity", %{"activity" => "read:lamp_round"}

      # junk is dropped, and the identity still goes out without it
      push(b, "identity", %{"appearance" => %{}, "activity" => "dance:<b>"})
      assert_push "identity", payload
      refute Map.has_key?(payload, "activity")
      _ = a
    end
  end

  # A world with twelve moon-flowers in a row (100 px apart) and a small garden (Dozewood's Deep Night, issue #189).
  defp seed_moon_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "moon-#{System.unique_integer([:positive])}",
        name: "Moon",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{
            "hangout" => %{
              "garden" => %{"spots" => [[0, 400], [14, 400]], "herbs" => 2, "kinds" => ["moonbell"]},
              "moon_flowers" => %{
                "per_day" => 4,
                "reach" => 60,
                "kinds" => for(i <- 0..11, do: %{"key" => "f#{i}", "at" => [i * 100, 0]})
              }
            }
          },
          "profiles" => %{"2d" => %{}}
        }
      })

    world_id
  end

  # A world with Dozewood's Moon-Hollow: the glade at (1300, -1000), a gift of 5 coins.
  defp seed_hollow_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "hollow-#{System.unique_integer([:positive])}",
        name: "Hollow",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{"hangout" => %{"moon_hollow" => %{"at" => [1300, -1000], "reach" => 70, "coins" => 5}}},
          "profiles" => %{"2d" => %{}}
        }
      })

    world_id
  end

  describe "shared dreams and the Moon-Hollow (Dozewood)" do
    test "a shared dream is noted for partners here and asleep in the same hollow, and the glade's gift pays once a day" do
      w = seed_hollow_world()
      a = join_world("hollow-a", w)
      assert_push "welcome", %{id: a_id}
      b = join_world("hollow-b", w)
      assert_push "welcome", %{id: b_id}

      # The gift needs a shared dream this visit first.
      push(a, "state", %{"p" => [1300, -990], "pf" => [0, 1], "c" => [1310, -990], "cl" => [0, 1]})
      push(a, "moon_gift", %{})
      assert_push "moon_gift_refused", %{reason: "no_dream"}

      # Asleep in different hollows: nothing is noted.
      push(a, "identity", %{"rest" => 1})
      push(b, "identity", %{"rest" => 2})
      Process.sleep(80)
      push(a, "shared_dream", %{"with" => [b_id]})
      refute_push "shared_dream_noted", _

      # The same hollow: noted, once (a junk id and ourselves are ignored).
      push(b, "identity", %{"rest" => 1})
      Process.sleep(1100)
      push(a, "shared_dream", %{"with" => [b_id, a_id, "ghost"]})
      assert_push "shared_dream_noted", %{names: [name]}
      assert is_binary(name)
      Process.sleep(1100)
      push(a, "shared_dream", %{"with" => [b_id]})
      assert_push "shared_dream_noted", %{names: []}

      # Away from the glade, then in it: 5 coins, once a day; the book has the hollow and the dream.
      Process.sleep(1100)
      push(a, "state", %{"p" => [1000, -990], "pf" => [0, 1], "c" => [1010, -990], "cl" => [0, 1]})
      push(a, "moon_gift", %{})
      assert_push "moon_gift_refused", %{reason: "away"}
      Process.sleep(1100)
      push(a, "state", %{"p" => [1300, -990], "pf" => [0, 1], "c" => [1310, -990], "cl" => [0, 1]})
      push(a, "moon_gift", %{})
      assert_push "moon_gift_ok", %{amount: 5}
      Process.sleep(1100)
      push(a, "moon_gift", %{})
      assert_push "moon_gift_refused", %{reason: "given"}
      Process.sleep(1100)
      push(a, "moon_gift", %{})
      refute_push "moon_gift_ok", _

      pages = Server.DreamBook.pages(a_id)
      assert "hollow:moon" in pages
      assert Enum.any?(pages, &String.starts_with?(&1, "together:"))

      # The identity relays the rest (whole numbers only).
      push(b, "identity", %{"rest" => 1, "appearance" => %{}})
      assert_push "identity", %{"rest" => 1}
    end

    test "too fast, and a world without a glade" do
      w = seed_hollow_world()
      a = join_world("hollow-c", w)
      assert_push "welcome", %{id: _}
      push(a, "moon_gift", %{})
      assert_push "moon_gift_refused", %{reason: "no_dream"}
      push(a, "moon_gift", %{})
      assert_push "moon_gift_refused", %{reason: "too_soon"}

      plain = join_world("hollow-d", seed_world())
      assert_push "welcome", %{id: _}
      push(plain, "moon_gift", %{})
      assert_push "moon_gift_refused", %{reason: "no_hollow"}
    end
  end

  defp seed_odd_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "odd-#{System.unique_integer([:positive])}",
        name: "Odd",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{
            "hangout" => %{
              "moon_hollow" => %{"at" => [1300, -1000], "reach" => 70, "coins" => 5},
              "odd_nights" => %{
                "sleepwalker" => %{
                  "route" => [[0, 0], [600, 0], [600, 600]],
                  "rests" => [1, 2],
                  "gift" => %{"reach" => 90, "coins" => 4}
                }
              }
            }
          },
          "profiles" => %{"2d" => %{}}
        }
      })

    world_id
  end

  describe "odd nights (Dozewood)" do
    setup do
      Server.DreamStays.reset()
      on_exit(fn -> Application.delete_env(:server, Server.OddNights) end)
      :ok
    end

    test "on a Sleepwalker night: noticing writes the thread's first line once; the gift pays once a day, at a rest" do
      Application.put_env(:server, Server.OddNights, force: "sleepwalker")
      w = seed_odd_world()
      s = join_world("odd-a", w)
      assert_push "welcome", %{id: me}

      push(s, "odd_night_seen", %{"kind" => "sleepwalker"})
      line1 = hd(Server.OddNights.thread())
      assert_push "odd_night_noted", %{line: ^line1, n: 1}
      Process.sleep(1100)
      push(s, "odd_night_seen", %{"kind" => "sleepwalker"})
      refute_push "odd_night_noted", _

      # away from its resting places, then at one
      push(s, "state", %{"p" => [300, 300], "pf" => [0, 1], "c" => [310, 300], "cl" => [0, 1]})
      Process.sleep(50)
      push(s, "sleepwalker_gift", %{"rest" => 0})
      assert_push "sleepwalker_gift_refused", %{reason: "away"}
      Process.sleep(1100)
      push(s, "state", %{"p" => [610, 10], "pf" => [0, 1], "c" => [620, 10], "cl" => [0, 1]})
      Process.sleep(50)
      push(s, "sleepwalker_gift", %{"rest" => 0})
      assert_push "sleepwalker_gift_ok", %{amount: 4, line: "", n: 1}
      Process.sleep(1100)
      push(s, "sleepwalker_gift", %{"rest" => 0})
      assert_push "sleepwalker_gift_refused", %{reason: "given"}
      push(s, "sleepwalker_gift", %{"rest" => 0})
      assert_push "sleepwalker_gift_refused", %{reason: "too_soon"}

      push(s, "journal", %{})
      assert_push "journal", %{dream_book: %{pages: pages, lines: [^line1]}}
      refute Enum.any?(pages, &String.starts_with?(&1, "odd:"))
      assert Server.DreamBook.lines(me) == [line1]
    end

    test "an upside-down night has no gift; an ordinary night notes nothing" do
      Application.put_env(:server, Server.OddNights, force: "upside_down")
      w = seed_odd_world()
      s = join_world("odd-b", w)
      assert_push "welcome", %{id: _}
      push(s, "state", %{"p" => [610, 10], "pf" => [0, 1], "c" => [620, 10], "cl" => [0, 1]})
      Process.sleep(50)
      push(s, "sleepwalker_gift", %{"rest" => 0})
      assert_push "sleepwalker_gift_refused", %{reason: "not_tonight"}
      push(s, "odd_night_seen", %{})
      assert_push "odd_night_noted", %{n: 1}

      plain = join_world("odd-c", seed_world())
      assert_push "welcome", %{id: _}
      push(plain, "odd_night_seen", %{})
      refute_push "odd_night_noted", _
      Process.sleep(1100)
      push(plain, "sleepwalker_gift", %{"rest" => 0})
      assert_push "sleepwalker_gift_refused", %{reason: "no_walker"}
    end

    test "a dream that stays: only after a shared dream, broadcast once, pushed to a newcomer" do
      w = seed_odd_world()
      a = join_world("odd-d", w)
      assert_push "welcome", %{id: _}
      b = join_world("odd-e", w)
      assert_push "welcome", %{id: b_id}

      # no shared dream this visit: nothing
      push(a, "dream_ended", %{})
      refute_push "dream_stays", _

      push(a, "identity", %{"rest" => 1})
      push(b, "identity", %{"rest" => 1})
      Process.sleep(80)
      push(a, "shared_dream", %{"with" => [b_id]})
      assert_push "shared_dream_noted", _
      push(a, "dream_ended", %{})
      assert_push "dream_stays", %{start: start, until: until}
      assert until - start == Server.DreamStays.stay_ms()
      # (both sockets are this test process, so the broadcast arrives twice: once for b too)
      assert_push "dream_stays", %{start: ^start}
      # once per dream
      push(a, "dream_ended", %{})
      refute_push "dream_stays", _

      c = join_world("odd-f", w)
      assert_push "dream_stays", %{start: ^start, until: ^until}
      _ = c
    end
  end

  describe "the dream-book (Dozewood)" do
    setup do
      Server.Tea.seed_definitions()
      Server.GardenBed.reset()
      :ok
    end

    test "press one of today's moon-flowers, standing by it: a new page, then already; the journal shows it" do
      w = seed_moon_world()
      s = join_world("moon-1", w)
      assert_push "welcome", %{id: _}
      today = Server.MoonFlowers.open_today(Server.DreamAlmanac.today(), 12, 4)
      [i | _] = today
      push(s, "state", %{"p" => [i * 100 + 5, 10], "pf" => [0, 1], "c" => [i * 100, 30], "cl" => [0, 1]})
      Process.sleep(50)
      push(s, "press_flower", %{"kind" => "f#{i}"})
      assert_push "flower_pressed", %{kind: kind, from: "moon", new: true, moon: 1, of: 12, complete: false}
      assert kind == "f#{i}"
      Process.sleep(550)
      push(s, "press_flower", %{"kind" => "f#{i}"})
      assert_push "flower_pressed", %{new: false, moon: 1}

      push(s, "journal", %{})
      assert_push "journal", %{dream_book: %{pages: pages, lines: []}}
      assert pages == ["moon:f#{i}"]
    end

    test "refused: closed today, too far, no such flower, too fast" do
      w = seed_moon_world()
      s = join_world("moon-2", w)
      assert_push "welcome", %{id: _}
      today = Server.MoonFlowers.open_today(Server.DreamAlmanac.today(), 12, 4)
      closed = Enum.find(0..11, &(&1 not in today))
      push(s, "state", %{"p" => [closed * 100, 0], "pf" => [0, 1], "c" => [closed * 100, 30], "cl" => [0, 1]})
      Process.sleep(50)
      push(s, "press_flower", %{"kind" => "f#{closed}"})
      assert_push "flower_refused", %{kind: _, reason: "closed"}
      push(s, "press_flower", %{"kind" => "f#{hd(today)}"})
      assert_push "flower_refused", %{reason: "too_soon"}
      Process.sleep(550)
      push(s, "press_flower", %{"kind" => "f#{hd(today)}"})
      assert_push "flower_refused", %{reason: "away"}
      Process.sleep(550)
      push(s, "press_flower", %{"kind" => "nope"})
      assert_push "flower_refused", %{reason: "no_flower"}
    end

    test "the twelfth page says complete" do
      w = seed_moon_world()
      s = join_world("moon-3", w)
      assert_push "welcome", %{id: uid}
      today = Server.MoonFlowers.open_today(Server.DreamAlmanac.today(), 12, 4)
      i = hd(today)
      for k <- 0..11, k != i, do: {:ok, :new} = Server.DreamBook.press(uid, "moon:f#{k}")
      push(s, "state", %{"p" => [i * 100, 0], "pf" => [0, 1], "c" => [i * 100, 30], "cl" => [0, 1]})
      Process.sleep(50)
      push(s, "press_flower", %{"kind" => "f#{i}"})
      assert_push "flower_pressed", %{new: true, moon: 12, of: 12, complete: true}
    end

    test "a Night Garden flower presses when it's open and you're by it" do
      old = Application.get_env(:server, Server.Garden, [])
      Application.put_env(:server, Server.Garden, grow_ms: 1, open_ms: 600_000, wilt_ms: 1_000)
      on_exit(fn -> Application.put_env(:server, Server.Garden, old) end)
      w = seed_moon_world()
      s = join_world("moon-4", w)
      assert_push "welcome", %{id: uid}
      {:ok, _} = Server.Economy.grant_stack(uid, 245, 2)
      push(s, "press_flower", %{"kind" => "moonbell", "from" => "garden"})
      assert_push "flower_refused", %{from: "garden", reason: "no_flower"}
      push(s, "state", %{"p" => [14, 404], "pf" => [0, 1], "c" => [30, 404], "cl" => [0, 1]})
      Process.sleep(1_050)
      push(s, "plant_seed", %{"spot" => 1})
      assert_push "garden", %{full: false, plots: [%{spot: 1, kind: "moonbell"}]}
      Process.sleep(600)
      push(s, "press_flower", %{"kind" => "moonbell", "from" => "garden"})
      assert_push "flower_pressed", %{kind: "moonbell", from: "garden", new: true, moon: 0, complete: false}
      assert Server.DreamBook.pages(uid) == ["garden:moonbell"]
    end
  end

  # A world whose spec has an echo secret (Hollowsong), and one that doesn't.
  defp seed_echo_world(type) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "echo-#{System.unique_integer([:positive])}",
        name: "Echo",
        display_types: ["2d"],
        version: 1,
        spec: %{
          "core" => %{"secret" => %{"id" => "stone", "position" => [0, 0], "reveal" => %{"type" => type}}},
          "profiles" => %{"2d" => %{}}
        }
      })

    world_id
  end

  describe "howl relay" do
    test "a howl reaches everyone else, stamped with the howler's own last position" do
      w = seed_echo_world("echo")
      s1 = join_world("hw-1", w)
      assert_push "welcome", %{id: _}
      _s2 = join_world("hw-2", w)
      assert_push "welcome", %{id: _}

      push(s1, "state", %{"p" => [120, -40]})
      push(s1, "howl", %{"x" => 9999, "y" => 9999})
      assert_push "howled", %{x: 120.0, y: -40.0}
    end

    test "a howl is limited to one per gap" do
      w = seed_echo_world("echo")
      s1 = join_world("hw-3", w)
      assert_push "welcome", %{id: _}
      _s2 = join_world("hw-4", w)
      assert_push "welcome", %{id: _}

      push(s1, "state", %{"p" => [1, 2]})
      push(s1, "howl", %{})
      assert_push "howled", %{x: 1.0, y: 2.0}
      push(s1, "howl", %{})
      refute_push "howled", %{}
    end

    test "a world without an echo secret does not relay howls" do
      w = seed_echo_world("listen")
      s1 = join_world("hw-5", w)
      assert_push "welcome", %{id: _}
      _s2 = join_world("hw-6", w)
      assert_push "welcome", %{id: _}

      push(s1, "state", %{"p" => [1, 2]})
      push(s1, "howl", %{})
      refute_push "howled", %{}
    end
  end

  describe "state relay is per world" do
    test "a state frame reaches a peer in the same world, id-stamped" do
      w = seed_world()
      s1 = join_world("st-1", w)
      assert_push "welcome", %{id: id1}
      _s2 = join_world("st-2", w)
      assert_push "welcome", %{id: _}
      assert_push "join", %{id: _}

      push(s1, "state", %{"p" => [1, 2]})
      assert_push "states", payload, 500
      assert [[^id1, 1, 2 | _]] = payload |> Jason.encode!() |> Jason.decode!() |> Map.fetch!("s")
    end

    test "a state frame does not cross into another world" do
      w1 = seed_world()
      w2 = seed_world()
      s1 = join_world("stx-1", w1)
      assert_push "welcome", %{id: _}
      _s2 = join_world("stx-2", w2)
      assert_push "welcome", %{id: _}

      push(s1, "state", %{"p" => [9, 9]})
      # (s1 hears its own entry, which a client skips; nothing reaches the other world's socket)
      topic2 = "world:" <> w2
      refute_receive %Phoenix.Socket.Message{topic: ^topic2, event: "states"}, 300
    end
  end

  describe "interest cells (SC-4, a world with a crowd block)" do
    # A crowd world: 100 px cells, spawn at the origin.
    defp seed_crowd_world(core \\ %{"player_spawn" => [0, 0]}) do
      world_id = Ecto.UUID.generate()

      {:ok, _} =
        Worlds.upsert(%{
          world_id: world_id,
          slug: "crowd-#{System.unique_integer([:positive])}",
          name: "Crowd",
          display_types: ["2d"],
          version: 1,
          listed: false,
          spec: %{"core" => Map.put(core, "crowd", %{"cell" => 100, "full" => 40, "lite" => 80}), "profiles" => %{"2d" => %{}}}
        })

      world_id
    end

    # Each player gets its own stand-in for the WebSocket process (the "transport"), so we can tell which
    # socket a frame reached: channel pushes AND fastlane frames go to the transport. It forwards them to
    # the test tagged with the player's name.
    defp crowd_player(name, world_id) do
      test = self()
      transport = spawn_link(fn -> forward(test, name) end)
      {:ok, socket} = connect(UserSocket, %{"token" => "crowd-#{name}-#{System.unique_integer([:positive])}"})
      {:ok, _reply, socket} = join(%{socket | transport_pid: transport}, "world:" <> world_id, %{})
      assert_receive {^name, %Phoenix.Socket.Message{event: "welcome", payload: %{id: id}}}, 1000
      {socket, id}
    end

    defp forward(test, name) do
      receive do
        msg ->
          send(test, {name, msg})
          forward(test, name)
      end
    end

    # The ids in the next "states" frame `name` receives within `ms`, or :none.
    defp next_states(name, ms \\ 500) do
      receive do
        {^name, %Phoenix.Socket.Message{event: "states", payload: payload}} ->
          payload |> Jason.encode!() |> Jason.decode!() |> Map.fetch!("s")
      after
        ms -> :none
      end
    end

    defp entry_of(entries, id), do: Enum.find(entries, &(hd(&1) == id))

    # Drain every "states" frame `name` gets within `ms`; the entries for `id` among them.
    defp entries_for(name, id, ms \\ 300) do
      case next_states(name, ms) do
        :none -> []
        entries -> Enum.filter(entries, &(hd(&1) == id)) ++ entries_for(name, id, ms)
      end
    end

    test "a per-cell broadcast reaches a socket in that cell and not one elsewhere" do
      w = seed_crowd_world()
      {a, _} = crowd_player(:a, w)
      {b, _} = crowd_player(:b, w)
      push(a, "state", %{"p" => [10, 10]})
      push(b, "state", %{"p" => [1010, 10]})
      Process.sleep(150)
      _ = entries_for(:a, "x", 100)
      _ = entries_for(:b, "x", 100)

      Phoenix.PubSub.broadcast(Server.PubSub, Server.Interest.topic(w, {0, 0}), %Phoenix.Socket.Broadcast{
        topic: "world:" <> w,
        event: "states",
        payload: %{s: [["probe", 1, 1, nil, nil, nil, nil, nil, nil]]}
      })

      assert [["probe" | _]] = next_states(:a)
      assert next_states(:b, 200) == :none
    end

    test "after stepping out and straight back, a socket follows only its own cell" do
      w = seed_crowd_world()
      {b, _} = crowd_player(:b, w)
      push(b, "state", %{"p" => [10, 10]})
      push(b, "state", %{"p" => [150, 10]})
      push(b, "state", %{"p" => [20, 10]})
      Process.sleep(200)
      _ = entries_for(:b, "x", 100)

      probe = fn cell ->
        Phoenix.PubSub.broadcast(Server.PubSub, Server.Interest.topic(w, cell), %Phoenix.Socket.Broadcast{
          topic: "world:" <> w,
          event: "states",
          payload: %{s: [["probe", 1, 1, nil, nil, nil, nil, nil, nil]]}
        })
      end

      probe.({1, 0})
      assert next_states(:b, 200) == :none
      probe.({0, 0})
      assert [["probe" | _]] = next_states(:b)
    end

    test "two players far apart see nothing of each other" do
      w = seed_crowd_world()
      {a, id_a} = crowd_player(:a, w)
      {b, id_b} = crowd_player(:b, w)
      push(b, "state", %{"p" => [1000, 1000]})
      push(a, "state", %{"p" => [10, 10]})
      Process.sleep(100)

      for x <- [20, 30, 40] do
        push(a, "state", %{"p" => [x, 10]})
        push(b, "state", %{"p" => [1000 + x, 1000]})
        Process.sleep(60)
      end

      assert entries_for(:b, id_a) == []
      assert entries_for(:a, id_b) == []
    end

    test "walking up to someone starts delivery with a snapshot; walking away sends the leaving position, then nothing" do
      w = seed_crowd_world()
      {a, id_a} = crowd_player(:a, w)
      {b, id_b} = crowd_player(:b, w)
      push(a, "state", %{"p" => [10, 10], "t" => 1})
      push(b, "state", %{"p" => [1000, 10]})
      Process.sleep(150)
      _ = entries_for(:b, id_a, 100)

      # b steps into {1, 0}, next to a's cell: a snapshot of a (standing still; no stale stamp) ...
      push(b, "state", %{"p" => [150, 10]})
      assert entries_for(:b, id_a) == [[id_a, 10, 10, nil, nil, nil, nil, nil, nil]]
      # ... and a hears b arrive
      assert [[^id_b, 150, 10 | _]] = entries_for(:a, id_b)

      # a moves: b hears it now
      push(a, "state", %{"p" => [20, 10]})
      assert [[^id_a, 20, 10 | _]] = entries_for(:b, id_a)

      # b walks off to {3, 0}: a hears where b went, once ...
      push(b, "state", %{"p" => [350, 10]})
      assert [[^id_b, 350, 10 | _]] = entries_for(:a, id_b)
      # ... then nothing more, either way
      push(b, "state", %{"p" => [360, 10]})
      push(a, "state", %{"p" => [30, 10]})
      assert entries_for(:a, id_b) == []
      assert entries_for(:b, id_a) == []
    end

    test "the join snapshot is the spawn neighbourhood only" do
      w = seed_crowd_world()
      {near, id_near} = crowd_player(:near, w)
      {far, id_far} = crowd_player(:far, w)
      push(near, "state", %{"p" => [120, 0]})
      push(far, "state", %{"p" => [900, 900]})
      Process.sleep(150)

      {_c, _} = crowd_player(:c, w)
      snap = next_states(:c)
      assert entry_of(snap, id_near)
      refute entry_of(snap, id_far)
    end

    test "with no spawn, a player gets nothing until its first state, then its whole neighbourhood" do
      w = seed_crowd_world(%{})
      {a, id_a} = crowd_player(:a, w)
      push(a, "state", %{"p" => [500, 500]})
      Process.sleep(150)

      {c, _} = crowd_player(:c, w)
      assert next_states(:c, 200) == :none
      push(a, "state", %{"p" => [510, 500]})
      assert next_states(:c, 200) == :none

      push(c, "state", %{"p" => [420, 420]})
      snap = next_states(:c)
      assert [^id_a, 510, 500 | _] = entry_of(snap, id_a)
    end

    test "presence (join / leave) stays world-wide" do
      w = seed_crowd_world()
      {a, _} = crowd_player(:a, w)
      push(a, "state", %{"p" => [5000, 5000]})
      {_b, id_b} = crowd_player(:b, w)
      assert_receive {:a, %Phoenix.Socket.Message{event: "join", payload: %{id: ^id_b}}}, 1000
    end
  end
end
