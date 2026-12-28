// The private stats dashboard (Server.Dashboard). Asks /api/stats for everything, once a minute while the page is
// showing, and draws it. Names and ids go in as text, never as HTML.
"use strict";

const $ = (id) => document.getElementById(id);
const WEEK = 7 * 864e5;
const RANGES = [[7, "7 days"], [30, "30 days"], [90, "90 days"], [0, "All time"]];
const EVERY_MS = 60_000;

let stats = null;
let days = 30;
let sort = { key: "last_played", down: true };

// ---- Saying things ---------------------------------------------------------------------------------------

function el(tag, props = {}, ...children) {
  const node = document.createElement(tag);
  for (const [k, v] of Object.entries(props)) {
    if (v == null || v === false) continue;
    if (k.startsWith("on")) node.addEventListener(k.slice(2), v);
    else if (k === "class") node.className = v;
    else if (k === "style") Object.assign(node.style, v);
    else node.setAttribute(k, v);
  }
  node.append(...children.flat().filter((c) => c != null && c !== false));
  return node;
}

function svg(tag, attrs, ...children) {
  const node = document.createElementNS("http://www.w3.org/2000/svg", tag);
  for (const [k, v] of Object.entries(attrs)) node.setAttribute(k, v);
  node.append(...children);
  return node;
}

const num = (n) => Math.round(n).toLocaleString();
const some = (n, one, many = one + "s") => `${num(n)} ${n === 1 ? one : many}`;

function span(seconds) {
  if (seconds == null) return "–";
  if (seconds < 60) return `${Math.round(seconds)}s`;
  const m = Math.round(seconds / 60);
  if (m < 60) return `${m}m`;
  const h = Math.floor(m / 60);
  return h < 100 ? `${h}h ${m % 60}m` : `${num(m / 60)}h`;
}

function ago(ms) {
  if (ms == null) return "–";
  const m = Math.max(0, (stats.now - ms) / 60e3);
  if (m < 1) return "just now";
  if (m < 60) return `${Math.floor(m)}m ago`;
  if (m < 60 * 24) return `${Math.floor(m / 60)}h ago`;
  if (m < 60 * 24 * 14) return `${some(Math.floor(m / 60 / 24), "day")} ago`;
  return date(ms);
}

