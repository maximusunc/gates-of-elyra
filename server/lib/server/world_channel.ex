defmodule Server.WorldChannel do
  @moduledoc """
  One shared world, as a Phoenix Channel on the topic `"world:" <> world_id`. Multi-world: each world
  has its own topic, so Presence (the roster) and the live-transform fan-out are scoped per world —
  players in different worlds don't see each other. A client joins the channel for the world it is in
  and re-joins (leave + join) when it travels.

  On join we resolve the world's definition (catalog), ensure its live `Server.World` process exists,
  and on `:after_join`:

    * deliver the world SPEC — `world_spec` with the catalog's spec + content `etag`, UNLESS the client
      passed a matching `known_etag` (then `world_spec_unchanged`, so cached specs aren't re-sent),
    * `Presence.track` ourselves on this world's topic and push `welcome` (this world's roster),
    * push `load` (our canonical companion + look — a per-USER concern, same in every world),
    * replay the world's transform `snapshot` so peers already moving appear at once.

  A cold boot joins with `resume: true` (Server.Whereabouts): if the player was last in ANOTHER world
  they can still enter, the join is refused with `reason: "relocate"` and that `world_id`, and the
  client joins there instead; if they were last in THIS world, a `resume` push (before the spec) tells
  the client where to set them down. While they're here we note their latest position from their
  transforms and save it every so often, and once more when they leave.

  Thereafter: `identity` → Presence.update; `state` → cast to this world's `Server.World`; `flare` →
  relay a touched glow-plant to everyone else in the world; `gesture` → relay a wave, yawn or hum to
  everyone else (Dozewood's Hollow Fire, `Server.Gestures`); `chime` → relay a rung chime the same way;
  `dream_gift` → a Nightly Dream's coins (`Server.DreamAlmanac`); `shared_dream` / `moon_gift` → Dozewood's Shared
  Dreams and the Moon-Hollow's gift (`Server.MoonHollow`); `plant_seed` → Dozewood's Night Garden
  (`Server.GardenBed`); `nook_claim` / `nook_arrange` / `nook_release` / `nook_work` / `nook_show` → Dozewood's Nooks and what you make in them (`Server.NookWood`, `Server.NookActivities`); `press_flower` → a
  flower pressed into Dozewood's Dream-book (`Server.MoonFlowers`, `Server.DreamBook`); `odd_night_seen` / `sleepwalker_gift` / `dream_ended` → Dozewood's Odd Nights (`Server.OddNights`,
  `Server.DreamStays`); `brew_tea` / `sip_tea` / `give_tea` → Dozewood's
  drowse-tea (`Server.Tea`); `save` → persist by user_id; `list_worlds` → a `world_list` page of the directory (the Vale's Gateway);
  presence diffs → join/identity/leave frames. The sender id is always
  server-stamped (the player's user_id); clients never send their own id.
  """
  use Phoenix.Channel
  require Logger
  alias Server.{Discoveries, Economy, Fishing, Friends, HomePasses, Homes, HomeWorld, Hotbar, Interest, Presence, PresenceFrames, Profiles, Saves, Social, Whereabouts, World, Worlds}

  # The spend currency: the wallet the join pushes, and what rewards and the traders pay in.
  @shop_currency "coins"

  # What the riverbank salamander hunt pays out, keyed by how many of the ten were found. Fewer than
  # six earns nothing (absent keys default to 0). Server-authoritative: the client reports the count,
  # the server alone decides the reward, mints it, and ledgers it — UGC/world code never touches this.
  @hunt_rewards %{10 => 10, 9 => 7, 8 => 5, 7 => 2, 6 => 1}

  # What reaching the heart of the hedge maze pays out. Server-authoritative and honoured only in a
  # world whose spec carries the "reach_center" goal, so it can't be claimed from anywhere else.
  @maze_reward 10

  # How often a moving player's position is written to Postgres (Server.Whereabouts), so a server
  # restart costs at most this much of where they were. They're also saved when they leave.
  @whereabouts_every_ms 15_000

  intercept ["presence_diff"]

  # A player's HOME WORLD (`"world:home:" <> owner_user_id`): not a catalog row but a spec built for its
  # owner (Server.HomeWorld). The owner may always enter; anyone else only while it's open, with no
  # block between them, as a friend or with a one-off pass from an accepted invite (Server.Homes). A
  # pass is used up on the way in. Everything after the join is the same as any world.
  # Every join first asks whether this socket may still play (Server.Sessions): a newer connection
  # of the same player, or this device being signed out, ends it. The join is accepted so the event
  # reaches the client on a channel it is listening to, and the socket then closes.
  #
  # We listen on our own user topic (Server.Friends.user_topic/1) BEFORE that check, so no newer
  # connection can slip between the two: one that connected before we listened shows up in the
  # check, one after reaches us as a message.
  @impl true
  def join(topic, payload, socket) do
    Phoenix.PubSub.subscribe(Server.PubSub, Friends.user_topic(socket.assigns.user_id))

    case Server.Sessions.check(socket.assigns) do
      :ok ->
        join_world(topic, payload, socket)

      ended ->
        send(self(), {:end_session, ended})
        {:ok, socket}
    end
  end

  defp join_world("world:home:" <> owner_id, payload, socket) do
    user_id = socket.assigns.user_id

    with {:ok, resume_p} <- resume(payload, user_id, HomeWorld.world_id(owner_id)) do
      if owner_id != "" and Homes.can_visit?(user_id, owner_id) do
        if user_id != owner_id and not Friends.friends?(user_id, owner_id), do: HomePasses.consume(owner_id, user_id)
        definition = HomeWorld.definition(owner_id, user_id)
        world_id = definition.world_id
        World.ensure_started(world_id, [], ambient_core(definition))
        send(self(), :after_join)

        {:ok,
         assign(socket, %{
           world_id: world_id,
           definition: definition,
           known_etag: Map.get(payload, "known_etag", ""),
           known: MapSet.new(),
           resume_p: resume_p
         })}
      else
        {:error, %{reason: "not_allowed"}}
      end
    end
  end

  defp join_world("world:" <> world_id, payload, socket) when world_id != "" do
    case Worlds.get(world_id) do
      nil ->
        Logger.warning("rejected join for unknown world #{inspect(world_id)} — is the catalog seeded? (mix run priv/repo/seeds.exs)")
        {:error, %{reason: "unknown_world"}}

      definition ->
        with {:ok, resume_p} <- resume(payload, socket.assigns.user_id, world_id) do
          World.ensure_started(world_id, ward_defs(definition), ambient_core(definition))
          known_etag = Map.get(payload, "known_etag", "")
          send(self(), :after_join)

          {:ok,
           assign(socket, %{
             world_id: world_id,
             definition: definition,
             known_etag: known_etag,
             known: MapSet.new(),
             resume_p: resume_p
           })}
        end
    end
  end

  defp join_world(_topic, _payload, _socket), do: {:error, %{reason: "bad_topic"}}

  @impl true
  def handle_info(:after_join, socket) do
    %{world_id: world_id, user_id: user_id, definition: definition, known_etag: known_etag} =
      socket.assigns

    # Deliver the spec (or confirm the client's cache is current). The cache validator is a content
    # ETAG (Worlds.etag/1), so any back-end edit to a world invalidates the client's cache on its
    # own — there is no version to remember to bump and no new client build to ship for a world edit.
    etag = Worlds.etag(definition)

    # A cold boot resuming in this very world: where to set the player down. Sent BEFORE the spec, so
    # it's already known when the client builds the world and places its player.
    case socket.assigns[:resume_p] do
      [x, y] -> push(socket, "resume", %{world_id: world_id, p: [x, y]})
      _ -> :ok
    end

    Process.send_after(self(), :save_whereabouts, @whereabouts_every_ms)

    # The world secrets we've found — a per-USER concern, like the save. Sent BEFORE the spec, so a world
    # built straight from it already knows to leave a found secret out (the maze's seed, once taken).
    push(socket, "discoveries", %{ids: Discoveries.list(user_id)})

    # The server's wall clock, so a client whose own clock is off still reads the same TIDE as everyone else
    # (Ebbmere's tide is a pure function of time, Server.Tide / the client's TideClock).
    push(socket, "clock", %{ms: System.system_time(:millisecond)})

    if etag == known_etag do
      push(socket, "world_spec_unchanged", %{world_id: world_id, version: definition.version, etag: etag})
    else
      push(socket, "world_spec", Worlds.client_view(definition))
    end

    topic = "world:" <> world_id
    Phoenix.PubSub.subscribe(Server.PubSub, World.state_topic(world_id))
    # Our own social topic (friend requests, invites, list changes, being sent home) was joined in
    # join/3; the "online" roster friends read our status from follows us from world to world too.
    Social.track_online(self(), user_id)
    profile = Profiles.ensure(user_id)
    socket = assign(socket, :name, profile.name)
    push(socket, "profile", %{id: user_id, name: profile.name, friend_code: profile.friend_code})
    push(socket, "friends", Social.snapshot(user_id))
    {:ok, _ref} = Presence.track(socket, user_id, %{identity: %{}})

    peers = PresenceFrames.peers(Presence.list(topic), user_id)
    known = MapSet.new(peers, & &1.id)
    push(socket, "welcome", %{id: user_id, peers: peers})
    Server.Milestones.log(:joined, user_id, world: definition.name)

    save = Saves.load(user_id)
    # The look (the rig's, Server.Look) is the server's: cleaned when it's set, and what everyone else is shown.
    look = Server.Look.get(user_id)
    socket = assign(socket, %{look: look, met: companion_met?(save.companion)})
    push(socket, "load", %{companion: save.companion, look: look})

    # The economy snapshot — our wallet + the shop's color stock, each flagged owned. A per-USER
    # concern (same in every world); the bazaar's shop reads it, every other world just ignores it.
    push(socket, "economy", economy_snapshot(user_id))

    # What we carry (usable items, docs/usable-items-design.md): the inventory summed per item, and the
    # hotbar's slots. Per-USER, the same in every world.
    push(socket, "inventory", inventory_snapshot(user_id))
    push(socket, "hotbar", %{slots: Hotbar.slots(user_id)})
    # What we've bought to wear (Server.Look), so the creator can offer it.
    push(socket, "look_unlocks", %{unlocks: Server.Look.unlocks(user_id)})
    # What the tinker in the bazaar can make (the same for everyone; small).
    push(socket, "recipes", %{recipes: Server.Crafting.recipes_view()})

    # Home building: what's felled or picked up in this world (and how long until each grows back), how
    # long a chop takes; and where our own house stands (none / being built / built), with what it costs.
    push(socket, "harvest", %{
      down: Server.Harvest.down(world_id),
      chop_ms: Server.Harvest.chop_ms()
    })

    push(socket, "house", Server.House.status(user_id))

    # DOZEWOOD's Lamp Round: which lamps someone has lit, and how long until each dims (Server.Lamps). Only in a
    # world whose spec has lamps (`hangout.lamps`).
    if Server.Lamps.lamp_types(get_in(definition.spec, ["core"])) != [],
      do:
        push(socket, "lamps", %{
          lit: Server.Lamps.lit(world_id),
          warm_ms: Server.Lamps.warm_ms(get_in(definition.spec, ["core"]))
        })

    # DOZEWOOD's Odd Nights: a lantern-whale still swimming over the wood from a shared dream that finished a little
    # while ago (Server.DreamStays), so a newcomer sees it too. Only in a world with shared dreams.
    if Server.MoonHollow.config(get_in(definition.spec, ["core"])) != nil do
      case Server.DreamStays.current(world_id) do
        {start, until} -> push(socket, "dream_stays", %{start: start, until: until})
        nil -> :ok
      end
    end

    # DOZEWOOD's Night Garden: what is growing in the bed, and how long each stage takes (Server.GardenBed). Only in
    # a world whose spec has a garden (`hangout.garden`). Clients work each planting's stage out from `at`.
    if Server.Garden.bed(get_in(definition.spec, ["core"])) != nil,
      do: push(socket, "garden", garden_view(Server.GardenBed.snapshot(world_id), true))

    # DOZEWOOD's Nooks: who has made which hollow theirs, and how it's furnished (Server.NookWood). Only in a world whose
    # spec has nooks (`hangout.nooks`). Coming here (from this channel process, which NookWood watches) cancels the grace
    # on our nook if we'd just stepped out: a claim lasts while we're here, plus 3 minutes after we leave. If it gave our
    # nook a new name, everyone hears the whole list again.
    if Server.Nooks.config(get_in(definition.spec, ["core"])) != nil do
      {views, changed} = Server.NookWood.visit(world_id, user_id, profile.name)
      msg = %{full: true, nooks: views, freed: []}
      if changed, do: broadcast!(socket, "nooks", msg), else: push(socket, "nooks", msg)

      # ...and what we've made here, and what's still half-made (Your Nook's activities: knitting, whittling).
      if Server.NookActivities.crafts(get_in(definition.spec, ["core"])) != nil do
        mine = Server.NookWood.mine(world_id, user_id)
        push(socket, "nook_work", %{made: mine.made, wip: mine.wip, on: nil, done_ms: 0, need_ms: 0})
      end
    end

    # Ohmstead's ribbon boards, as they stand right now (shared by everyone in the world; Server.Circuit).
    # Skipped in worlds without a `circuits` block.
    case Server.Circuit.config(get_in(definition.spec, ["core"])) do
      nil -> :ok
      circuits -> push(socket, "circuits", %{boards: Server.Circuit.snapshot(world_id, circuits)})
    end

    # LINGERLONG: how many wishes the fountain holds (only in a world with a fountain; Server.Wishes).
    if Server.Wishes.fountain(get_in(definition.spec, ["core"])) != nil,
      do: push(socket, "wishes", %{n: Server.Wishes.count(world_id)})

    # Where everyone already here is right now, as one bundle in the same form as the live ticks. In a
    # crowd world (SC-4) only the neighbourhood of where we'll stand: we follow that one cell from now on.
    socket =
      case Interest.config(get_in(definition.spec, ["core"])) do
        nil ->
          case Map.delete(World.snapshot(world_id), user_id) do
            peers when map_size(peers) == 0 -> :ok
            peers -> push(socket, "states", Server.WorldStates.snapshot_bundle(peers))
          end

          socket

        %{cell: size} = interest ->
          socket = assign(socket, interest: interest, cell: nil)
          spawn_p = socket.assigns[:resume_p] || get_in(definition.spec, ["core", "player_spawn"])

          case Interest.cell_for(%{"p" => spawn_p}, size) do
            nil -> socket
            cell -> enter_cell(socket, cell)
          end
      end

    # The ambient pals' current positions, so a late joiner sees them where they are right now rather
    # than snapping in from their home spots on the next tick. Empty (skipped) in worlds without pals.
    # (Only asked of the world process where there are pals / wards at all: each is a call into the one
    # world process, which a join storm in a busy world would otherwise queue behind everyone's moves.)
    pals = if ambient_core(definition)["ambient_pals"] in [nil, []], do: [], else: World.ambient_snapshot(world_id)
    if pals != [], do: push(socket, "ambient_state", %{pals: pals})

    # The shared Ruin ward state, so a late joiner sees a gate someone already opened (and the slab
    # already raised). Empty in worlds without a Ruin, so we skip the push there.
    wards = if ward_defs(definition) == [], do: [], else: World.wards(world_id)
    if wards != [], do: push(socket, "ward_state", %{wards: wards})

    # THE WORLD KIT: a world's own server hook (Server.WorldHook) tells a newcomer what is shared right now.
    socket = assign(socket, :known, known)

    socket =
      case Server.WorldHook.for_core(get_in(definition.spec, ["core"])) do
        nil ->
          socket

        hook ->
          if function_exported?(hook, :join, 1),
            do: run_hook_actions(socket, hook.join(hook_ctx(socket))),
            else: socket
      end

    # THE SHOPS KIT: an item's own server code (Server.ItemHook) may have something to tell a newcomer too
    # (the crab pots, pails and flowers out here, the bait still on your line).
    socket =
      Enum.reduce(Server.ItemHook.registry(), socket, fn {name, hook}, sock ->
        if function_exported?(hook, :join, 1),
          do: run_hook_actions(sock, hook.join(hook_ctx(sock, {:item, name})), {:item, name}),
          else: sock
      end)

    {:noreply, socket}
  end

  # (Live transforms and the ambient pals no longer pass through here: since SC-3 the world process
  # broadcasts one "states" / "ambient_state" bundle per tick straight to every socket. See Server.World.)

  # The shared Ruin ward state changed (someone's companion uncovered/weighted a plate): relay it to
  # our client, which renders the reveal / slab-raise. Everyone in the world converges on this truth.
  def handle_info({:world_wards, wards}, socket) do
    push(socket, "ward_state", %{wards: wards})
    {:noreply, socket}
  end


  # ── Social events, from our own user topic (Server.Friends.notify/2) ──

  def handle_info({:friends_changed}, socket) do
    push(socket, "friends", Social.snapshot(socket.assigns.user_id))
    {:noreply, socket}
  end

  def handle_info({:friend_request, from, name}, socket) do
    push(socket, "friend_request", %{from: from, name: name})
    {:noreply, socket}
  end

  def handle_info({:home_invite, from, name}, socket) do
    push(socket, "home_invite", %{from: from, name: name})
    {:noreply, socket}
  end

  def handle_info({:invite_answer, guest, name, accepted}, socket) do
    push(socket, "invite_answer", %{guest: guest, name: name, accepted: accepted})
    {:noreply, socket}
  end

  # Someone poured us a cup of drowse-tea (Server.Tea.give): it's already ours; tell our client, with what we carry.
  def handle_info({:tea_poured, from, name}, socket) do
    user_id = socket.assigns.user_id
    push(socket, "tea_poured", %{from: from, name: name})
    push(socket, "inventory", inventory_snapshot(user_id))
    push(socket, "hotbar", %{slots: Hotbar.slots(user_id)})
    {:noreply, socket}
  end

  # Something of ours was tended by someone else (a friend emptied our pail): the item's own event, with what we carry now.
  def handle_info({:item_push, name, event, payload}, socket) do
    push(socket, "i:" <> name <> ":" <> event, payload)
    push(socket, "inventory", inventory_snapshot(socket.assigns.user_id))
    {:noreply, socket}
  end

  # ── Devices and sessions (issue 175), from our own user topic ──

  # A newer connection of ours took over (Server.Sessions.begin/1); one at least as new is ourselves.
  def handle_info({:superseded, gen}, socket) do
    if gen > Map.get(socket.assigns, :session_gen, gen), do: Server.Sessions.end_socket(socket, "superseded")
    {:noreply, socket}
  end

  # One of our devices was signed out from another; if it's this one, we're done.
  def handle_info({:signed_out, device_id}, socket) do
    if socket.assigns[:device_id] == device_id, do: Server.Sessions.end_socket(socket, "signed_out")
    {:noreply, socket}
  end

  # The join found this socket already replaced or signed out.
  def handle_info({:end_session, :superseded}, socket) do
    Server.Sessions.end_socket(socket, "superseded")
    {:noreply, socket}
  end

  def handle_info({:end_session, :signed_out}, socket) do
    Server.Sessions.end_socket(socket, "signed_out")
    {:noreply, socket}
  end

  # A new device typed in our link code and is waiting for our yes or no.
  def handle_info({:link_request, name}, socket) do
    push(socket, "link_request", %{device_name: name})
    {:noreply, socket}
  end

  def handle_info({:devices_changed}, socket) do
    push_devices(socket)
    {:noreply, socket}
  end

  # We were sent out of a home (the owner sent us, closed it, removed or blocked us). Only acted on if
  # we're actually standing in that home; the client walks back to the Gateway.
  # An admin unstuck us (Server.Admin.unstick/1): back to the Vale's Gateway, wherever we are.
  def handle_info(:admin_to_gateway, socket) do
    push(socket, "sent_home", %{})
    {:noreply, socket}
  end

  def handle_info({:evicted, world_id}, socket) do
    if socket.assigns[:world_id] == world_id, do: push(socket, "sent_home", %{})
    {:noreply, socket}
  end

  # Every so often, save where we're standing (if we've moved since last time), so even a server that
  # goes down without a goodbye remembers roughly where everyone was.
  # A ribbon board we laid part of was closed (by us or by a friend): our share of what it pays has been
  # granted; tell our client, with the new balance and what we now carry.
  def handle_info({:circuit_paid, payload}, socket) do
    user_id = socket.assigns.user_id
    push(socket, "circuit_reward", Map.put(payload, :balance, Economy.balance(user_id, @shop_currency)))
    push(socket, "inventory", inventory_snapshot(user_id))
    {:noreply, socket}
  end

  # The world's answer to enter_cell: who stands in the cells that just came into view. Push it, then
  # leave the cell we came from, unless it's ours again.
  def handle_info({:cell_snapshot, {:entered, old}, transforms}, socket) do
    case Map.delete(transforms, socket.assigns.user_id) do
      peers when map_size(peers) == 0 -> :ok
      peers -> push(socket, "states", Server.WorldStates.snapshot_bundle(peers))
    end

    subs = Map.get(socket.assigns, :cell_subs, MapSet.new())

    subs =
      if old != nil and old != socket.assigns.cell and MapSet.member?(subs, old) do
        Phoenix.PubSub.unsubscribe(Server.PubSub, Interest.topic(socket.assigns.world_id, old))
        MapSet.delete(subs, old)
      else
        subs
      end

    {:noreply, assign(socket, :cell_subs, subs)}
  end

  def handle_info(:save_whereabouts, socket) do
    Process.send_after(self(), :save_whereabouts, @whereabouts_every_ms)
    # ...and hibernate, which compacts this process's heap (the next packet wakes it). A channel handles a
    # steady stream of short-lived terms (20 packets a second, presence diffs, the join's whole roster),
    # and with the default GC settings its old heap only grows: measured at ~1.8 MB per channel with
    # 1000 players in one world, ~0.2 MB of it live. Every 15 s keeps it near the live size. The WebSocket
    # process that carries our frames grows the same way (~0.9 MB each there); Phoenix collects it when
    # asked to.
    send(socket.transport_pid, :garbage_collect)

    # A periodic save that can't get a database connection (thousands of players saving every 15 s, the
    # pool busy) is skipped, not fatal: it used to crash the player's channel. The next one catches up.
    socket =
      try do
        save_whereabouts(socket)
      rescue
        e in DBConnection.ConnectionError ->
          Logger.warning("skipped a whereabouts save: #{Exception.message(e)}")
          socket
      end

    {:noreply, socket, :hibernate}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def terminate(reason, socket) do
    case socket.assigns do
      %{world_id: world_id, user_id: user_id} ->
        Server.Milestones.log(:left_world, user_id, world: world_name(socket), how: Server.Milestones.ended(reason))

        # A failed last write (the database briefly away) mustn't stop us leaving the world cleanly.
        try do
          save_whereabouts(socket)
        rescue
          e -> Logger.warning("couldn't save whereabouts on leave: #{Exception.message(e)}")
        end

        World.forget(world_id, user_id)

      _ ->
        :ok
    end

    :ok
  end

  @impl true
  def handle_in("identity", payload, socket) do
    # The name is the server's (FR-0): whatever the client sent is replaced with the player's own
    # generated name, so nobody can wear someone else's.
    identity =
      payload
      |> Map.take(["companion_look", "companion_form"])
      |> Map.merge(activity(payload))
      |> Map.merge(companion_mood(payload))
      |> Map.put("name", Map.get(socket.assigns, :name, "a wanderer"))
      # The look is the server's own (Server.Look), never the client's word for it.
      |> Map.put("look", Map.get(socket.assigns, :look) || Server.Look.defaults())

    # Remember how our companion looks, for the stand-in that naps at home while we're away (FR-5).
    Homes.set_resident(socket.assigns.user_id, identity)

    {:ok, _ref} =
      Presence.update(socket, socket.assigns.user_id, fn meta ->
        Map.put(meta, :identity, identity)
      end)

    {:noreply, socket}
  end

  def handle_in("state", payload, socket) do
    World.update_transform(socket.assigns.world_id, socket.assigns.user_id, payload)

    # A crowd world (SC-4): follow the cell this packet puts us in. Sent AFTER the transform, so the world
    # process has our move before the snapshot call in enter_cell reaches it.
    socket =
      case socket.assigns[:interest] do
        %{cell: size} ->
          case Interest.cell_for(payload, size) do
            nil -> socket
            cell when cell == socket.assigns.cell -> socket
            cell -> enter_cell(socket, cell)
          end

        _ ->
          socket
      end

    # Note where we are, for Server.Whereabouts (written out on a timer and on leaving, not per packet).
    case Whereabouts.position(payload) do
      nil -> {:noreply, socket}
      p -> {:noreply, assign(socket, :last_p, p)}
    end
  end

  # A shared-world Ruin ward INTENT from this player's companion: "uncover" (its search nosed out a
  # plate) or "occupy" (it stepped onto / off a plate). The world process holds the authoritative ward
  # state, combines everyone's intents, and broadcasts the result back (handle_info {:world_wards}).
  # Server-stamped user_id, exactly like every other relayed action; unknown wards are ignored there.
  def handle_in("ward", payload, socket) do
    World.apply_ward(socket.assigns.world_id, socket.assigns.user_id, payload)
    {:noreply, socket}
  end

  # A glow-plant FLARE: this player touched a prop that blazes up when touched (the night world's
  # blooms), and everyone ELSE in the world should see it light too. A relay — no world state is kept,
  # the light fades on its own on every client — but only for a prop this world's spec actually marks
  # `"flare": true`, so a client can't spray arbitrary events at the room. This visit's touches are
  # remembered on the socket: a `touch_all` secret (Bobbledown's chime-bubbles) only shows once every
  # one of its props has been touched (Server.SecretReveal).
  def handle_in("flare", %{"prop" => prop_id}, socket) when is_binary(prop_id) do
    if flare_prop?(socket.assigns.definition, prop_id) do
      broadcast_from!(socket, "flared", %{prop: prop_id})
      touched = socket.assigns |> Map.get(:touched, MapSet.new()) |> MapSet.put(prop_id)
      {:noreply, assign(socket, :touched, touched)}
    else
      {:noreply, socket}
    end
  end

  # A HOWL (Hollowsong): this player's companion howled and the canyon answers; everyone ELSE in the world
  # should see the ripples too. A stateless relay (Server.Howl): the client sends only the event, the position
  # is the server's own last-known one for this player (so it can't be spoofed), only a world with an `echo`
  # secret relays at all, and one player may howl at most once per Howl.min_gap. The ripples are drawn on every
  # client from the world's own wall geometry; nothing is kept here.
  def handle_in("howl", _payload, socket) do
    now = System.monotonic_time(:millisecond)
    last = Map.get(socket.assigns, :last_howl)

    with true <- Server.Howl.echo_world?(socket.assigns.definition),
         true <- Server.Howl.allow?(last, now),
         %{x: _, y: _} = out <- Server.Howl.payload(Map.get(socket.assigns, :last_p)) do
      broadcast_from!(socket, "howled", out)
      {:noreply, assign(socket, :last_howl, now)}
    else
      _ -> {:noreply, socket}
    end
  end

  # A GESTURE (Dozewood's Hollow Fire): a wave, a yawn or a hum, made while sitting; everyone ELSE in the world
  # sees it over our avatar. Only a kind the world's spec offers (`hangout.gestures`), at most once per
  # Gestures.min_gap. Nothing is kept. The sender is server-stamped.
  def handle_in("gesture", %{"kind" => kind}, socket) do
    now = System.monotonic_time(:millisecond)

    if Server.Gestures.offered?(socket.assigns.definition, kind) and
         Server.Gestures.allow?(Map.get(socket.assigns, :last_gesture), now) do
      broadcast_from!(socket, "gestured", Server.Gestures.payload(socket.assigns.user_id, kind))
      {:noreply, assign(socket, :last_gesture, now)}
    else
      {:noreply, socket}
    end
  end

  # A CHIME (Dozewood's chimes by the Hollow Fire): everyone ELSE in the world hears tube `i` ring. Only a tube the
  # world hangs, at a sane pace (Gestures.chime_allow?). Nothing is kept. The sender is server-stamped.
  def handle_in("chime", %{"i" => i}, socket) when is_integer(i) do
    now = System.monotonic_time(:millisecond)

    if Server.Gestures.chime?(socket.assigns.definition, i) and
         Server.Gestures.chime_allow?(Map.get(socket.assigns, :last_chime), now) do
      broadcast_from!(socket, "chimed", %{by: socket.assigns.user_id, i: i})
      {:noreply, assign(socket, :last_chime, now)}
    else
      {:noreply, socket}
    end
  end

  # A LAMP lit (Dozewood's Lamp Round, issue #183): a touch on one of the wood's lamps lights it, warm for everyone
  # in the world for Lamps.warm_ms, then it dims (touching a warm one tops it back up). Honoured only for a lamp
  # in this world's spec, standing near it (our own last-known position), at a sane pace. Everyone, us included,
  # gets `lamp_lit` (its id, how long it stays warm, who lit it); a touch that isn't honoured gets `lamp_refused`
  # ("no_lamp", "too_far" or "too_soon"), so a waiting client lets it go.
  def handle_in("light_lamp", %{"id" => id}, socket) when is_binary(id) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)

    result =
      with true <- Server.Lamps.allow?(Map.get(socket.assigns, :last_lamp), now) || {:error, :too_soon},
           {:ok, _at} <-
             Server.Lamps.check(get_in(definition.spec, ["core"]), id, Map.get(socket.assigns, :last_p)) do
        left = Server.Lamps.light(world_id, id, Server.Lamps.warm_ms(get_in(definition.spec, ["core"])))
        broadcast!(socket, "lamp_lit", %{id: id, left_ms: left, by: user_id})
        :ok
      end

    case result do
      :ok ->
        {:noreply, assign(socket, :last_lamp, now)}

      {:error, reason} ->
        push(socket, "lamp_refused", %{id: id, reason: to_string(reason)})
        {:noreply, socket}
    end
  end

  # PLANT a seed in the NIGHT GARDEN (Dozewood, issue #184): only in a world with a garden (`hangout.garden`), at
  # one of its spots, standing by it (our own last-known position), at a calm pace. Server.GardenBed checks the spot
  # is free and that we haven't planted here today, then takes the seed's herbs (a ledgered sink) and writes the
  # planting, all at once. Everyone (us included) gets `garden` with just that planting (`full` false); we get our
  # fresh `inventory`. Refused: `garden_refused` with the spot and a reason ("no_garden", "no_spot", "away",
  # "too_soon", "taken", "today", "not_enough").
  def handle_in("plant_seed", %{"spot" => spot}, socket) when is_integer(spot) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    bed = Server.Garden.bed(get_in(definition.spec, ["core"]))
    name = Map.get(socket.assigns, :name) || Profiles.name(user_id)

    result =
      with true <- bed != nil || {:error, :no_garden},
           true <- Server.Garden.allow?(Map.get(socket.assigns, :last_plant), now) || {:error, :too_soon},
           {:ok, _at} <- Server.Garden.check(bed, spot, my_position(socket)) do
        Server.GardenBed.plant(world_id, bed, spot, user_id, name)
      end

    case result do
      {:ok, plot} ->
        broadcast!(socket, "garden", garden_view([Server.Garden.view(plot)], false))
        push(socket, "inventory", inventory_snapshot(user_id))
        {:noreply, assign(socket, :last_plant, now)}

      {:error, reason} ->
        push(socket, "garden_refused", %{spot: spot, reason: to_string(reason)})
        {:noreply, assign(socket, :last_plant, now)}
    end
  end

  # CLAIM A NOOK (Dozewood's "Your Nook", issue #186): only in a world with nooks (`hangout.nooks`), standing in the one
  # asked for (our own last-known position), at a calm pace. Server.NookWood checks it's free, gives it to us laid out
  # as we last had a nook here (else at its defaults) and lets go of the nook we had here, if any (one each). It stays
  # ours while we're in the world, plus 3 minutes after we leave, or until we let it go (`nook_release`). Everyone (us
  # included) gets `nooks` with the new claim (`full` false, `claimed` true) and the nook let go of in `freed`. Refused:
  # `nook_refused` with the nook and a reason ("no_nooks", "no_nook", "away", "too_soon", "taken", "yours").
  def handle_in("nook_claim", %{"nook" => i}, socket) when is_integer(i) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    cfg = Server.Nooks.config(get_in(definition.spec, ["core"]))
    name = Map.get(socket.assigns, :name) || Profiles.name(user_id)

    result =
      with true <- cfg != nil || {:error, :no_nooks},
           true <- Server.Nooks.allow?(Map.get(socket.assigns, :last_nook), now) || {:error, :too_soon},
           {:ok, _at} <- Server.Nooks.check(cfg, i, my_position(socket)) do
        Server.NookWood.claim(world_id, cfg, i, user_id, name)
      end

    case result do
      {:ok, view, released} ->
        broadcast!(socket, "nooks", %{
          full: false,
          nooks: [Map.put(view, :claimed, true)],
          freed: if(released, do: [released], else: [])
        })

        {:noreply, assign(socket, :last_nook, now)}

      {:error, reason} ->
        push(socket, "nook_refused", %{nook: i, reason: to_string(reason)})
        {:noreply, assign(socket, :last_nook, now)}
    end
  end

  # LET OUR NOOK GO (the owner's decision, 2026-11-29: "a shared space, and people can be courteous"): from anywhere in
  # the world, at a calm pace. How it was arranged is remembered for the next nook we make ours. Everyone (us included)
  # gets `nooks` with it in `freed`. Refused: `nook_refused` (nook -1; "no_nooks", "too_soon", "none").
  def handle_in("nook_release", _payload, socket) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    cfg = Server.Nooks.config(get_in(definition.spec, ["core"]))

    result =
      with true <- cfg != nil || {:error, :no_nooks},
           true <- Server.Nooks.allow?(Map.get(socket.assigns, :last_release), now, :release) || {:error, :too_soon} do
        Server.NookWood.release(world_id, user_id)
      end

    case result do
      # (NookWood has told the whole world, us included, with `nooks` and the nook in `freed`)
      {:ok, _i} ->
        {:noreply, assign(socket, :last_release, now)}

      {:error, reason} ->
        push(socket, "nook_refused", %{nook: -1, reason: to_string(reason)})
        {:noreply, assign(socket, :last_release, now)}
    end
  end

  # ARRANGE OUR NOOK: `arrangement` is slot -> choice, each one of the spec's authored (free) choices; a slot left out
  # keeps what it had. Only our own nook, standing in or by it. Choosing a shelf puts one of our finds on it (the
  # favourite keepsake, else the newest find; Server.Nooks.shelf_find/2). Everyone gets `nooks` with the change.
  # Refused: `nook_refused` ("no_nooks", "no_nook", "away", "too_soon", "not_yours", "bad").
  def handle_in("nook_arrange", %{"nook" => i, "arrangement" => asked}, socket) when is_integer(i) and is_map(asked) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    cfg = Server.Nooks.config(get_in(definition.spec, ["core"]))

    result =
      with true <- cfg != nil || {:error, :no_nooks},
           true <- Server.Nooks.allow?(Map.get(socket.assigns, :last_arrange), now, :arrange) || {:error, :too_soon},
           {:ok, _at} <- Server.Nooks.check_arrange(cfg, i, my_position(socket)) do
        shelf =
          case Map.get(asked, "shelf") do
            s when is_binary(s) and s != "none" ->
              Server.Nooks.shelf_find(
                Server.Homes.get(user_id).keepsakes,
                Discoveries.cards(user_id, Map.get(Server.HomeWorld.template(), "legacy_cards", %{}))
              )

            _ ->
              :keep
          end

        Server.NookWood.arrange(world_id, cfg, i, user_id, asked, shelf)
      end

    case result do
      {:ok, view} ->
        broadcast!(socket, "nooks", %{full: false, nooks: [view], freed: []})
        {:noreply, assign(socket, :last_arrange, now)}

      {:error, reason} ->
        push(socket, "nook_refused", %{nook: i, reason: to_string(reason)})
        {:noreply, assign(socket, :last_arrange, now)}
    end
  end

  # WORK AT A PIECE IN OUR NOOK (Your Nook's activities: knitting, whittling; Server.NookActivities): `act` "start" (or
  # carry on with) piece `key` (one the spec's lists can make), "stop" (whatever is running; its time kept), or "finish"
  # it, which is honoured only once its time is in (the server's own clock, give or take a few seconds). Starting and
  # finishing need our own nook, standing (sitting) in it. We get `nook_work` (made, wip, what's running and how far:
  # `made_key` on a finish), or `nook_work_refused` ("no_crafts", "no_nook", "away", "too_soon", "bad", "not_working",
  # or "not_yet" with `left_ms`).
  def handle_in("nook_work", %{"act" => act} = payload, socket) when act in ["start", "stop", "finish"] do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    core = get_in(definition.spec, ["core"])
    crafts = Server.NookActivities.crafts(core)
    key = Map.get(payload, "key")

    result =
      with true <- crafts != nil || {:error, :no_crafts},
           true <- act == "stop" || Server.Nooks.allow?(Map.get(socket.assigns, :last_work), now, :arrange) || {:error, :too_soon},
           :ok <- if(act == "stop", do: :ok, else: in_own_nook(socket, core)) do
        Server.NookWood.work(world_id, crafts, user_id, act, key)
      end

    socket = assign(socket, :last_work, now)

    case result do
      {:ok, view} ->
        push(socket, "nook_work", view)
        {:noreply, socket}

      {:error, :not_yet, left} ->
        push(socket, "nook_work_refused", %{reason: "not_yet", left_ms: left})
        {:noreply, socket}

      {:error, reason} ->
        push(socket, "nook_work_refused", %{reason: to_string(reason)})
        {:noreply, socket}
    end
  end

  # PUT THINGS ON SHOW IN OUR NOOK: `show` is a list of pieces we've made here (each once, as many as the spec's
  # `show.spots`). Standing in or by our own nook. Everyone gets `nooks` with the change. Refused: `nook_refused`
  # ("no_crafts", "no_nook", "away", "too_soon", "bad").
  def handle_in("nook_show", %{"show" => keys}, socket) when is_list(keys) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    core = get_in(definition.spec, ["core"])
    crafts = Server.NookActivities.crafts(core)

    result =
      with true <- crafts != nil || {:error, :no_crafts},
           true <- Server.Nooks.allow?(Map.get(socket.assigns, :last_show), now, :arrange) || {:error, :too_soon},
           :ok <- in_own_nook(socket, core) do
        Server.NookWood.show(world_id, crafts, user_id, keys)
      end

    case result do
      {:ok, view} ->
        broadcast!(socket, "nooks", %{full: false, nooks: [view], freed: []})
        {:noreply, assign(socket, :last_show, now)}

      {:error, reason} ->
        push(socket, "nook_refused", %{nook: -1, reason: to_string(reason)})
        {:noreply, assign(socket, :last_show, now)}
    end
  end

  # A DREAM GIFT (Dozewood's Nightly Dream, issue #187): you walked with your companion to a landmark it dreamed
  # of today, and a small lantern was waiting. Honoured only for one of TODAY's rotating dreams (never the fixed
  # landmark, which is the secret), standing at it (our own last-known position), once per landmark per UTC day
  # (the day's ledger row, `Server.DreamAlmanac.gift_correlation/3`). We get `dream_gift_ok` (the key, the
  # coins, our balance) or `dream_gift_refused` ("no_dream", "not_today", "away" or "given").
  def handle_in("dream_gift", %{"key" => key}, socket) when is_binary(key) do
    %{user_id: user_id, definition: definition} = socket.assigns
    day = Server.DreamAlmanac.today()
    daily = Server.DreamAlmanac.daily(definition)

    case Server.DreamAlmanac.judge(daily, key, day, Map.get(socket.assigns, :last_p)) do
      {:error, reason} ->
        push(socket, "dream_gift_refused", %{key: key, reason: reason})

      :ok ->
        cid = Server.DreamAlmanac.gift_correlation(user_id, key, day)

        cond do
          Economy.granted?(user_id, cid) ->
            push(socket, "dream_gift_refused", %{key: key, reason: "given"})

          daily.coins <= 0 ->
            push(socket, "dream_gift_ok", %{key: key, amount: 0, balance: Economy.balance(user_id, @shop_currency)})

          true ->
            balance =
              case Economy.grant_currency(user_id, @shop_currency, daily.coins,
                     txn_type: "reward",
                     context: %{"source" => "dream_gift", "key" => key, "day" => day},
                     correlation_id: cid
                   ) do
                {:ok, b} -> b
                {:error, _} -> Economy.balance(user_id, @shop_currency)
              end

            push(socket, "dream_gift_ok", %{key: key, amount: daily.coins, balance: balance})
        end
    end

    {:noreply, socket}
  end

  # SHARED DREAMS (Dozewood, issue #188): our companion is dreaming one dream with these players' companions, asleep in
  # the same nap spot. The server can't see a dream, but it can see who is here and where each identity says its
  # companion sleeps (`rest`): only partners in this world now, asleep in the same spot as ours, count
  # (`Server.MoonHollow.partners/4`). Each goes into our Dream-book ("Dreamed together with <name>"), and this visit
  # remembers that we shared a dream (the Moon-Hollow's gift asks). We get `shared_dream_noted` with the names that
  # are new to the book (maybe none). Nothing at all while it's refused (not here, awake, too fast).
  def handle_in("shared_dream", %{"with" => raw}, socket) when is_list(raw) do
    %{user_id: user_id} = socket.assigns
    now = System.monotonic_time(:millisecond)

    cond do
      Server.MoonHollow.config(get_in(socket.assigns.definition.spec, ["core"])) == nil ->
        {:noreply, socket}

      not Server.MoonHollow.allow?(Map.get(socket.assigns, :last_shared_dream), now) ->
        {:noreply, socket}

      true ->
        rests = rests_here(socket)
        partners = Server.MoonHollow.partners(Map.get(rests, user_id), rests, user_id, raw)

        if partners == [] do
          {:noreply, assign(socket, :last_shared_dream, now)}
        else
          names = partners |> Profiles.names() |> Map.values() |> Enum.reject(&(&1 == "a wanderer"))

          fresh =
            Enum.filter(names, fn name ->
              Server.DreamBook.press(user_id, Server.MoonHollow.together_page(name)) == {:ok, :new}
            end)

          push(socket, "shared_dream_noted", %{names: fresh})

          {:noreply,
           socket |> assign(:last_shared_dream, now) |> assign(:shared_dreamt, true) |> assign(:dream_pending, true)}
        end
    end
  end

  # THE MOON-HOLLOW's gift (Dozewood's Shared Dreams): after a shared dream this visit (`shared_dream` above), standing
  # in the glade (our own last-known position), once per UTC day (the day's ledger row,
  # `Server.MoonHollow.gift_correlation/2`). A few coins, and the Moon-Hollow goes into our Dream-book. We get
  # `moon_gift_ok` (the coins, our balance) or `moon_gift_refused` ("no_hollow", "no_dream", "away", "given",
  # "too_soon"). Each dreamer takes their own: nobody has to arrive together.
  def handle_in("moon_gift", _payload, socket) do
    %{user_id: user_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    cfg = Server.MoonHollow.config(get_in(definition.spec, ["core"]))

    verdict =
      if Server.MoonHollow.allow?(Map.get(socket.assigns, :last_moon_gift), now),
        do: Server.MoonHollow.judge(cfg, my_position(socket), Map.get(socket.assigns, :shared_dreamt, false)),
        else: {:error, "too_soon"}

    case verdict do
      {:error, reason} ->
        push(socket, "moon_gift_refused", %{reason: reason})

      :ok ->
        day = Server.DreamAlmanac.today()
        cid = Server.MoonHollow.gift_correlation(user_id, day)
        {:ok, _} = Server.DreamBook.press(user_id, Server.MoonHollow.hollow_page())

        cond do
          Economy.granted?(user_id, cid) ->
            push(socket, "moon_gift_refused", %{reason: "given"})

          cfg.coins <= 0 ->
            push(socket, "moon_gift_ok", %{amount: 0, balance: Economy.balance(user_id, @shop_currency)})

          true ->
            balance =
              case Economy.grant_currency(user_id, @shop_currency, cfg.coins,
                     txn_type: "reward",
                     context: %{"source" => "moon_gift", "day" => day},
                     correlation_id: cid
                   ) do
                {:ok, b} -> b
                {:error, _} -> Economy.balance(user_id, @shop_currency)
              end

            push(socket, "moon_gift_ok", %{amount: cfg.coins, balance: balance})
        end
    end

    {:noreply, assign(socket, :last_moon_gift, now)}
  end

  # A DREAM THAT STAYS (Dozewood's Odd Nights, issue #190): our shared dream has finished. Honoured only after a shared
  # dream the server noted this visit (`shared_dream` above), once per such dream: the forest keeps a trace of it for
  # everyone in the world, a whale of paper lanterns swimming over the wood for a while (`Server.DreamStays`). A new one
  # is broadcast (`dream_stays`, its start and end on the server's wall clock); while one is still swimming nothing
  # changes. Nothing comes back when it's refused.
  def handle_in("dream_ended", _payload, socket) do
    %{world_id: world_id} = socket.assigns

    if Map.get(socket.assigns, :dream_pending, false) do
      case Server.DreamStays.stay(world_id) do
        {:new, {start, until}} -> broadcast!(socket, "dream_stays", %{start: start, until: until})
        {:keep, _} -> :ok
      end

      {:noreply, assign(socket, :dream_pending, false)}
    else
      {:noreply, socket}
    end
  end

  # AN ODD NIGHT NOTICED (Dozewood's Odd Nights, issue #190): on an odd night we saw something (the Sleepwalker, a lamp
  # hanging from the ground). The server can't see what we saw, but it can check that today IS an odd night
  # (`Server.OddNights.kind/2`, the same pure date function as the client's) in a world that has them. The night goes into
  # our Dream-book as a page ("odd:<day>", so one a day at most), and the quiet thread grows by one line: we get
  # `odd_night_noted` (the line, how many) only when it's new. Nothing at all otherwise.
  def handle_in("odd_night_seen", _payload, socket) do
    %{user_id: user_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    day = Server.DreamAlmanac.today()

    cond do
      Server.OddNights.config(get_in(definition.spec, ["core"])) == nil -> {:noreply, socket}
      not Server.OddNights.allow?(Map.get(socket.assigns, :last_odd_seen), now) -> {:noreply, socket}
      Server.OddNights.kind(day, Server.OddNights.force()) == nil -> {:noreply, assign(socket, :last_odd_seen, now)}
      true ->
        note_odd_night(socket, user_id, day)
        {:noreply, assign(socket, :last_odd_seen, now)}
    end
  end

  # THE SLEEPWALKER's GIFT (Dozewood's Odd Nights): where it rested, it left something when it moved on. Honoured only on
  # a Sleepwalker night, standing at one of its resting places (our own last-known position), once per UTC day (the day's
  # ledger row, `Server.OddNights.gift_correlation/2`). A few coins, and the night goes into our Dream-book like any
  # noticed odd night (the line comes back with it when it's new). We get `sleepwalker_gift_ok` (the coins, our balance,
  # the thread's new line or "") or `sleepwalker_gift_refused` ("no_walker", "not_tonight", "away", "given", "too_soon").
  def handle_in("sleepwalker_gift", payload, socket) do
    %{user_id: user_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    day = Server.DreamAlmanac.today()
    cfg = Server.OddNights.config(get_in(definition.spec, ["core"]))
    kind = Server.OddNights.kind(day, Server.OddNights.force())

    verdict =
      if Server.OddNights.allow?(Map.get(socket.assigns, :last_walker_gift), now),
        do: Server.OddNights.judge_gift(cfg, kind, Map.get(payload, "rest"), my_position(socket)),
        else: {:error, "too_soon"}

    case verdict do
      {:error, reason} ->
        push(socket, "sleepwalker_gift_refused", %{reason: reason})

      :ok ->
        cid = Server.OddNights.gift_correlation(user_id, day)

        if Economy.granted?(user_id, cid) do
          push(socket, "sleepwalker_gift_refused", %{reason: "given"})
        else
          balance =
            if cfg.coins > 0 do
              case Economy.grant_currency(user_id, @shop_currency, cfg.coins,
                     txn_type: "reward",
                     context: %{"source" => "sleepwalker_gift", "day" => day},
                     correlation_id: cid
                   ) do
                {:ok, b} -> b
                {:error, _} -> Economy.balance(user_id, @shop_currency)
              end
            else
              Economy.balance(user_id, @shop_currency)
            end

          {line, n} = odd_night_page(user_id, day)
          push(socket, "sleepwalker_gift_ok", %{amount: cfg.coins, balance: balance, line: line || "", n: n})
        end
    end

    {:noreply, assign(socket, :last_walker_gift, now)}
  end

  # PRESS a flower into the DREAM-BOOK (Dozewood's Deep Night, issue #189). `from` "moon" (the default): one of the
  # moon-flowers that come out at deep night; the server can't see the night (it's on your screen), so it checks the
  # kind is one of TODAY's four (`Server.MoonFlowers`, the same pure date function as the client's) and that you stand
  # by its spot (our own last-known position). `from` "garden": an open Night Garden flower of that kind, by you. We
  # get `flower_pressed` (the kind, where from, whether it's a new page, how many of the moon-flowers the book holds
  # and of how many, and `complete` the moment the last of them goes in), or `flower_refused` with a reason
  # ("no_flower", "closed", "away", "too_soon"). Pressing takes nothing from the world: the flower stays for others.
  def handle_in("press_flower", %{"kind" => kind} = payload, socket) when is_binary(kind) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    from = if payload["from"] == "garden", do: "garden", else: "moon"
    core = get_in(definition.spec, ["core"])
    moon = Server.MoonFlowers.config(core)

    verdict =
      cond do
        not Server.MoonFlowers.allow?(Map.get(socket.assigns, :last_press), now) ->
          {:error, "too_soon"}

        from == "moon" ->
          Server.MoonFlowers.judge(moon, kind, Server.DreamAlmanac.today(), my_position(socket))

        true ->
          case Server.Garden.bed(core) do
            nil ->
              {:error, "no_flower"}

            bed ->
              t = Server.Garden.timing()
              clock = System.system_time(:millisecond)

              open =
                for p <- Server.GardenBed.snapshot(world_id), Server.Garden.stage(p.at, clock, t) == :open, do: p

              Server.MoonFlowers.judge_garden(bed.spots, open, kind, my_position(socket), Server.Garden.reach())
          end
      end

    case verdict do
      :ok ->
        {:ok, fresh} = Server.DreamBook.press(user_id, Server.MoonFlowers.page(from, kind))
        count = Server.MoonFlowers.pressed_count(moon, Server.DreamBook.pages(user_id))
        of = if moon, do: length(moon.kinds), else: 0

        push(socket, "flower_pressed", %{
          kind: kind,
          from: from,
          new: fresh == :new,
          moon: count,
          of: of,
          complete: fresh == :new and from == "moon" and of > 0 and count == of
        })

      {:error, reason} ->
        push(socket, "flower_refused", %{kind: kind, from: from, reason: reason})
    end

    {:noreply, assign(socket, :last_press, now)}
  end

  # ── DOZEWOOD: drowse-tea (Server.Tea, issue #182) ──

  # BREW a cup at the kettle over the Hollow Fire: only in a world with one (`hangout.tea`), standing near it (our
  # own last-known position), at a calm pace. One ledgered transaction (the herbs consumed, the cup granted and put
  # on the hotbar). We get `tea_brewed` (cups now held, the herbs that went in) then the fresh `inventory` and
  # `hotbar`, or `tea_refused` with act "brew" and a reason ("no_kettle", "away", "too_soon", "not_enough").
  def handle_in("brew_tea", _payload, socket) do
    %{user_id: user_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    kettle = Server.Tea.kettle(get_in(definition.spec, ["core"]))

    result =
      with true <- kettle != nil || {:error, :no_kettle},
           true <- Server.Tea.allow?(:brew, Map.get(socket.assigns, :last_brew), now) || {:error, :too_soon},
           true <- Server.Tea.at_kettle?(kettle, my_position(socket)) || {:error, :away} do
        Server.Tea.brew(user_id, kettle.per_cup, Server.Tea.ingredient_ids(kettle.ingredients))
      end

    case result do
      {:ok, out} ->
        push(socket, "tea_brewed", out)
        push(socket, "inventory", inventory_snapshot(user_id))
        push(socket, "hotbar", %{slots: Hotbar.slots(user_id)})
        {:noreply, assign(socket, :last_brew, now)}

      {:error, reason} ->
        push(socket, "tea_refused", %{act: "brew", reason: to_string(reason)})
        {:noreply, socket}
    end
  end

  # SIP a drink (the sink), in any world: the client offers it only while you sit. The payload's `item` names which
  # (a drink's key: "drowse_tea", the default, or a world's own drink such as Lingerlong's; `Server.Tea.drink_id/1`).
  # We get `tea_sipped` (left, item) then the fresh `inventory` and `hotbar`; everyone ELSE in the world gets `sipped`
  # (who, item), so they see the steam or the glass. Refused: `tea_refused` with act "sip" ("too_soon", "not_enough").
  def handle_in("sip_tea", payload, socket) do
    user_id = socket.assigns.user_id
    now = System.monotonic_time(:millisecond)
    key = if is_map(payload) and is_binary(payload["item"]) and payload["item"] != "", do: payload["item"], else: "drowse_tea"

    result =
      with true <- Server.Tea.allow?(:sip, Map.get(socket.assigns, :last_sip), now) || {:error, :too_soon},
           id when is_integer(id) <- Server.Tea.drink_id(key) || {:error, :not_enough} do
        Server.Tea.sip(user_id, id)
      end

    case result do
      {:ok, left} ->
        push(socket, "tea_sipped", %{left: left, item: key})
        push(socket, "inventory", inventory_snapshot(user_id))
        push(socket, "hotbar", %{slots: Hotbar.slots(user_id)})
        broadcast_from!(socket, "sipped", %{by: user_id, item: key})
        {:noreply, assign(socket, :last_sip, now)}

      {:error, reason} ->
        push(socket, "tea_refused", %{act: "sip", reason: to_string(reason)})
        {:noreply, socket}
    end
  end

  # POUR someone a cup (their card's "Pour them a cup"): someone else in this world, standing near us (both
  # positions the server's own), with no block either way. One ledgered transaction, the cup going onto their
  # hotbar. We get `tea_given` (who, their name, cups we have left) then our `inventory` and `hotbar`; they get
  # `tea_poured` (who from, our name) then theirs. Refused: `tea_refused` with act "give" ("self", "not_here",
  # "away", "blocked", "too_soon", "not_enough").
  def handle_in("give_tea", %{"to" => to}, socket) when is_binary(to) do
    %{user_id: user_id, world_id: world_id} = socket.assigns
    now = System.monotonic_time(:millisecond)
    snapshot = World.snapshot(world_id)
    to_p = snapshot |> Map.get(to, %{}) |> Map.get("p")

    result =
      with true <- to != user_id || {:error, :self},
           true <- Map.has_key?(Presence.list(socket), to) || {:error, :not_here},
           true <- not Friends.blocked_either_way?(user_id, to) || {:error, :blocked},
           true <- Server.Tea.allow?(:give, Map.get(socket.assigns, :last_give), now) || {:error, :too_soon},
           true <- Server.Tea.near?(my_position(socket), to_p, Server.Tea.give_reach()) || {:error, :away} do
        Server.Tea.give(user_id, to)
      end

    case result do
      {:ok, left} ->
        push(socket, "tea_given", %{to: to, name: Profiles.name(to), left: left})
        push(socket, "inventory", inventory_snapshot(user_id))
        push(socket, "hotbar", %{slots: Hotbar.slots(user_id)})
        Friends.notify(to, {:tea_poured, user_id, Map.get(socket.assigns, :name, "a wanderer")})
        {:noreply, assign(socket, :last_give, now)}

      {:error, reason} ->
        push(socket, "tea_refused", %{act: "give", reason: to_string(reason)})
        {:noreply, socket}
    end
  end

  # ── THE WORLD KIT (docs/world-kit.md) ──

  # A DAILY FIND (Server.DailyFinds): something small waiting at one of today's spots of a find the world's spec
  # declares (`hangout.daily_finds`), worth a few coins and/or one of the world's items once a UTC day. Honoured only
  # for a find here, at a spot that is live today, standing at it (our own last-known position), once per day (the
  # day's ledger row, `Server.DailyFinds.correlation/5`), at a calm pace. We get `daily_find_ok` (key, spot, coins,
  # item, count, balance) then our `inventory` when an item came, or `daily_find_refused` (key, spot, reason:
  # "no_find", "not_today", "away", "given", "too_soon").
  def handle_in("daily_find", %{"key" => key, "spot" => spot}, socket) when is_binary(key) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    now = System.monotonic_time(:millisecond)
    day = Server.DayClock.today()
    find = Server.DailyFinds.find(Server.DailyFinds.config(get_in(definition.spec, ["core"])), key)
    spot = if is_integer(spot), do: spot, else: -1

    verdict =
      if Server.DailyFinds.allow?(Map.get(socket.assigns, :last_daily_find), now),
        do: Server.DailyFinds.judge(find, spot, day, my_position(socket)),
        else: {:error, "too_soon"}

    with :ok <- verdict,
         cid = Server.DailyFinds.correlation(user_id, world_id, find, day, spot),
         {:ok, paid} <-
           Server.DailyFinds.claim(user_id, find, cid, @shop_currency, %{"key" => key, "spot" => spot, "day" => day}) do
      push(socket, "daily_find_ok", Map.merge(paid, %{key: key, spot: spot}))
      if paid.item, do: push(socket, "inventory", inventory_snapshot(user_id))
    else
      {:error, :given} -> push(socket, "daily_find_refused", %{key: key, spot: spot, reason: "given"})
      {:error, reason} when is_binary(reason) -> push(socket, "daily_find_refused", %{key: key, spot: spot, reason: reason})
      {:error, _} -> push(socket, "daily_find_refused", %{key: key, spot: spot, reason: "no_find"})
    end

    {:noreply, assign(socket, :last_daily_find, now)}
  end

  # A WORLD'S OWN EVENT (Server.WorldHook): `w:<name>` goes to the hook module this world's spec names (its core's
  # `world_id`), which answers with actions (push / broadcast / broadcast_from / state). Nothing at all in a world
  # without a hook, or for a malformed name.
  def handle_in("w:" <> event, payload, socket) do
    hook = Server.WorldHook.for_core(get_in(socket.assigns.definition.spec, ["core"]))

    if hook != nil and Server.WorldHook.valid_event?(event) and is_map(payload) do
      {:noreply, run_hook_actions(socket, hook.handle(event, payload, hook_ctx(socket)))}
    else
      {:noreply, socket}
    end
  end

  # AN ITEM'S OWN EVENT (Server.ItemHook): `i:<use>:<name>` goes to the module for that kind of use, in any world. Its
  # actions are a world hook's, and what it pushes goes out under the same prefix.
  def handle_in("i:" <> rest, payload, socket) do
    case Server.ItemHook.parse(rest) do
      {hook, name, event} when is_map(payload) ->
        {:noreply, run_hook_actions(socket, hook.handle(event, payload, hook_ctx(socket, {:item, name})), {:item, name})}

      _ ->
        {:noreply, socket}
    end
  end

  # THE SHOPS (Server.Shops): look at one (`shop_open` -> `shop`), buy or have something made (`shop_buy` -> `shop_done`),
  # sell to it (`shop_sell` -> `sold`, as the fishmonger answers). Only at its counter, and only while its keeper is in;
  # otherwise `shop_refused` with a reason.
  def handle_in("shop_open", %{"shop" => id}, socket) when is_binary(id) do
    case shop_here(socket, id) do
      {:ok, shop} -> push(socket, "shop", Server.Shops.view(socket.assigns.user_id, shop))
      {:error, reason} -> push(socket, "shop_refused", %{shop: id, reason: to_string(reason)})
    end

    {:noreply, socket}
  end

  def handle_in("shop_buy", %{"shop" => id, "entry" => entry} = payload, socket) when is_binary(id) and is_binary(entry) do
    user_id = socket.assigns.user_id

    with {:ok, shop} <- shop_here(socket, id),
         {:ok, done} <- Server.Shops.buy(user_id, shop, entry, Map.get(payload, "n", 1)) do
      push(socket, "shop_done", Map.merge(done, %{shop: id, entry: entry}))
      push(socket, "inventory", inventory_snapshot(user_id))
      push(socket, "hotbar", %{slots: Hotbar.slots(user_id)})
      if done.unlock, do: push(socket, "look_unlocks", %{unlocks: Server.Look.unlocks(user_id)})
      push(socket, "shop", Server.Shops.view(user_id, shop))
    else
      {:error, reason} -> push(socket, "shop_refused", %{shop: id, entry: entry, reason: to_string(reason)})
    end

    {:noreply, socket}
  end

  def handle_in("shop_sell", %{"shop" => id, "item_def_id" => raw} = payload, socket) when is_binary(id) do
    user_id = socket.assigns.user_id

    quantity =
      case Map.get(payload, "quantity") do
        "all" -> :all
        n when is_integer(n) and n > 0 -> n
        _ -> 1
      end

    with {:ok, shop} <- shop_here(socket, id),
         {:ok, item} <- parse_item_def_id(raw),
         {:ok, sale} <- Server.Shops.sell(user_id, shop, item, quantity) do
      push(socket, "sold", Map.put(sale, :currency, @shop_currency))
      push(socket, "inventory", inventory_snapshot(user_id))
    else
      :error -> push(socket, "shop_refused", %{shop: id, reason: "not_bought_here"})
      {:error, reason} -> push(socket, "shop_refused", %{shop: id, reason: to_string(reason)})
    end

    {:noreply, socket}
  end

  # Put something you own in slot `slot` of the hotbar (from the bag), or empty the slot (no item). If it was in another
  # slot, the two change places.
  def handle_in("hotbar_put", %{"slot" => slot} = payload, socket) when is_integer(slot) do
    user_id = socket.assigns.user_id
    item = payload["item_def_id"]

    if item == nil or (is_integer(item) and Economy.owned_quantity(user_id, item) > 0),
      do: push(socket, "hotbar", %{slots: Hotbar.put(user_id, slot, item)})

    {:noreply, socket}
  end

  # ── LINGERLONG: the wishing fountain (Server.Wishes) ──
  # A WISH: toss a coin into the fountain. Only in a world whose spec has a `fountain`, only standing by it (the
  # server's own last-known position for us), at most once per Wishes.min_gap_ms. One coin if we have one, free
  # if not. We get `wish_ok` (the new count, whether it cost a coin, our balance); everyone else gets a tiny
  # `wished` (who, the new count, paid), capped per world per second so a crowd stays cheap (Wishes.relay?).
  # Refusals: `wish_refused` with "no_fountain", "away" or "too_soon".
  def handle_in("wish", _payload, socket) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    fountain = Server.Wishes.fountain(get_in(definition.spec, ["core"]))
    now = System.monotonic_time(:millisecond)

    cond do
      fountain == nil ->
        push(socket, "wish_refused", %{reason: "no_fountain"})
        {:noreply, socket}

      not Server.Wishes.allow?(Map.get(socket.assigns, :last_wish), now) ->
        push(socket, "wish_refused", %{reason: "too_soon"})
        {:noreply, socket}

      not Server.Wishes.near?(fountain, my_position(socket)) ->
        push(socket, "wish_refused", %{reason: "away"})
        {:noreply, socket}

      true ->
        %{n: n, paid: paid, balance: balance} = Server.Wishes.wish(user_id, world_id)
        push(socket, "wish_ok", %{n: n, paid: paid, balance: balance})

        if Server.Wishes.relay?(world_id, System.system_time(:millisecond)),
          do: broadcast_from!(socket, "wished", %{by: user_id, n: n, paid: paid})

        {:noreply, assign(socket, :last_wish, now)}
    end
  end

  # Set our look (the rig's, docs/player-appearance-design.md "Player revamp"). The server cleans it by the rules
  # (Server.Look: unknown choices and bad colours fall back, sliders clamp, a locked kind or style needs its unlock),
  # stores it, answers with the look as kept, and shows that to everyone here.
  def handle_in("set_look", %{"look" => look}, socket) do
    case Server.Look.put(socket.assigns.user_id, look) do
      {:ok, kept} ->
        push(socket, "look", %{look: kept})
        Server.Milestones.log(:look_made, socket.assigns.user_id)

        {:ok, _ref} =
          Presence.update(socket, socket.assigns.user_id, fn meta ->
            Map.update(meta, :identity, %{"look" => kept}, &Map.put(&1, "look", kept))
          end)

        {:noreply, assign(socket, :look, kept)}

      {:error, _} ->
        push(socket, "look", %{look: socket.assigns.look, failed: true})
        {:noreply, socket}
    end
  end

  def handle_in("save", payload, socket) do
    Saves.store(socket.assigns.user_id, payload["companion"])

    # The newcomer's path, as the server sees it: the first save that says the companion was met.
    met = companion_met?(payload["companion"])
    if met and not Map.get(socket.assigns, :met, true), do: Server.Milestones.log(:companion_met, socket.assigns.user_id)
    {:noreply, assign(socket, :met, met)}
  end

  # ── Fishing (the pilot usable item; Server.Fishing has the rules) ──

  # Take the starter rod off its post in the Vale. Honoured only while we stand at a prop that gives a rod
  # (`"gives": "rod"`), and only once: a player who already owns a rod is told so (`new: false`) and gets
  # nothing more. A new rod drops into the first free hotbar slot. Answers `rod_taken`, then the fresh
  # `inventory` and `hotbar`.
  def handle_in("take_rod", _payload, socket) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    core = get_in(definition.spec, ["core"]) || %{}
    pos = World.snapshot(world_id) |> Map.get(user_id, %{}) |> Map.get("p")

    cond do
      not Fishing.at_rod_post?(core, pos) ->
        push(socket, "rod_taken", %{ok: false, new: false})

      Economy.owned_quantity(user_id, Fishing.rod_id()) > 0 ->
        push(socket, "rod_taken", %{ok: true, new: false})
        push(socket, "hotbar", %{slots: Hotbar.place(user_id, Fishing.rod_id())})

      true ->
        {:ok, _item} =
          Economy.grant_item(user_id, Fishing.rod_id(), txn_type: "grant", context: %{"source" => "rod_post"})

        push(socket, "rod_taken", %{ok: true, new: true})
        push(socket, "inventory", inventory_snapshot(user_id))
        push(socket, "hotbar", %{slots: Hotbar.place(user_id, Fishing.rod_id())})
    end

    {:noreply, socket}
  end

  # Cast. Honoured only with a rod in our inventory, in a world that allows fishing, and not too soon
  # after the last cast. The server rolls what's on the line and when it bites and keeps both to itself;
  # the client is told only the wait and how hard the timing ring is (`fish_hooked`). Refused casts get
  # `fish_refused` with a reason the client can say gently. The payload may name the rod in hand (`rod`,
  # used only if it's ours) and say the bobber is out past the old rod's reach (`far`); Server.Tackle has
  # what rods, bait and effects do to the odds.
  def handle_in("cast", payload, socket) do
    %{user_id: user_id, definition: definition} = socket.assigns
    core = get_in(definition.spec, ["core"]) || %{}
    now = System.monotonic_time(:millisecond)
    last = Map.get(socket.assigns, :last_cast)

    cond do
      not Fishing.allowed?(core) ->
        push(socket, "fish_refused", %{reason: "no_fishing"})
        {:noreply, socket}

      # A world that says where you can fish (its `fishing.holes`: Drifthallow's holes in the ice): only there.
      not Fishing.at_hole?(core, World.snapshot(socket.assigns.world_id) |> Map.get(user_id, %{}) |> Map.get("p")) ->
        push(socket, "fish_refused", %{reason: "no_water"})
        {:noreply, socket}

      last != nil and now - last < Fishing.min_cast_gap_ms() ->
        push(socket, "fish_refused", %{reason: "too_soon"})
        {:noreply, socket}

      true ->
        case Server.Tackle.rod(user_id, payload["rod"]) do
          :none ->
            push(socket, "fish_refused", %{reason: "no_rod"})
            {:noreply, socket}

          {:ok, rod} ->
            {bait, line} = Server.Tackle.spend_bait(user_id)
            mods = Server.Tackle.mods(user_id, rod, bait, payload["far"] == true, System.system_time(:millisecond))
            haul = Fishing.roll(:rand.uniform(), Server.Tackle.weigh(Fishing.catches_for(core), mods))
            wait = Fishing.wait_ms(:rand.uniform())
            push(socket, "fish_hooked", Server.Tackle.tune(Fishing.hook_payload(haul, wait), rod, user_id))
            if line, do: push(socket, "i:bait:line", line)

            {:noreply,
             assign(socket, %{last_cast: now, fish_hook: %{id: haul.id, haul: haul, cast_at: now, wait_ms: wait}})}
        end
    end
  end

  # Reel in. `landed` is whether the timing ring was tapped in time (the client plays the ring). The hook
  # is used up either way. A landed reel after the bite and before the ring could have run out grants the
  # catch into our inventory (`fish_caught`, then the fresh `inventory`); anything else lets it go
  # (`fish_escaped`), which is never a loss, just "next time".
  def handle_in("reel", payload, socket) do
    %{user_id: user_id} = socket.assigns
    now = System.monotonic_time(:millisecond)
    hook = Map.get(socket.assigns, :fish_hook)
    landed = Map.get(payload, "landed") == true
    socket = assign(socket, :fish_hook, nil)

    with %{id: id, cast_at: cast_at, wait_ms: wait} <- hook,
         true <- landed,
         true <- Fishing.reel_in_time?(cast_at, wait, now),
         %{} = haul <- Map.get(hook, :haul) || Fishing.find_catch(id),
         {:ok, _stack} <-
           Economy.grant_stack(user_id, id, 1, txn_type: "reward", context: %{"source" => "fishing"}) do
      push(socket, "fish_caught", Fishing.caught_payload(haul, Economy.owned_quantity(user_id, id)))
      push(socket, "inventory", inventory_snapshot(user_id))
    else
      _ -> push(socket, "fish_escaped", %{})
    end

    {:noreply, socket}
  end

  # Sell catches to the fish buyer (step 2). Honoured only while we stand at a stall that buys fish (the
  # bazaar's fishmonger), for what it buys (common fish and materials, never rare fish), one or `"all"`.
  # The sale is one ledgered transaction (Economy.sell); the answer is `sold` (what went, what it paid, the
  # new balance) then the fresh `inventory`, or `sell_failed` with a reason.
  def handle_in("sell", %{"item_def_id" => raw_id} = payload, socket) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    core = get_in(definition.spec, ["core"]) || %{}
    pos = World.snapshot(world_id) |> Map.get(user_id, %{}) |> Map.get("p")

    quantity =
      case Map.get(payload, "quantity") do
        "all" -> :all
        n when is_integer(n) and n > 0 -> n
        _ -> :bad
      end

    result =
      with {:ok, item_def_id} <- parse_item_def_id(raw_id),
           true <- quantity != :bad || {:error, :bad_quantity},
           true <- Fishing.at_fish_buyer?(core, pos) || {:error, :not_at_buyer} do
        Economy.sell(user_id, item_def_id, quantity, categories: Fishing.buyer_categories())
      else
        :error -> {:error, :bad_item}
        {:error, _} = err -> err
      end

    case result do
      {:ok, sale} ->
        push(socket, "sold", Map.put(sale, :currency, @shop_currency))
        push(socket, "inventory", inventory_snapshot(user_id))

      {:error, reason} ->
        push(socket, "sell_failed", %{item_def_id: raw_id, reason: to_string(reason)})
    end

    {:noreply, socket}
  end

  # CRAFT at the tinker (Server.Crafting). Honoured only while we stand at a stall that crafts; the craft
  # is one ledgered transaction (materials consumed, fee paid, the item made and put on the hotbar). The
  # answer is `crafted` (with the new balance), then the fresh `inventory` and `hotbar`; or `craft_failed`.
  def handle_in("craft", %{"recipe" => recipe_id}, socket) when is_binary(recipe_id) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    core = get_in(definition.spec, ["core"]) || %{}
    pos = World.snapshot(world_id) |> Map.get(user_id, %{}) |> Map.get("p")

    if Server.Crafting.at_crafter?(core, pos) do
      case Server.Crafting.craft(user_id, recipe_id) do
        {:ok, made} ->
          push(socket, "crafted", made)
          push(socket, "inventory", inventory_snapshot(user_id))
          push(socket, "hotbar", %{slots: Hotbar.slots(user_id)})

        {:error, reason} ->
          push(socket, "craft_failed", %{recipe: recipe_id, reason: to_string(reason)})
      end
    else
      push(socket, "craft_failed", %{recipe: recipe_id, reason: "not_at_crafter"})
    end

    {:noreply, socket}
  end

  # A FIREFLY comes down into the jar (the glades by Steamhollow's and Underroot's secrets). Honoured only while we stand at a firefly jar in
  # this world, and only if we aren't already carrying one (one at a time; it goes into a lantern, then
  # another can come). Answers `firefly_caught` then the `inventory`, or `firefly_refused`.
  def handle_in("catch_firefly", _payload, socket) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    core = get_in(definition.spec, ["core"]) || %{}
    pos = World.snapshot(world_id) |> Map.get(user_id, %{}) |> Map.get("p")
    cond do
      not Server.Crafting.at_firefly_jar?(core, pos) ->
        push(socket, "firefly_refused", %{reason: "no_jar"})

      not Server.Crafting.firefly_room?(user_id) ->
        push(socket, "firefly_refused", %{reason: "have_one"})

      true ->
        id = Server.Crafting.firefly_id()
        {:ok, _} = Economy.grant_stack(user_id, id, 1, txn_type: "gather", context: %{"source" => "firefly_jar"})
        push(socket, "firefly_caught", %{count: Economy.owned_quantity(user_id, id)})
        push(socket, "inventory", inventory_snapshot(user_id))
    end

    {:noreply, socket}
  end

  # ── Home building: chopping trees, picking things up, and the carpenter (Server.Harvest, Server.House) ──

  # Start chopping tree `index` (only needed while a chop takes time, `chop_ms` > 0): remember which tree and
  # when, so the `chop` that follows is honoured only once that long has passed.
  def handle_in("chop_start", %{"tree" => index}, socket) when is_integer(index) do
    {:noreply,
     assign(
       socket,
       :chop_started,
       {Server.Harvest.tree_node(index), System.monotonic_time(:millisecond)}
     )}
  end

  # Chop down tree `index` of this world's spec. Honoured only with an axe in our inventory, in a world that
  # allows chopping, for a tree that's wood, within reach, and still standing (and, while chops take time,
  # long enough after `chop_start`). The tree is down for everyone (`harvested`, broadcast) until it grows
  # back; we get the wood (`harvest_got`, then the fresh `inventory`), or `harvest_refused` with a reason.
  def handle_in("chop", %{"tree" => index}, socket) when is_integer(index) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    core = get_in(definition.spec, ["core"]) || %{}
    pos = World.snapshot(world_id) |> Map.get(user_id, %{}) |> Map.get("p")
    node = Server.Harvest.tree_node(index)
    now = System.monotonic_time(:millisecond)

    result =
      with true <-
             Economy.owned_quantity(user_id, Server.Harvest.axe_id()) > 0 || {:error, :no_axe},
           {:ok, _tree} <- Server.Harvest.check_tree(core, index, pos),
           true <-
             Server.Harvest.chop_ripe?(Map.get(socket.assigns, :chop_started), node, now) ||
               {:error, :not_yet},
           :ok <- Server.Harvest.take(world_id, node, Server.Harvest.tree_regrow_ms()) do
        n = Server.Harvest.wood_for(user_id)

        {:ok, _} =
          Economy.grant_stack(user_id, Server.Harvest.wood_id(), n,
            txn_type: "gather",
            context: %{"source" => "tree"}
          )

        broadcast!(socket, "harvested", %{
          id: node,
          left_ms: Server.Harvest.tree_regrow_ms(),
          by: user_id
        })

        {:ok, Server.Harvest.wood_id(), n}
      end

    harvest_answer(socket, node, result)
    {:noreply, assign(socket, :chop_started, nil)}
  end

  # Pick up a loose thing lying about (a world spec's `pickups`: the Riverbank's stones and driftwood). Nothing
  # needed in hand; honoured within reach of one that's still there. Gone for everyone until it comes back.
  def handle_in("gather", %{"id" => id}, socket) when is_binary(id) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    core = get_in(definition.spec, ["core"]) || %{}
    pos = World.snapshot(world_id) |> Map.get(user_id, %{}) |> Map.get("p")

    result =
      with {:ok, p} <- Server.Harvest.check_pickup(core, id, pos),
           item when is_integer(item) <-
             Server.Harvest.pickup_item(core, p["kind"]) || {:error, :no_pickup},
           regrow = Server.Harvest.pickup_regrow_ms(p),
           :ok <- Server.Harvest.take(world_id, id, regrow) do
        {:ok, _} =
          Economy.grant_stack(user_id, item, 1,
            txn_type: "gather",
            context: %{"source" => "pickup"}
          )

        broadcast!(socket, "harvested", %{
          id: id,
          left_ms: regrow,
          by: user_id
        })

        {:ok, item, 1}
      end

    harvest_answer(socket, id, result)
    {:noreply, socket}
  end

  # Ask the carpenter to build our house (Server.House): only while we stand at her stall. One transaction
  # (the wood and coins taken, the house started). Answers `house_commissioned` (the house's status and our
  # new balance) then the fresh `inventory`, or `house_refused` with a reason.
  def handle_in("commission_house", _payload, socket) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    core = get_in(definition.spec, ["core"]) || %{}
    pos = World.snapshot(world_id) |> Map.get(user_id, %{}) |> Map.get("p")

    if Server.House.at_carpenter?(core, pos) do
      case Server.House.commission(user_id) do
        {:ok, %{status: status, balance: balance}} ->
          push(socket, "house_commissioned", %{
            house: status,
            balance: balance,
            currency: @shop_currency
          })

          push(socket, "inventory", inventory_snapshot(user_id))

        {:error, reason} ->
          push(socket, "house_refused", %{reason: to_string(reason)})
      end
    else
      push(socket, "house_refused", %{reason: "not_at_carpenter"})
    end

    {:noreply, socket}
  end

  # The fish TANK at home (step 3; Server.Tank). Only the owner, standing in their own home, changes it:
  # `tank_put` moves one of their rare fish from their inventory into it, `tank_take` moves the fish at
  # `index` back. Everyone in the home sees the new contents (`tank`, broadcast); the owner also gets
  # their fresh `inventory`. Refusals answer `tank_failed` with a reason.
  def handle_in("tank_put", %{"item_def_id" => raw_id}, socket) do
    tank_change(socket, fn user_id ->
      case parse_item_def_id(raw_id) do
        {:ok, id} -> Server.Tank.put(user_id, id)
        :error -> {:error, :not_rare}
      end
    end)
  end

  def handle_in("tank_take", %{"index" => index}, socket) when is_integer(index) do
    tank_change(socket, fn user_id -> Server.Tank.take(user_id, index) end)
  end

  # Claim the reward for finishing the riverbank salamander hunt. The client reports how many of the
  # ten it found; the SERVER decides the payout (see @hunt_rewards), mints it, and confirms the new
  # balance — the same server-authoritative discipline as `buy`. The grant is honoured only in a world
  # that actually carries the hunt, so the reward can't be claimed from the Vale or the bazaar.
  # ── Ohmstead's ribbon boards (Server.Circuit): shared by everyone in the world ──

  # Our companion has reached a node: run the ribbon there. The rules are the server's (Circuit.Board); the
  # result goes to everyone (`circuit`). If that closes an Arcade board, everyone who laid part of it is paid.
  def handle_in("circuit_run", %{"board" => board_id, "node" => node}, socket)
      when is_binary(board_id) and is_integer(node) do
    %{world_id: world_id, user_id: user_id, definition: definition} = socket.assigns
    circuits = Server.Circuit.config(get_in(definition.spec, ["core"]))

    case circuits && Server.Circuit.run(world_id, circuits, board_id, node, user_id) do
      {:ok, view, :extended} ->
        broadcast!(socket, "circuit", view)

      {:ok, view, {:closed, info}} ->
        broadcast!(socket, "circuit", view)
        pay_circuit(circuits, board_id, info)

      {:error, reason} ->
        push(socket, "circuit_refused", %{board: board_id, node: node, reason: to_string(reason)})

      nil ->
        :ok
    end

    {:noreply, socket}
  end

  # Wind the ribbon back to a lit node (naming its head takes one node off).
  def handle_in("circuit_wind", %{"board" => board_id, "node" => node}, socket)
      when is_binary(board_id) and is_integer(node) do
    %{world_id: world_id, definition: definition} = socket.assigns
    circuits = Server.Circuit.config(get_in(definition.spec, ["core"]))

    case circuits && Server.Circuit.wind(world_id, circuits, board_id, node) do
      {:ok, view} -> broadcast!(socket, "circuit", view)
      {:error, reason} -> push(socket, "circuit_refused", %{board: board_id, node: node, reason: to_string(reason)})
      nil -> :ok
    end

    {:noreply, socket}
  end

  # Put the whole ribbon out (a Call): only someone who laid part of it may.
  def handle_in("circuit_clear", %{"board" => board_id}, socket) when is_binary(board_id) do
    %{world_id: world_id, user_id: user_id, definition: definition} = socket.assigns
    circuits = Server.Circuit.config(get_in(definition.spec, ["core"]))

    case circuits && Server.Circuit.clear(world_id, circuits, board_id, user_id) do
      {:ok, view} -> broadcast!(socket, "circuit", view)
      _ -> :ok
    end

    {:noreply, socket}
  end

  def handle_in("hunt_complete", %{"found" => found}, socket) when is_integer(found) do
    user_id = socket.assigns.user_id
    amount = if pays_again?(user_id, "salamander_hunt"), do: hunt_reward_amount(socket.assigns.definition, found), else: 0

    balance =
      if amount > 0 do
        case Economy.grant_currency(user_id, @shop_currency, amount,
               txn_type: "reward",
               context: %{"source" => "salamander_hunt", "found" => found}) do
          {:ok, new_balance} -> new_balance
          {:error, _reason} -> Economy.balance(user_id, @shop_currency)
        end
      else
        Economy.balance(user_id, @shop_currency)
      end

    push(socket, "hunt_reward", %{found: found, amount: amount, balance: balance, currency: @shop_currency})
    # Remember this visit's best hunt: the Riverbank's elder only shows for a perfect one (SecretReveal).
    {:noreply, assign(socket, :hunt_found, max(found, Map.get(socket.assigns, :hunt_found, 0)))}
  end

  # Claim the reward for reaching the heart of the hedge maze. The SERVER decides the payout (a flat
  # @maze_reward), mints it, and confirms the new balance — the same server-authoritative discipline as
  # the hunt. Honoured only in a world whose spec carries the maze goal, so it can't be claimed
  # elsewhere. (The client only sends this once per visit; even so, the grant is the maze's to make.)
  def handle_in("maze_complete", _payload, socket) do
    user_id = socket.assigns.user_id
    amount = if pays_again?(user_id, "hedge_maze"), do: maze_reward_amount(socket.assigns.definition), else: 0

    balance =
      if amount > 0 do
        case Economy.grant_currency(user_id, @shop_currency, amount,
               txn_type: "reward",
               context: %{"source" => "hedge_maze"}) do
          {:ok, new_balance} -> new_balance
          {:error, _reason} -> Economy.balance(user_id, @shop_currency)
        end
      else
        Economy.balance(user_id, @shop_currency)
      end

    push(socket, "maze_reward", %{amount: amount, balance: balance, currency: @shop_currency})
    {:noreply, socket}
  end

  # Claim a world SECRET (the thing each destination world hides; see Server.Discoveries). The SERVER
  # judges it: the claim is honoured only in a world whose spec authors that secret, and only while our
  # last reported position is at it, so it can't be claimed from another world or from across the maze.
  # A first find is recorded (and changes our home); a repeat is answered `new: false`. A refused
  # claim gets `secret_refused`, so the client can let the moment pass quietly.
  def handle_in("claim_secret", %{"id" => secret_id}, socket) when is_binary(secret_id) do
    %{user_id: user_id, world_id: world_id, definition: definition} = socket.assigns
    core = get_in(definition.spec, ["core"]) || %{}
    pos = World.snapshot(world_id) |> Map.get(user_id, %{}) |> Map.get("p")

    # How it becomes findable (Server.SecretReveal): a door that must be open, a perfect hunt this visit.
    reveal_ctx = %{wards: World.wards(world_id), hunt_found: Map.get(socket.assigns, :hunt_found, 0), hunt_goal: core["goal"] || %{},
      touched: Map.get(socket.assigns, :touched, MapSet.new()), now_ms: System.system_time(:millisecond),
      circuit_closed: circuit_secret_closed?(world_id, core["secret"])}

    if Discoveries.claimable?(core, secret_id, pos) and Server.SecretReveal.met?(core["secret"], reveal_ctx) do
      # S-4: was the companion beside us, and which friends were near (about a screen away)?
      transforms = World.snapshot(world_id)
      together = Discoveries.together?(Map.get(transforms, user_id, %{}))
      with_ids = Discoveries.nearby_friends(transforms, user_id, Friends.friend_ids(user_id))
      card = Discoveries.card_for(core["secret"], catalog_id(world_id), definition.name)

      {:ok, outcome} =
        Discoveries.record(user_id, secret_id, catalog_id(world_id), together: together, with_ids: with_ids, card: card)

      with_names = with_ids |> Profiles.names() |> Map.values() |> Enum.sort()
      if outcome == :new, do: Server.Milestones.log(:secret_found, user_id, world: definition.name, secret: secret_id)
      push(socket, "secret_found", %{id: secret_id, new: outcome == :new, with: with_names})
    else
      push(socket, "secret_refused", %{id: secret_id})
    end

    {:noreply, socket}
  end

  # ── Friends, invites, visits and safety (FR-0..FR-5). The decisions live in Server.Friends /
  # Server.Homes / Server.Social; these clauses only route and answer. ──

  # A fresh generated name (FR-0). Friends' lists pick it up; peers see it on our next identity.
  def handle_in("reroll_name", _payload, socket) do
    user_id = socket.assigns.user_id
    name = Profiles.reroll_name(user_id)
    socket = assign(socket, :name, name)
    {:ok, _} = Presence.update(socket, user_id, fn meta -> put_in(meta, [:identity, "name"], name) end)
    push(socket, "profile", %{id: user_id, name: name, friend_code: Profiles.ensure(user_id).friend_code})
    Enum.each(Friends.friend_ids(user_id), &Friends.notify(&1, {:friends_changed}))
    {:noreply, socket}
  end

  # Ask someone to be friends (FR-2): a player we tapped (`to`), or a friend code (`code`).
  def handle_in("friend_request", payload, socket) do
    user_id = socket.assigns.user_id

    target =
      case payload do
        %{"to" => to} when is_binary(to) -> if Ecto.UUID.cast(to) == :error, do: nil, else: to
        %{"code" => code} when is_binary(code) -> Profiles.user_for_code(code)
        _ -> nil
      end

    reply =
      case target && Friends.request(user_id, target) do
        nil -> %{ok: false, reason: "no_such_code"}
        {:ok, :requested} ->
          Friends.notify(target, {:friend_request, user_id, socket.assigns.name})
          %{ok: true, status: "requested", name: Profiles.name(target)}

        {:ok, :friends} -> %{ok: true, status: "friends", name: Profiles.name(target)}
        {:error, reason} -> %{ok: false, reason: to_string(reason)}
      end

    push(socket, "friend_result", reply)
    {:noreply, socket}
  end

  def handle_in("friend_accept", %{"from" => from}, socket) when is_binary(from) do
    Friends.accept(socket.assigns.user_id, from)
    {:noreply, socket}
  end

  def handle_in("friend_decline", %{"from" => from}, socket) when is_binary(from) do
    Friends.decline(socket.assigns.user_id, from)
    {:noreply, socket}
  end

  # Remove a friend, quietly (FR-5). Neither of you can stay in the other's home on friendship alone.
  def handle_in("friend_remove", %{"id" => id}, socket) when is_binary(id) do
    user_id = socket.assigns.user_id
    Friends.remove(user_id, id)
    Social.evict(user_id, [id])
    Social.evict(id, [user_id])
    {:noreply, socket}
  end

  # Block someone (FR-5): ends friendship, requests, invites and passes both ways, and sends each of
  # you out of the other's home.
  def handle_in("block", %{"id" => id}, socket) when is_binary(id) do
    user_id = socket.assigns.user_id
    Friends.block(user_id, id)
    HomePasses.revoke(user_id, id)
    Social.evict(user_id, [id])
    Social.evict(id, [user_id])
    {:noreply, socket}
  end

  def handle_in("friends", _payload, socket) do
    push(socket, "friends", Social.snapshot(socket.assigns.user_id))
    {:noreply, socket}
  end

  # A one-off invite home (FR-3) for a player standing in this world with us. Blocks refuse quietly.
  def handle_in("invite_home", %{"to" => to}, socket) when is_binary(to) do
    user_id = socket.assigns.user_id
    here = Map.has_key?(Presence.list("world:" <> socket.assigns.world_id), to)

    if to != user_id and here and not Friends.blocked_either_way?(user_id, to) do
      HomePasses.offer(user_id, to)
      Friends.notify(to, {:home_invite, user_id, socket.assigns.name})
    end

    {:noreply, socket}
  end

  # Answer an invite. Accepting turns the live offer into a one-visit pass; the host is told either
  # way (an acceptance sends them home to meet you). An answer to an offer that doesn't exist (lapsed,
  # or never made) is ignored, so nobody can grant themselves a pass.
  def handle_in("invite_answer", %{"from" => owner, "accept" => accept}, socket) when is_binary(owner) do
    user_id = socket.assigns.user_id

    if HomePasses.take_offer(owner, user_id) do
      if accept == true, do: HomePasses.grant(owner, user_id)
      Friends.notify(owner, {:invite_answer, user_id, socket.assigns.name, accept == true})
      push(socket, "invite_result", %{owner: owner, accepted: accept == true, ok: true})
    else
      push(socket, "invite_result", %{owner: owner, accepted: false, ok: false})
    end

    {:noreply, socket}
  end

  # Send a visitor back to the Gateway (FR-5). Only from inside our own home.
  def handle_in("send_home", %{"id" => id}, socket) when is_binary(id) do
    user_id = socket.assigns.user_id
    if socket.assigns.world_id == HomeWorld.world_id(user_id) and id != user_id, do: Social.evict(user_id, [id])
    {:noreply, socket}
  end

  # Close (or reopen) our home to every visitor, friends included (FR-5). Closing sends anyone there out.
  def handle_in("set_home_closed", %{"closed" => closed}, socket) when is_boolean(closed) do
    user_id = socket.assigns.user_id
    Homes.set_closed(user_id, closed)

    if closed do
      HomePasses.revoke(user_id, :all)
      Social.evict(user_id)
    end

    push(socket, "friends", Social.snapshot(user_id))
    {:noreply, socket}
  end

  # The companion's keepsake choice (HS-3), decided on the client where its mind lives. The server
  # checks it's possible and stores it, so it stays stable until the companion changes its mind.
  def handle_in("set_keepsakes", %{"ids" => ids, "spots" => spots}, socket) do
    ok = match?({:ok, _}, Homes.set_keepsakes(socket.assigns.user_id, ids, spots))
    push(socket, "keepsakes_saved", %{ok: ok})
    {:noreply, socket}
  end

  # A JOURNAL (HS-5): ours, or the owner's of a home we may visit (or are standing in).
  def handle_in("journal", payload, socket) do
    user_id = socket.assigns.user_id
    owner = with o when is_binary(o) <- payload["owner"], {:ok, _} <- Ecto.UUID.cast(o), do: o, else: (_ -> user_id)

    if Social.can_read_journal?(user_id, owner, socket.assigns.world_id) do
      legacy = Map.get(HomeWorld.template(), "legacy_cards", %{})
      push(socket, "journal", %{
        owner: owner,
        name: Profiles.name(owner),
        entries: Discoveries.journal(owner, legacy),
        # Dozewood's Dream-book, a page of the journal: the flowers pressed, and (later) the odd nights' lines
        dream_book: Server.DreamBook.view(owner)
      })
    end

    {:noreply, socket}
  end

  # Browse the world DIRECTORY (the Vale's Gateway): a page of listed worlds matching `q`, each with
  # how many people are in it right now (its Presence roster). The world we're asking from is left
  # out. `req` is echoed back untouched so the client can drop answers to searches it has since
  # replaced (typing fast fires several). Read-only — travelling is still just joining that world.
  def handle_in("list_worlds", payload, socket) when is_map(payload) do
    {cards, more} =
      Worlds.directory(
        q: payload["q"],
        limit: int_param(payload["limit"], 30),
        offset: int_param(payload["offset"], 0),
        exclude: socket.assigns.world_id
      )

    # Which of them you've already found the secret of, so the picker can mark them.
    legacy = Map.get(HomeWorld.template(), "legacy_cards", %{})
    found = Discoveries.found_world_ids(socket.assigns.user_id, legacy)

    worlds =
      Enum.map(cards, fn card ->
        card
        |> Map.put(:players, map_size(Presence.list("world:" <> card.world_id)))
        |> Map.put(:found, MapSet.member?(found, card.world_id))
      end)

    push(socket, "world_list", %{
      req: payload["req"],
      offset: int_param(payload["offset"], 0),
      worlds: worlds,
      more: more
    })

    {:noreply, socket}
  end

  # ── Devices (issue 175): link a new one, list them, sign one out ──

  # A fresh "Link a device" code to type into the new device. Asking again voids the last one.
  def handle_in("link_code", _payload, socket) do
    code = Server.Links.new_code(socket.assigns.user_id)
    push(socket, "link_code", %{code: code, expires_in: Server.Links.ttl_s()})
    {:noreply, socket}
  end

  # Our yes or no to the device waiting on our code. A yes adds it (Server.Links.answer/2 tells all our
  # clients the list changed); if it can't be let in, we say why.
  def handle_in("link_answer", %{"allow" => allow}, socket) when is_boolean(allow) do
    case Server.Links.answer(socket.assigns.user_id, allow) do
      :ok -> :ok
      {:error, reason} -> push(socket, "link_failed", %{reason: to_string(reason)})
    end

    {:noreply, socket}
  end

  def handle_in("devices", _payload, socket) do
    push_devices(socket)
    {:noreply, socket}
  end

  # Sign out ANOTHER of our devices. Refused for this device or anyone else's; either way we answer
  # with the list as it now stands (a success also reaches every one of our clients).
  def handle_in("device_revoke", %{"id" => id}, socket) do
    case Server.Devices.revoke(socket.assigns.user_id, socket.assigns[:device_id], id) do
      :ok -> :ok
      {:error, _} -> push_devices(socket)
    end

    {:noreply, socket}
  end

  def handle_in(_event, _payload, socket), do: {:noreply, socket}

  defp push_devices(socket) do
    devices = Server.Devices.list_view(socket.assigns.user_id, socket.assigns[:device_id])
    push(socket, "devices", %{devices: devices})
  end

  # A cold boot asks to RESUME where it left off (`"resume": true`). `{:ok, [x, y]}` = it was last in
  # `world_id` itself, set it down there; `{:ok, nil}` = nothing to resume here (or not asked); and an
  # `{:error, relocate}` refuses this join in favour of the world it was last in (Server.Whereabouts).
  defp resume(%{"resume" => true}, user_id, world_id) do
    case Whereabouts.resume_target(user_id, world_id) do
      {:here, p} -> {:ok, p}
      {:elsewhere, other} -> {:error, %{reason: "relocate", world_id: other}}
      :none -> {:ok, nil}
    end
  end

  defp resume(_payload, _user_id, _world_id), do: {:ok, nil}

  # SC-4: our player now stands in `new` (a crowd world). We follow one cell topic, our own cell's, with
  # the same fastlane sender Phoenix gives the channel topic on join, so the world's per-cell bundles go
  # straight to our socket, encoded once per cell. Order matters:
  #   1. subscribe to the new cell first, so no tick falls between the two cells;
  #   2. ask the world (without waiting) for the players in the cells that just came into view. Our
  #      transform was cast before the request, so the world has our move by then, and every tick it sent
  #      before answering went to the old cell, which we still hear;
  #   3. when the answer comes (handle_info {:cell_snapshot, ...}), push it as one snapshot bundle and only
  #      then unsubscribe from the old cell (unless we've walked back into it meanwhile).
  # While an answer is on its way we can hear two cells, so an entry may come twice: harmless.
  defp enter_cell(socket, new) do
    %{world_id: world_id, cell: old} = socket.assigns
    subs = Map.get(socket.assigns, :cell_subs, MapSet.new())

    subs =
      if MapSet.member?(subs, new) do
        subs
      else
        sender = {Phoenix.Channel.Server, {socket.transport_pid, socket.serializer, __intercepts__()}}
        :ok = Phoenix.PubSub.subscribe(Server.PubSub, Interest.topic(world_id, new), sender: sender)
        MapSet.put(subs, new)
      end

    World.request_cells(world_id, Interest.newly_visible(old, new), self(), {:entered, old})
    assign(socket, cell: new, cell_subs: subs)
  end

  # Write our latest position out to Server.Whereabouts, if it's changed since we last did.
  defp save_whereabouts(socket) do
    case socket.assigns do
      %{last_p: p, world_id: world_id, user_id: user_id} when p != nil ->
        if p != socket.assigns[:saved_p] do
          Whereabouts.remember(user_id, world_id, p)
          assign(socket, :saved_p, p)
        else
          socket
        end

      _ ->
        socket
    end
  end

  # A world id as a catalog UUID (what a discovery remembers it was found in), or nil for a home.
  # LINGERLONG: where we stand, as the server last heard it: our own latest `state` (kept on the socket, free),
  # else the world's record of us.
  # The Night Garden on the wire: the plantings (all of them on join, `full`; one on a change) and how long each
  # stage takes, so a client can tell how far each has grown from the shared clock.
  defp garden_view(plots, full) do
    t = Server.Garden.timing()
    %{full: full, plots: plots, grow_ms: t.grow_ms, open_ms: t.open_ms, wilt_ms: t.wilt_ms}
  end

  # ODD NIGHTS: write today's odd-night page in `user_id`'s Dream-book and tell them the thread's new line, if it's new.
  defp note_odd_night(socket, user_id, day) do
    case odd_night_page(user_id, day) do
      {line, n} when is_binary(line) -> push(socket, "odd_night_noted", %{line: line, n: n})
      _ -> :ok
    end
  end

  # `{line, n}`: the quiet thread's line this odd night adds (nil when it was noted already, or all twelve are written)
  # and how many odd nights the book now holds.
  defp odd_night_page(user_id, day) do
    {:ok, fresh} = Server.DreamBook.press(user_id, Server.OddNights.page(day))
    n = Server.OddNights.count(Server.DreamBook.pages(user_id))
    {if(fresh == :new, do: Server.OddNights.line(n)), n}
  end

  # Whether we stand in (or by) our own nook here: :ok or {:error, :no_nook | :away}.
  defp in_own_nook(socket, core) do
    %{user_id: user_id, world_id: world_id} = socket.assigns
    cfg = Server.Nooks.config(core)

    case Enum.find(Server.NookWood.snapshot(world_id), &(&1.by == user_id)) do
      %{nook: i} ->
        case Server.Nooks.check_arrange(cfg, i, my_position(socket)) do
          {:ok, _} -> :ok
          {:error, :away} -> {:error, :away}
          {:error, _} -> {:error, :no_nook}
        end

      nil ->
        {:error, :no_nook}
    end
  end

  # The hunt and the maze take the client's word that they were finished, so each pays only so many times a UTC day
  # (`config :server, daily_payouts:`), and never twice within a minute. Finishing one is still yours to do as often as you like.
  defp pays_again?(user_id, source) do
    {today, last_s} = Economy.rewards_today(user_id, source)
    today < Application.get_env(:server, :daily_payouts, 5) and (last_s == nil or last_s >= Application.get_env(:server, :payout_gap_s, 60))
  end

  defp shop_here(socket, id) do
    core = get_in(socket.assigns.definition.spec, ["core"]) || %{}
    Server.Shops.at(core, id, my_position(socket), System.system_time(:millisecond))
  end

  # What a world hook (or an item's) is told: who, where (the server's own last-known position), its own state.
  defp hook_ctx(socket, whose \\ :world) do
    %{
      user_id: socket.assigns.user_id,
      world_id: socket.assigns.world_id,
      core: get_in(socket.assigns.definition.spec, ["core"]) || %{},
      name: Map.get(socket.assigns, :name, "a wanderer"),
      pos: my_position(socket),
      state: hook_state(socket, whose),
      now: System.monotonic_time(:millisecond)
    }
  end

  defp hook_state(socket, :world), do: Map.get(socket.assigns, :hook_state, %{})
  defp hook_state(socket, {:item, name}), do: socket.assigns |> Map.get(:item_state, %{}) |> Map.get(name, %{})

  # Do a hook's actions, in order. A world's events go out as "w:<event>" (the client's Net.world_event), an item's as
  # "i:<use>:<event>" (Net.item_event).
  defp run_hook_actions(socket, actions, whose \\ :world)

  defp run_hook_actions(socket, actions, whose) when is_list(actions) do
    prefix =
      case whose do
        :world -> "w:"
        {:item, name} -> "i:" <> name <> ":"
      end

    Enum.reduce(actions, socket, fn
      {:push, event, %{} = payload}, sock when is_binary(event) ->
        push(sock, prefix <> event, payload)
        sock

      {:broadcast, event, %{} = payload}, sock when is_binary(event) ->
        broadcast!(sock, prefix <> event, payload)
        sock

      {:broadcast_from, event, %{} = payload}, sock when is_binary(event) ->
        broadcast_from!(sock, prefix <> event, payload)
        sock

      {:state, %{} = state}, sock ->
        case whose do
          :world -> assign(sock, :hook_state, state)
          {:item, name} -> assign(sock, :item_state, sock.assigns |> Map.get(:item_state, %{}) |> Map.put(name, state))
        end

      # something here is taken, until it grows back (as a felled tree is: HarvestDirector's and every tool's own list)
      {:harvested, id, left_ms}, sock when is_binary(id) and is_integer(left_ms) ->
        broadcast!(sock, "harvested", %{id: id, left_ms: left_ms, by: sock.assigns.user_id})
        sock

      # a hook that took or gave an item: this player's bag, as the server now has it (the usual `inventory` push)
      :inventory, sock ->
        push(sock, "inventory", inventory_snapshot(sock.assigns.user_id))
        sock

      # a hook that put an item on (or took one off) the hotbar (Server.Hotbar): the bar as the server now has it
      :hotbar, sock ->
        push(sock, "hotbar", %{slots: Hotbar.slots(sock.assigns.user_id)})
        sock

      other, sock ->
        Logger.warning("world hook: ignored action #{inspect(other)}")
        sock
    end)
  end

  defp run_hook_actions(socket, _, _whose), do: socket

  defp my_position(socket) do
    case Map.get(socket.assigns, :last_p) do
      [_, _] = p -> p
      _ -> World.snapshot(socket.assigns.world_id) |> Map.get(socket.assigns.user_id, %{}) |> Map.get("p")
    end
  end

  defp catalog_id(world_id) do
    case Ecto.UUID.cast(world_id) do
      {:ok, uuid} -> uuid
      :error -> nil
    end
  end

  defp int_param(v, _default) when is_integer(v), do: v
  defp int_param(_v, default), do: default

  # The Ruin's ward defs from a world's spec (`ruin.wards`), or `[]` if it has no Ruin — what seeds the
  # shared ward state when the world process starts.
  defp ward_defs(definition) do
    get_in(definition.spec, ["core", "ruin", "wards"]) || []
  end

  # Whether `prop_id` names a prop in this world's spec that is flare-able (`"flare": true`).
  defp flare_prop?(definition, prop_id) do
    props = get_in(definition.spec, ["core", "props"])

    is_list(props) and
      Enum.any?(props, fn p -> is_map(p) and Map.get(p, "id") == prop_id and Map.get(p, "flare") == true end)
  end

  # A world's whole spec `core` map (or `%{}`) — what seeds the ambient-pal sim: its `ambient_pals` and
  # the geometry (trees/landmarks/props/ponds/collision/bounds) the pals steer around.
  defp ambient_core(definition) do
    get_in(definition.spec, ["core"]) || %{}
  end

  # The hunt payout for `found`, but only in a world whose spec carries the salamander hunt — elsewhere
  # there's nothing to reward, so it's always 0.
  defp hunt_reward_amount(definition, found) do
    if get_in(definition.spec, ["core", "goal", "type"]) == "find_salamanders" do
      Map.get(@hunt_rewards, found, 0)
    else
      0
    end
  end

  # The maze payout, but only in a world whose spec carries the "reach_center" goal — elsewhere
  # there's no maze to reward, so it's always 0.
  defp maze_reward_amount(definition) do
    if get_in(definition.spec, ["core", "goal", "type"]) == "reach_center" do
      @maze_reward
    else
      0
    end
  end

  # The wallet for a user: the balance of the spend currency.
  defp economy_snapshot(user_id) do
    %{currency: @shop_currency, balance: Economy.balance(user_id, @shop_currency)}
  end

  # Tell the gatherer what they got (and the fresh inventory), or why not.
  # Whether the ribbon board a `circuit` secret names is closed right now (false for any other secret).
  defp circuit_secret_closed?(world_id, %{"reveal" => %{"type" => "circuit", "board" => board_id}})
       when is_binary(board_id),
       do: Server.Circuit.claimable?(world_id, board_id)

  defp circuit_secret_closed?(_world_id, _secret), do: false

  # A ribbon board was closed: grant everyone who laid part of it what the board pays (nothing for the dark
  # sector, whose prize is the secret), and tell each of them on their own topic, wherever their channel is.
  defp pay_circuit(circuits, board_id, %{by: by, time_ms: time_ms}) do
    {coins, sparks} = Server.Circuit.reward(circuits, board_id)

    for user_id <- by, coins > 0 or sparks > 0 do
      if coins > 0 do
        Economy.grant_currency(user_id, @shop_currency, coins,
          txn_type: "reward",
          context: %{"source" => "circuit", "board" => board_id}
        )
      end

      if sparks > 0 do
        Economy.grant_stack(user_id, Server.Circuit.spark_id(), sparks,
          txn_type: "reward",
          context: %{"source" => "circuit", "board" => board_id}
        )
      end

      Phoenix.PubSub.broadcast(
        Server.PubSub,
        Friends.user_topic(user_id),
        {:circuit_paid, %{board: board_id, coins: coins, sparks: sparks, time_ms: time_ms, currency: @shop_currency}}
      )
    end

    :ok
  end

  defp harvest_answer(socket, node, {:ok, item, n}) do
    user_id = socket.assigns.user_id
    world_items = Enum.map(Server.WorldItems.from_core(get_in(socket.assigns.definition.spec, ["core"])), &Server.WorldItems.item_def/1)

    d =
      Enum.find(
        Server.Harvest.item_defs() ++ Fishing.item_defs() ++ Server.Tea.item_defs() ++ world_items,
        &(&1.item_def_id == item)
      )

    push(socket, "harvest_got", %{
      id: node,
      item_def_id: item,
      key: get_in(d, [:base_attributes, "key"]) || "",
      name: (d && d.name) || "something",
      count: n,
      total: Economy.owned_quantity(user_id, item)
    })

    push(socket, "inventory", inventory_snapshot(user_id))
  end

  defp harvest_answer(socket, node, {:error, reason}),
    do: push(socket, "harvest_refused", %{id: node, reason: to_string(reason)})

  # Run a change to our own tank, if we're standing in our own home, and tell everyone there.
  defp tank_change(socket, change) do
    user_id = socket.assigns.user_id

    if socket.assigns.world_id == HomeWorld.world_id(user_id) do
      case change.(user_id) do
        {:ok, _contents} ->
          broadcast!(socket, "tank", %{owner: user_id, fish: Server.Tank.view(user_id)})
          push(socket, "inventory", inventory_snapshot(user_id))

        {:error, reason} ->
          push(socket, "tank_failed", %{reason: to_string(reason)})
      end
    else
      push(socket, "tank_failed", %{reason: "not_home"})
    end

    {:noreply, socket}
  end

  # Our inventory, summed per item, in the flat shape the client's hotbar and bag read.
  defp inventory_snapshot(user_id) do
    items =
      for row <- Economy.inventory_summary(user_id) do
        %{
          item_def_id: row.item_def_id,
          name: row.name,
          category: row.category,
          key: Map.get(row.attributes, "key", ""),
          color: Map.get(row.attributes, "color"),
          sell: Map.get(row.attributes, "sell"),
          # what Use does with it, a line about it, and whatever else its own code needs (Server.Catalog)
          use: Map.get(row.attributes, "use", ""),
          desc: Map.get(row.attributes, "desc", ""),
          attrs: Map.drop(row.attributes, ["key", "color", "sell", "use", "desc"]),
          quantity: row.quantity
        }
      end

    %{items: items}
  end

  # How a player's companion is feeling, relayed so friends see it carry itself the same way: three
  # numbers (good, stirred, sure), each kept within -1..1. Untrusted: anything else is dropped.
  defp companion_mood(payload) do
    case Map.get(payload, "companion_mood") do
      [v, a, s] when is_number(v) and is_number(a) and is_number(s) ->
        %{"companion_mood" => Enum.map([v, a, s], &(&1 |> max(-1) |> min(1)))}

      _ ->
        %{}
    end
  end

  # What a player is doing with their hands, relayed so friends see it (U-13): the item they hold
  # (`held`, a short key like "rod") and, while fishing, where the bobber sits and what's happening
  # (`fishing`). Untrusted, so only well-formed, small values get through; anything else is dropped.
  defp activity(payload) do
    held =
      case Map.get(payload, "held") do
        h when is_binary(h) and byte_size(h) <= 24 -> %{"held" => h}
        _ -> %{"held" => ""}
      end

    fishing =
      case Map.get(payload, "fishing") do
        %{"b" => [x, y], "ph" => ph} = f
        when is_number(x) and is_number(y) and ph in ["cast", "wait", "bite", "caught", "escaped"] ->
          out = %{"b" => [x, y], "ph" => ph, "n" => int_param(Map.get(f, "n"), 0)}

          # The last catch, so friends see what came up: its key, its kind and its colour.
          out =
            case Map.get(f, "k") do
              k when is_binary(k) and byte_size(k) <= 24 -> Map.put(out, "k", k)
              _ -> out
            end

          out =
            case Map.get(f, "r") do
              r when r in ["fish", "rare_fish", "material"] -> Map.put(out, "r", r)
              _ -> out
            end

          case Map.get(f, "c") do
            [r, g, b] = c when is_number(r) and is_number(g) and is_number(b) -> Map.put(out, "c", c)
            _ -> out
          end

        _ ->
          nil
      end

    out = if fishing, do: Map.put(held, "fishing", fishing), else: held

    # What our companion dreamed this visit (Dozewood's nap: a landmark key), so friends round the Hollow Fire
    # see the dream drift up in its smoke. Display only; a short string or nothing.
    out =
      case Map.get(payload, "dream") do
        d when is_binary(d) and byte_size(d) in 1..24 -> Map.put(out, "dream", d)
        _ -> out
      end

    # Which nap spot our companion sleeps in right now (Dozewood's Shared Dreams): a small whole number, or nothing
    # while it's awake. Friends' screens lay it down; `shared_dream` reads it back from Presence.
    out =
      case Server.MoonHollow.rest(Map.get(payload, "rest")) do
        nil -> out
        r -> Map.put(out, "rest", r)
      end

    # What we're doing with an item (the shops' tools and toys): { k: its key, ph: a word, at: [x, y], n: a count, c: a colour }, so
    # friends see it. Display only, and every part checked.
    out =
      case using(Map.get(payload, "using")) do
        nil -> out
        u -> Map.put(out, "using", u)
      end

    # A light our companion is carrying (the Ruin: the Cistern's ember to the brazier, a flame to a sconce), so friends
    # see it lit in the dark. Display only: one of two words, or nothing.
    out =
      case Map.get(payload, "carry") do
        c when c in ["ember", "flame"] -> Map.put(out, "carry", c)
        _ -> out
      end

    # How high our companion sits while it's perched on a chair or a table (Lingerlong), so friends draw it up there.
    # Display only: a small whole number of pixels, or nothing while it's on the floor.
    out =
      case Map.get(payload, "perch") do
        p when is_integer(p) and p >= 0 and p <= 48 -> Map.put(out, "perch", p)
        p when is_float(p) and p >= 0 and p <= 48 -> Map.put(out, "perch", round(p))
        _ -> out
      end

    # What we're doing sitting in our nook (Dozewood's nook activities: "read:<book>", ...), so friends' screens draw
    # it. Display only: a short, well-formed string (Server.NookActivities.activity/1) or nothing.
    case Server.NookActivities.activity(Map.get(payload, "activity")) do
      nil -> out
      a -> Map.put(out, "activity", a)
    end
  end

  defp using(%{"k" => k, "ph" => ph} = u) when is_binary(k) and byte_size(k) in 1..24 and is_binary(ph) and byte_size(ph) in 1..12 do
    at = with([x, y] when is_number(x) and is_number(y) <- u["at"], do: %{"at" => [x, y]}, else: (_ -> %{}))
    c = with([r, g, b] when is_number(r) and is_number(g) and is_number(b) <- u["c"], do: %{"c" => [r, g, b]}, else: (_ -> %{}))
    %{"k" => k, "ph" => ph, "n" => int_param(u["n"], 0)} |> Map.merge(at) |> Map.merge(c)
  end

  defp using(_), do: nil

  # Each player in this world (Presence) and the nap spot their identity says their companion sleeps in (or nil).
  defp rests_here(socket) do
    Map.new(Presence.list(socket), fn {id, %{metas: metas}} ->
      identity = PresenceFrames.identity_from_metas(metas)
      {id, if(is_map(identity), do: Map.get(identity, "rest"), else: nil)}
    end)
  end

  defp parse_item_def_id(id) when is_integer(id), do: {:ok, id}

  defp parse_item_def_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {n, ""} -> {:ok, n}
      _ -> :error
    end
  end

  defp parse_item_def_id(_), do: :error

  @impl true
  def handle_out("presence_diff", %{joins: joins, leaves: leaves}, socket) do
    {frames, known} = PresenceFrames.diff_to_frames(socket.assigns.user_id, socket.assigns.known, joins, leaves)
    Enum.each(frames, fn {event, payload} -> push(socket, event, payload) end)
    {:noreply, assign(socket, :known, known)}
  end

  # Whether a companion blob says it has been met (the newcomer's search is over).
  defp companion_met?(%{"met" => met}), do: met == true
  defp companion_met?(_), do: false

  defp world_name(%{assigns: %{definition: %{name: name}}}), do: name
  defp world_name(%{assigns: %{world_id: world_id}}), do: world_id
end
