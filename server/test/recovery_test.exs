defmodule Server.RecoveryTest do
  @moduledoc """
  Getting a companion back with no device left (issue 175): six recovery words, and a rescue code from the console.
  Not async: the rate limiter's counters are shared by the whole node.
  """
  use Server.DataCase, async: false
  import ExUnit.CaptureIO
  import Plug.Conn
  import Plug.Test
  alias Server.{Accounts, Admin, Device, Devices, LinkCode, Links, LinkThrottle, Recovery, RecoveryWords}

  @ip {10, 0, 0, 9}

  setup do
    LinkThrottle.reset()
    on_exit(&LinkThrottle.reset/0)
    {:ok, account} = Accounts.resolve_token("lost-#{System.unique_integer([:positive])}")
    %{uid: account.user_id}
  end

  defp fresh_token, do: "new-#{System.unique_integer([:positive])}"
  defp typed(words), do: Enum.join(words, " ")
  defp player_of(token), do: Accounts.resolve_token(token) |> elem(1) |> Map.fetch!(:user_id)

  test "the list: plain words, enough of them, each known by its first four letters" do
    words = Recovery.words()
    assert length(words) > 1000
    assert Enum.all?(words, &(&1 =~ ~r/^[a-z]{3,11}$/))
    assert words |> Enum.uniq_by(&String.slice(&1, 0, 4)) |> length() == length(words)
  end

  test "six words, kept only as a hash, bring the player back on a new device, again and again", %{uid: uid} do
    assert Recovery.made_at(uid) == nil
    %{words: words} = Recovery.make(uid)
    assert length(words) == 6 and Enum.all?(words, &(&1 in Recovery.words()))
    assert %DateTime{} = Recovery.made_at(uid)
    row = Repo.get!(RecoveryWords, uid)
    refute Enum.any?(words, &(row.words_hash =~ &1))

    for _ <- 1..2 do
      token = fresh_token()
      assert Links.redeem(typed(words), token, "Kitchen tablet", @ip) == :linked
      # its answer got lost, and it asks again
      assert Links.redeem(typed(words), token, "Kitchen tablet", @ip) == :linked
      assert player_of(token) == uid
    end

    assert Devices.count_active(uid) == 3
  end

  test "any case, commas, and a slip after the fourth letter are forgiven" do
    [long | _] = for w <- Recovery.words(), String.length(w) > 6, do: w
    slip = String.slice(long, 0, 4) <> "zz"
    assert Recovery.parse("  Lantern, #{slip}  OTTER\nfern-moss fox ") == {:ok, ["lantern", long, "otter", "fern", "moss", "fox"]}
    assert Recovery.parse("lantern otter") == :wrong_words
    assert Recovery.parse("lantern otter fern moss fox password") == {:unknown_word, "password"}
  end

  test "new words end the old ones", %{uid: uid} do
    %{words: old} = Recovery.make(uid)
    %{words: new} = Recovery.make(uid)
    assert Links.redeem(typed(old), fresh_token(), "x", @ip) == :wrong_words
    assert Links.redeem(typed(new), fresh_token(), "x", @ip) == :linked
  end

  test "guesses are rate limited; a word that isn't in the list is a slip and doesn't count", %{uid: uid} do
    %{words: words} = Recovery.make(uid)
    guess = "otter otter otter otter otter otter"
    for _ <- 1..12, do: assert({:unknown_word, "qqqq"} = Links.redeem("qqqq otter otter otter otter otter", fresh_token(), "x", @ip))
    for _ <- 1..10, do: assert(Links.redeem(guess, fresh_token(), "x", @ip) == :wrong_words)
    assert Links.redeem(typed(words), fresh_token(), "x", @ip) == :slow_down
    assert Links.redeem(typed(words), fresh_token(), "x", {10, 0, 0, 10}) == :linked
  end

  test "somebody else's device can't be taken over by the words, nor a signed-out one", %{uid: uid} do
    %{words: words} = Recovery.make(uid)
    other = fresh_token()
    {:ok, other_account} = Accounts.resolve_token(other)
    assert Links.redeem(typed(words), other, "x", @ip) == :wrong_words
    assert player_of(other) == other_account.user_id
    assert Links.redeem(typed(words), nil, "x", @ip) == :wrong_words
  end

  test "at the ten-device cap, the one seen longest ago makes room", %{uid: uid} do
    for i <- 2..10, do: {:ok, _} = Devices.add(uid, Devices.hash_token(fresh_token()), "Device #{i}")
    first = Repo.one!(from(d in Device, where: d.user_id == ^uid and d.name == "Device", select: d.device_id))
    Repo.update_all(from(d in Device, where: d.device_id == ^first), set: [last_seen_at: ~U[2020-01-01 00:00:00.000000Z]])

    %{words: words} = Recovery.make(uid)
    assert Links.redeem(typed(words), fresh_token(), "Back again", @ip) == :linked
    assert Devices.count_active(uid) == 10
    assert Devices.get_active(first) == nil
  end

  test "over HTTP: linked, the slip named, and wrong words", %{uid: uid} do
    %{words: words} = Recovery.make(uid)

    post = fn code, token ->
      conn(:post, "/link/redeem", Jason.encode!(%{code: code, token: token, device_name: "Phone"}))
      |> put_req_header("content-type", "application/json")
      |> Server.Router.call(Server.Router.init([]))
      |> then(&{&1.status, Jason.decode!(&1.resp_body)})
    end

    assert post.(typed(words), fresh_token()) == {200, %{"status" => "linked"}}
    assert post.("qqqq fern moss fox otter lark", fresh_token()) == {404, %{"error" => "unknown_word", "word" => "qqqq"}}
    assert post.("fern fern moss fox otter lark", fresh_token()) == {404, %{"error" => "wrong_words"}}
  end

  test "a rescue code lets one device straight in, for a day", %{uid: uid} do
    said = capture_io(fn -> assert Admin.rescue_code(uid) == :ok end)
    [code] = Regex.run(~r/[A-Z2-9]{4}-[A-Z2-9]{4}/, said)
    row = Repo.get_by!(LinkCode, user_id: uid)
    assert DateTime.diff(row.expires_at, DateTime.utc_now()) in 86_000..86_400

    token = fresh_token()
    assert Links.redeem(code, token, "New laptop", @ip) == :linked
    assert Links.redeem(code, token, "New laptop", @ip) == :linked
    assert player_of(token) == uid
    assert Links.redeem(code, fresh_token(), "Another", @ip) == :invalid

    late = Links.rescue_code(uid)
    Repo.update_all(LinkCode, set: [expires_at: DateTime.add(DateTime.utc_now(), -1)])
    assert Links.redeem(late, fresh_token(), "x", @ip) == :invalid
  end
end
