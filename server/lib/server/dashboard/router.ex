defmodule Server.Dashboard.Router do
  @moduledoc """
  The dashboard's own little web server (`Server.Dashboard`); the game's router knows nothing of it.

    * `GET /`                 the page
    * `GET /api/stats`        everything on it (`?days=30`, 0 for all time; `?tz=Europe/London`, whose midnight splits the days)
    * `GET /api/players/:id`  one player, closer up
  """
  use Plug.Router
  alias Server.Dashboard.Stats

  plug :private
  plug Plug.Static, at: "/", from: {:server, "priv/dashboard"}, only: ~w(app.js style.css icon.svg)
  plug :match
  plug :fetch_query_params
  plug :dispatch

  get "/" do
    conn
    |> put_resp_content_type("text/html")
    |> send_file(200, Application.app_dir(:server, "priv/dashboard/index.html"))
  end

  get "/api/stats" do
    json(conn, 200, Stats.overview(days(conn.query_params["days"]), conn.query_params["tz"]))
  end

  get "/api/players/:id" do
    case Stats.player(id) do
      nil -> json(conn, 404, %{error: "not_found"})
      player -> json(conn, 200, player)
    end
  end

  match _ do
    send_resp(conn, 404, "not found")
  end

  # Nothing here is kept by a browser, framed by another page, or allowed to load anything from elsewhere.
  defp private(conn, _opts) do
    merge_resp_headers(conn, [
      {"cache-control", "no-store"},
      {"content-security-policy", "default-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"},
      {"x-content-type-options", "nosniff"},
      {"referrer-policy", "no-referrer"},
      {"x-robots-tag", "noindex"}
    ])
  end

  defp days(text) do
    case Integer.parse(text || "") do
      {n, ""} when n in 0..3650 -> n
      _ -> 30
    end
  end

  defp json(conn, status, body) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status, Jason.encode!(body))
  end
end