const date = (ms) => new Date(ms).toLocaleDateString(undefined, { day: "numeric", month: "short", year: "numeric" });
const moment = (ms) => new Date(ms).toLocaleString(undefined, { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
// A day comes as "2026-12-27", already in this browser's time zone.
const day = (text) => new Date(text + "T12:00").toLocaleDateString(undefined, { day: "numeric", month: "short" });
const nameOf = (p) => p.name || "Not named yet";
// 100% is only ever a full bond, never one rounded up to it.
const percent = (b) => `${b >= 1 ? 100 : Math.min(99, Math.round(b * 100))}%`;

// ---- The front page --------------------------------------------------------------------------------------

function draw() {
  const { players } = stats;
  const here = players.filter((p) => p.here);
  $("now-count").textContent = num(here.length);
  $("now-peak").textContent = `Most at once today: ${num(stats.daily.at(-1).peak)}`;
  $("now-list").replaceChildren(...here.map((p) => el("li", {}, el("span", { class: "dot" }), `${nameOf(p)}, ${p.here}`)));

  const met = players.filter((p) => p.met).length;
  const sum = (key) => players.reduce((t, p) => t + p[key], 0);
  const sittings = sum("sittings");
  const before = sum("before");
  const tracked = sum("seconds") - before;
  const recent = (key) => players.filter((p) => p[key] != null && stats.now - p[key] < WEEK).length;

  $("tiles").replaceChildren(
    tile("Players", num(met), `with a companion, of ${num(players.length)} who ever connected`),
    tile("Seen in the last 7 days", num(recent("last_played"))),
    tile("New in the last 7 days", num(recent("joined"))),
    tile("Total play time", span(tracked + before), before > 0 && `${span(before)} of it from before sessions were recorded`),
    tile("Average session", sittings ? span(tracked / sittings) : "–", sittings ? `over ${some(sittings, "session")}` : "none recorded yet"),
    tile("Coins held", num(sum("coins")), "by everyone together"),
  );

  drawPlayers();
  drawDays();
  drawWorlds();
}

const tile = (label, value, sub) => el("div", {}, el("dt", {}, label), el("dd", {}, value), sub && el("dd", { class: "sub" }, sub));

const COLUMNS = [
  { key: "name", label: "Player", text: true },
  { key: "last_played", label: "Last seen", show: (p) => (p.here ? `now, in ${p.here}` : ago(p.last_played)), order: (p) => (p.here ? Infinity : p.last_played) },
  { key: "seconds", label: "Play time", show: (p) => span(p.seconds) },
  { key: "sittings", label: "Sessions", show: (p) => num(p.sittings) },
  { key: "average", label: "Average session", show: (p) => span(p.average) },
  { key: "bond", label: "Bond", show: bond },
  { key: "secrets", label: "Secrets", show: (p) => `${p.secrets} of ${stats.secrets}` },
  { key: "coins", label: "Coins", show: (p) => num(p.coins) },
  { key: "friends", label: "Friends", show: (p) => num(p.friends) },
  { key: "joined", label: "Joined", show: (p) => date(p.joined) },
];

function bond(p) {
  if (p.bond == null) return p.met ? "–" : "not met yet";
  return [el("span", { class: "meter" }, el("i", { style: { width: `${p.bond * 100}%` } })), el("span", { class: "percent" }, percent(p.bond))];
}

function drawPlayers() {
  const want = $("search").value.trim().toLowerCase();
  const who = $("who").value;
  const column = COLUMNS.find((c) => c.key === sort.key);
  const value = column.order || ((p) => p[sort.key]);

  const shown = stats.players
    .filter((p) => who === "all" || p.here || (who === "met" ? p.met : stats.now - p.last_played < WEEK))
    .filter((p) => !want || nameOf(p).toLowerCase().includes(want) || p.id === want)
    .sort((a, b) => {
      const [x, y] = [value(a), value(b)];
      if (x == null || y == null) return (x == null) - (y == null); // what isn't known goes last, either way up
      const by = column.text ? x.localeCompare(y) : x === y ? 0 : x < y ? -1 : 1;
      return sort.down ? -by : by;
    });

  $("players").tHead.replaceChildren(
    el("tr", {}, COLUMNS.map((c) => {
      const on = c.key === sort.key;
      const press = () => {
        sort = { key: c.key, down: on ? !sort.down : !c.text };
        drawPlayers();
        $("players").querySelector(`[data-key=${c.key}]`).focus();
      };
      return el("th", { scope: "col", "aria-sort": on && (sort.down ? "descending" : "ascending") },
        el("button", { type: "button", "data-key": c.key, onclick: press }, c.label, on && (sort.down ? " ↓" : " ↑")));
    })));

  $("players").tBodies[0].replaceChildren(
    ...(shown.length ? shown.map((p) => el("tr", {},
      el("th", { scope: "row" }, p.here && el("span", { class: "dot" }), el("button", { type: "button", class: "name", onclick: () => open(p) }, nameOf(p))),
      COLUMNS.slice(1).map((c) => el("td", {}, c.show(p))))) : [nothing(COLUMNS.length, "Nobody to show.")]));

  $("players-note").textContent =
    `${num(shown.length)} of ${some(stats.players.length, "player")}. All time, whatever the range below. ` +
    "A session ends once somebody has been away for 10 minutes; a game left open counts as playing.";
}

const nothing = (columns, words) => el("tr", {}, el("td", { colspan: columns, class: "empty" }, words));

// ---- Over time ------------------------------------------------------------------------------------------

function drawDays() {
  $("range").replaceChildren(...RANGES.map(([n, label]) =>
    el("button", { type: "button", "aria-pressed": String(n === days), onclick: () => { days = n; load(); drawDays(); } }, label)));

  const daily = stats.daily;
  const top = daily.reduce((a, d) => (d.peak > a.peak ? d : a));
  $("peak-note").textContent = top.peak > 0 ? `Highest: ${num(top.peak)}, on ${day(top.day)}` : "Nobody yet";
  columns($("chart-peak"), daily, (d) => d.peak, "Most online at once each day", true);
  columns($("chart-players"), daily, (d) => d.players, "Players each day", true);
  columns($("chart-hours"), daily, (d) => d.seconds / 3600, "Hours played each day");

  $("days").tHead.replaceChildren(el("tr", {}, ["Day", "Most at once", "Players", "New", "Play time"].map((h) => el("th", { scope: "col" }, h))));
  $("days").tBodies[0].replaceChildren(...[...daily].reverse().map((d) =>
    el("tr", {}, el("th", { scope: "row" }, day(d.day)), el("td", {}, num(d.peak)), el("td", {}, num(d.players)), el("td", {}, num(d.new)), el("td", {}, span(d.seconds)))));
}

// A round top for the axis, and its middle line only when that's a whole number or the scale is small enough for halves.
function scale(most) {
  if (most <= 0) return [1];
  const size = 10 ** Math.floor(Math.log10(most));
  const top = [1, 2, 4, 5, 10].map((n) => n * size).find((n) => n >= most * 0.999);
  return [top / 2, top];
}

// `whole`: what's counted comes in ones, so the axis does too.
function columns(box, data, value, title, whole = false) {
  const width = Math.max(260, box.clientWidth);
  const [height, left, bottom, top] = [box.clientHeight, 40, 22, 8];
  const ticks = scale(Math.max(...data.map(value), 0)).filter((t) => !whole || Number.isInteger(t));
  const most = ticks.at(-1);
  const y = (v) => top + (height - top - bottom) * (1 - v / most);
  const slot = (width - left) / data.length;
  const bar = Math.max(1, Math.min(24, slot - 2));

  const root = svg("svg", { viewBox: `0 0 ${width} ${height}`, role: "img", tabindex: 0, "aria-label": `${title}, ${data.length} days. Left and right step through them.` });
  for (const t of [0, ...ticks]) {
    root.append(
      svg("line", { class: t ? "grid" : "base", x1: left, x2: width, y1: y(t), y2: y(t) }),
      svg("text", { x: left - 8, y: y(t) + 4, "text-anchor": "end" }, t.toLocaleString(undefined, { maximumFractionDigits: 2 })));
  }

  const every = Math.ceil(data.length / Math.max(2, Math.floor((width - left) / 80)));
  const groups = data.map((d, i) => {
    const x = left + slot * i;
    const v = value(d);
    const g = svg("g", {}, svg("rect", { class: "slot", x, y: top, width: slot, height: height - top - bottom }));
    if (v > 0) {
      const [bx, by, h] = [x + (slot - bar) / 2, y(v), y(0) - y(v)];
      const r = Math.min(4, bar / 2, h);
      g.append(svg("path", { class: "column", d: `M${bx},${by + h}v${-(h - r)}q0,${-r} ${r},${-r}h${bar - 2 * r}q${r},0 ${r},${r}v${h - r}z` }));
    }
    g.addEventListener("pointermove", (e) => tip(d, e.clientX, e.clientY));
    g.addEventListener("pointerleave", untip);
    root.append(g);
    if ((data.length - 1 - i) % every === 0) {
      root.append(svg("text", { x: Math.min(x + slot / 2, width - 20), y: height - 4, "text-anchor": "middle" }, day(d.day)));
    }
    return g;
  });

  let at = -1;
  const step = (to) => {
    groups[at]?.classList.remove("on");
    at = to;
    if (at < 0) return untip();
    groups[at].classList.add("on");
    const r = groups[at].getBoundingClientRect();
    tip(data[at], r.right, r.top + 20);
  };
  root.addEventListener("keydown", (e) => {
    const by = { ArrowLeft: -1, ArrowRight: 1 }[e.key];
    if (!by) return;
    e.preventDefault();
    step(at < 0 ? data.length - 1 : Math.min(data.length - 1, Math.max(0, at + by)));
  });
  root.addEventListener("blur", () => step(-1));
  box.replaceChildren(root);
}

function tip(d, x, y) {
  const t = $("tip");
  t.replaceChildren(...[
    el("div", { class: "quiet" }, day(d.day)),
    el("div", {}, el("b", {}, num(d.players)), d.players === 1 ? " player" : " players", d.new > 0 && `, ${num(d.new)} new`),
    d.players > 0 && el("div", {}, "at most ", el("b", {}, num(d.peak)), " online at once"),
    el("div", {}, el("b", {}, span(d.seconds)), " played")].filter(Boolean));
  t.hidden = false;
  t.style.left = `${Math.min(x + 14, innerWidth - t.offsetWidth - 8)}px`;
  t.style.top = `${Math.max(8, y - t.offsetHeight - 10)}px`;
}

const untip = () => { $("tip").hidden = true; };

function drawWorlds() {
  const met = stats.players.filter((p) => p.met).length;
  const most = Math.max(1, ...stats.worlds.map((w) => w.seconds));
  $("worlds").tHead.replaceChildren(el("tr", {},
    el("th", { scope: "col" }, "World"), el("th", { scope: "col" }, "Online now"), el("th", { scope: "col", class: "left" }, "Time spent there"),
    ["Most at once", "Players", "Visits", "Ever found its secret"].map((h) => el("th", { scope: "col" }, h))));
  $("worlds").tBodies[0].replaceChildren(...stats.worlds.map((w) => el("tr", {},
    el("th", { scope: "row" }, w.name),
    el("td", {}, w.here > 0 && el("span", { class: "dot" }), num(w.here)),
    el("td", { class: "spent left" }, el("div", {}, w.seconds > 0 && el("i", { style: { width: `${(w.seconds / most) * 75}%` } }), w.seconds > 0 ? span(w.seconds) : "–")),
    el("td", {}, num(w.peak)), el("td", {}, num(w.players)), el("td", {}, num(w.visits)),
    el("td", {}, w.found == null ? "–" : `${num(w.found)} of ${num(met)}`))));
}

// ---- One player -----------------------------------------------------------------------------------------

async function open(p) {
  const sheet = $("player");
  const top = el("div", { class: "bar" },
    el("div", {}, el("h2", { id: "player-name" }, nameOf(p)), el("code", { class: "quiet", title: "Their id, for Server.Admin" }, p.id)),
    el("button", { type: "button", class: "close", onclick: () => sheet.close() }, "Close"));
  const body = el("div", {}, el("p", { class: "quiet" }, "Loading…"));
  sheet.replaceChildren(top, body);
  if (!sheet.open) sheet.showModal();

  let more;
  try {
    more = await ask(`api/players/${p.id}`);
  } catch (e) {
    body.replaceChildren(el("p", { class: "problem" }, `Couldn't load them: ${e.message}`));
    return;
  }

  const fact = (label, value) => el("div", {}, el("dt", {}, label), el("dd", {}, value));
  const table = (heads, rows, empty) => el("div", { class: "scroll" }, el("table", {},
    el("thead", {}, el("tr", {}, heads.map((h) => el("th", { scope: "col" }, h)))),
    el("tbody", {}, rows.length ? rows.map((r) => el("tr", {}, r.map((c) => el("td", {}, c)))) : nothing(heads.length, empty))));

  body.replaceChildren(
    el("dl", { class: "facts" },
      fact("Last seen", p.here ? `now, in ${p.here}` : ago(p.last_played)),
      fact("Joined", date(p.joined)),
      fact("Play time", span(p.seconds)),
      more.before > 0 && fact("Before sessions were recorded", span(more.before)),
      fact("Sessions", num(p.sittings)),
      fact("Average session", span(p.average)),
      fact("Bond", p.bond == null ? "–" : percent(p.bond)),
      fact("Companion", p.animal || (p.met ? "–" : "not met yet")),
      fact("Coins", num(p.coins)),
      fact("Coins earned, ever", num(more.earned)),
      fact("Coins spent, ever", num(more.spent)),
      fact("Friends", num(p.friends)),
      fact("House", more.house ? "yes" : "no"),
      fact("Fish in the tank", num(more.tank)),
      fact("Devices", num(more.devices))),
    el("h3", {}, "Latest sessions"),
    table(["Started", "Where", "Length"], more.sittings.map((s) => [moment(s.started), s.worlds.join(", "), span(s.seconds)]), "None recorded yet."),
    el("h3", {}, "Where their time goes"),
    table(["World", "Visits", "Time"], more.worlds.map((w) => [w.name, num(w.visits), span(w.seconds)]), "None recorded yet."),
    el("h3", {}, `Secrets found, ${p.secrets} of ${stats.secrets}`),
    table(["World", "Keepsake", "Found"], more.secrets.map((s) => [s.world, s.keepsake || "–", date(s.at)]), "None yet."));
}

$("player").addEventListener("click", (e) => { if (e.target === e.currentTarget) e.currentTarget.close(); });

// ---- Asking ---------------------------------------------------------------------------------------------

async function ask(path) {
  const answer = await fetch(path);
  if (!answer.ok) throw new Error(`the dashboard answered ${answer.status}`);
  return answer.json();
}

let asked = 0;
async function load() {
  const mine = ++asked;
  const tz = Intl.DateTimeFormat().resolvedOptions().timeZone;
  try {
    const fresh = await ask(`api/stats?days=${days}&tz=${encodeURIComponent(tz)}`);
    if (mine !== asked) return; // another range was picked meanwhile
    stats = fresh;
    $("main").hidden = false;
    $("asof").className = "quiet";
    $("asof").textContent = `As of ${new Date(stats.now).toLocaleTimeString(undefined, { hour: "2-digit", minute: "2-digit" })}, days in ${stats.tz}`;
    draw();
  } catch (e) {
    if (mine !== asked) return;
    $("asof").className = "problem";
    $("asof").textContent = `Couldn't refresh: ${e.message}. ${stats ? "Showing what there was before. " : ""}Trying again in a minute.`;
  }
}

$("search").addEventListener("input", drawPlayers);
$("who").addEventListener("change", drawPlayers);
let resized;
addEventListener("resize", () => { clearTimeout(resized); resized = setTimeout(() => stats && drawDays(), 150); });
document.addEventListener("visibilitychange", () => { if (!document.hidden) load(); });
setInterval(() => { if (!document.hidden) load(); }, EVERY_MS);
load();
