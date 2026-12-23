// 교사 콘솔: 문제 세트 고르기 → 방 만들기(QR) → 출발 → 순위 → 전자칠판 복기(한 문제씩) → 결과 CSV.
// 교사도 로그인 없이 익명 인증으로 방 주인이 된다(같은 브라우저면 새로고침해도 이어서).
import { initializeApp } from "firebase/app";
import { getAuth, signInAnonymously, onAuthStateChanged, connectAuthEmulator } from "firebase/auth";
import {
  getDatabase, ref, get, set, update, remove, onValue, connectDatabaseEmulator,
} from "firebase/database";
import QRCode from "qrcode";
import { firebaseConfig, useEmulator, MAX_PLAYERS } from "./config.js";
import { readProblems, mathHtml, LETTERS } from "./csv.js";
import { nickname } from "./nicknames.js";
import { COURSES, THEMES, packSeed, courseOf, themeOf } from "./courses.js";

const app = initializeApp(firebaseConfig);
const auth = getAuth(app);
const db = getDatabase(app);
if (useEmulator()) {
  connectAuthEmulator(auth, "http://127.0.0.1:9099", { disableWarnings: true });
  connectDatabaseEmulator(db, "127.0.0.1", 9000);
}

const $ = (id) => document.getElementById(id);
const T = {
  uid: "", offset: 0, sets: [], set: null, csv: "", code: "",
  info: null, players: {}, pos: {}, results: {}, unsub: [], course: 0, theme: 0,
};
const now = () => Date.now() + T.offset;

onValue(ref(db, ".info/serverTimeOffset"), (s) => { T.offset = s.val() || 0; });

function show(step) {
  for (const el of document.querySelectorAll("[data-step]")) el.hidden = el.dataset.step !== step;
}

function setStatus(msg, bad = false) {
  $("status").textContent = msg;
  $("status").className = bad ? "status bad" : "status";
}

// ---------- 1. 문제 세트 ----------
async function loadSets() {
  try {
    const res = await fetch("sets/index.json", { cache: "no-store" });
    T.sets = await res.json();
  } catch (e) {
    T.sets = [];
  }
  const box = $("sets");
  box.innerHTML = "";
  T.sets.forEach((s, i) => {
    const b = document.createElement("button");
    b.className = "set";
    b.innerHTML = `<b>${s.name}</b><span>${s.note || ""}</span>`;
    b.onclick = () => pickSet(i);
    box.appendChild(b);
  });
}

async function pickSet(i) {
  const s = T.sets[i];
  const text = await (await fetch(`sets/${s.file}`, { cache: "no-store" })).text();
  useCsv(text, s.name);
}

function useCsv(text, name) {
  const { items, errors } = readProblems(text);
  T.csv = text;
  T.set = { name, items };
  const list = $("preview");
  list.innerHTML = items.map((it, k) =>
    `<li><b>${k + 1}.</b> ${mathHtml(it.question)} <span class="ans">정답 ${LETTERS[it.answer]}) ${mathHtml(it.options[it.answer])}</span></li>`).join("");
  $("preview-title").textContent = `${name} · ${items.length}문제`;
  $("errors").textContent = errors.join(" / ");
  $("make-room").disabled = items.length === 0 || errors.length > 0;
  $("preview-box").hidden = false;
}

$("csv-file").addEventListener("change", async (ev) => {
  const f = ev.target.files[0];
  if (!f) return;
  useCsv(await f.text(), f.name.replace(/\.csv$/i, ""));
});

// ---------- 코스·테마 ----------
// 문제 고르는 화면과 대기실, 두 곳에 같은 단추를 둔다(대기실에서 바꾸면 다음 출발부터).
function drawPickers() {
  const seed = T.info ? T.info.seed : packSeed(0, T.course, T.theme);
  const now_ = { course: courseOf(seed), theme: themeOf(seed) };
  for (const box of document.querySelectorAll("[data-pick]")) {
    const kind = box.dataset.pick;
    const list = kind === "course" ? COURSES : THEMES;
    box.innerHTML = "";
    list.forEach((c, i) => {
      const b = document.createElement("button");
      b.className = "set pick";
      b.type = "button";
      b.setAttribute("aria-pressed", String(i === now_[kind]));
      b.innerHTML = `<b>${i === now_[kind] ? "✓ " : ""}${c.name}${c.level ? ` · ${c.level}` : ""}</b><span>${c.note}</span>`;
      b.onclick = () => pickLand(kind, i);
      box.appendChild(b);
    });
  }
}

async function pickLand(kind, i) {
  if (T.info) {
    if (T.info.state !== "lobby") return;
    const seed = T.info.seed;
    const c = kind === "course" ? i : courseOf(seed);
    const t = kind === "theme" ? i : themeOf(seed);
    await update(ref(db, `rooms/${T.code}/info`), { seed: packSeed(seed, c, t) });
    return;
  }
  T[kind] = i;
  drawPickers();
}

// ---------- 2. 방 만들기 ----------
async function makeRoom() {
  $("make-room").disabled = true;
  for (let tries = 0; tries < 20; tries++) {
    const code = String(1000 + Math.floor(Math.random() * 9000));
    const snap = await get(ref(db, `rooms/${code}/info`));
    if (snap.exists()) continue;
    try {
      await set(ref(db, `rooms/${code}`), {
        info: {
          owner: T.uid, state: "lobby", createdAt: now(), round: 1, review: -1,
          problems: T.csv, setName: T.set.name.slice(0, 50), seed: packSeed(Math.floor(Math.random() * 1000), T.course, T.theme),
        },
      });
      localStorage.setItem("primerace-room", code);
      openRoom(code);
      return;
    } catch (e) {
      console.error(e);
    }
  }
  setStatus("방을 만들지 못했어요. 잠시 뒤 다시 해 봐요", true);
  $("make-room").disabled = false;
}

function joinUrl(code) {
  const u = new URL("index.html", location.href);
  u.search = "";
  u.searchParams.set("room", code);
  if (useEmulator()) u.searchParams.set("emu", "1");
  return u.toString();
}

function openRoom(code) {
  T.code = code;
  T.unsub.forEach((u) => u());
  const base = `rooms/${code}`;
  T.unsub = [
    onValue(ref(db, `${base}/info`), (s) => {
      T.info = s.val();
      if (!T.info) { closedRoom(); return; }
      if (!T.set) {
        const { items } = readProblems(T.info.problems);
        T.set = { name: T.info.setName, items };
        T.csv = T.info.problems;
      }
      render();
    }),
    onValue(ref(db, `${base}/players`), (s) => { T.players = s.val() || {}; render(); }),
    onValue(ref(db, `${base}/pos`), (s) => { T.pos = s.val() || {}; render(); }),
    onValue(ref(db, `${base}/results`), (s) => { T.results = s.val() || {}; render(); }),
  ];
  $("room-code").textContent = code;
  $("join-url").textContent = joinUrl(code);
  QRCode.toCanvas($("qr"), joinUrl(code), { width: 360, margin: 1, color: { dark: "#2e222f", light: "#ffffff" } });
}

function closedRoom() {
  T.unsub.forEach((u) => u());
  T.unsub = [];
  T.code = "";
  T.info = null;
  drawPickers();
  $("make-room").disabled = !T.set;
  localStorage.removeItem("primerace-room");
  show("set");
}

// ---------- 3. 진행 ----------
function nickOf(uid) {
  const p = T.players[uid];
  return p && T.info ? nickname(p.slot, T.info.seed) : "?";
}

const DNF = 999;  // 학생 게임이 "선생님이 끝내서 결승 못 함"일 때 보내는 기록(999.9)

function roundResults() {
  const r = T.info ? T.info.round : 0;
  return Object.entries(T.results).filter(([, v]) => v.round === r);
}

function ranking() {
  const fin = roundResults().map(([uid, v]) => ({ uid, nick: nickOf(uid), done: true, ...v }));
  fin.sort((a, b) => a.time - b.time);
  const finished = new Set(fin.map((f) => f.uid));
  const run = Object.entries(T.pos)
    .filter(([uid, p]) => !finished.has(uid) && T.info && p.r === T.info.round)
    .map(([uid, p]) => ({ uid, nick: nickOf(uid), done: false, s: p.s }));
  run.sort((a, b) => b.s - a.s);
  return fin.concat(run);
}

function render() {
  if (!T.info) return;
  const st = T.info.state;
  const n = Object.keys(T.players).length;
  $("count").textContent = `${n}명 들어옴 (최대 ${MAX_PLAYERS}명)`;
  $("set-name").textContent = `${T.info.setName} · ${T.set ? T.set.items.length : "?"}문제 · ${T.info.round}번째 판 · ${COURSES[courseOf(T.info.seed)].name} · ${THEMES[themeOf(T.info.seed)].name}`;
  $("nicks").innerHTML = Object.keys(T.players)
    .sort((a, b) => T.players[a].slot - T.players[b].slot)
    .map((uid) => `<span class="nick">${nickOf(uid)}</span>`).join("");
  if (st === "lobby") { show("lobby"); drawPickers(); }
  else if (st === "race" || st === "done") show("race");
  else if (st === "review") show("review");
  if (st === "race" || st === "done") renderRace();
  if (st === "review") renderReview();
}

function renderRace() {
  const left = Math.ceil((T.info.startAt - now()) / 1000);
  $("race-title").textContent = T.info.state === "done" ? "레이스 끝" : left > 0 ? `출발까지 ${left}초` : "달리는 중";
  const rows = ranking();
  const fin = rows.filter((r) => r.done && r.time < DNF).length;
  $("finish-count").textContent = `결승 ${fin} / ${Object.keys(T.players).length}명`;
  $("ranking").innerHTML = rows.map((r, i) =>
    `<li class="${r.done ? "done" : ""}"><b>${i + 1}</b> ${r.nick} <span>${r.done ? `${r.time < DNF ? fmt(r.time) : "결승 못 함"} · 정답 ${r.correct}` : `${Math.round(r.s)}m`}</span></li>`).join("");
}

function fmt(t) {
  const m = Math.floor(t / 60);
  return `${m}:${(t - m * 60).toFixed(1).padStart(4, "0")}`;
}

async function startRace() {
  await update(ref(db, `rooms/${T.code}/info`), { state: "race", startAt: now() + 6000, review: -1 });
}

async function endRace() {
  await update(ref(db, `rooms/${T.code}/info`), { state: "done" });
}

async function nextRound() {
  await update(ref(db, `rooms/${T.code}`), {
    "info/state": "lobby", "info/round": T.info.round + 1, "info/review": -1, pos: null,
  });
}

// ---------- 4. 복기(전자칠판) ----------
function counts(k) {
  const c = [0, 0, 0, 0];
  for (const [, v] of roundResults()) {
    const ch = Number(String(v.choices).split(",")[k]);
    if (ch >= 0 && ch < 4) c[ch] += 1;
  }
  return c;
}

function renderReview() {
  const items = T.set ? T.set.items : [];
  const k = T.info.review;
  if (k < 0 || k >= items.length) {
    // 요약: 문제별 정답률
    $("review-body").innerHTML = `<h2>문제별 정답률</h2><ol class="summary">${items.map((it, i) => {
      const c = counts(i); const tot = c.reduce((a, b) => a + b, 0);
      const pct = tot ? Math.round((c[it.answer] / tot) * 100) : 0;
      return `<li><span>${i + 1}. ${mathHtml(it.question)}</span><span class="bar"><i style="width:${pct}%"></i></span><b>${pct}%</b></li>`;
    }).join("")}</ol>`;
    $("review-pos").textContent = "요약";
    return;
  }
  const it = items[k];
  const c = counts(k);
  const tot = c.reduce((a, b) => a + b, 0) || 1;
  let worst = -1;
  c.forEach((v, i) => { if (i !== it.answer && v > 0 && (worst < 0 || v > c[worst])) worst = i; });
  $("review-pos").textContent = `${k + 1} / ${items.length}`;
  $("review-body").innerHTML = `
    <h2>${k + 1}. ${mathHtml(it.question)}</h2>
    <ul class="opts">${it.options.map((o, i) => `
      <li class="lane${i} ${i === it.answer ? "right" : ""}">
        <b>${LETTERS[i]}) ${mathHtml(o)}</b>
        <span class="bar"><i style="width:${Math.round((c[i] / tot) * 100)}%"></i></span>
        <em>${c[i]}명${i === it.answer ? " · 정답" : ""}</em>
      </li>`).join("")}</ul>
    <p class="explain">해설: ${mathHtml(it.explain)}</p>
    ${worst >= 0 && it.miscon[worst] ? `<p class="miscon">가장 많이 고른 오답 ${LETTERS[worst]}: ${mathHtml(it.miscon[worst])}</p>` : ""}
    <p class="ask">생각해 보기: ${worst >= 0 ? `${LETTERS[worst]}를 고른 친구는 어떻게 생각했을까요?` : "모두 맞혔어요! 이유를 말로 설명해 볼까요?"}</p>`;
}

async function setReview(k) {
  const items = T.set ? T.set.items.length : 0;
  await update(ref(db, `rooms/${T.code}/info`), { state: "review", review: Math.max(-1, Math.min(items, k)) });
}

// ---------- 5. 결과 CSV(별명 기준, 개인정보 없음) ----------
function downloadCsv() {
  const items = T.set ? T.set.items : [];
  const head = ["순위", "별명", "기록(초)", "정답 수"].concat(items.map((_, i) => `${i + 1}번 고른 답`));
  const lines = [head.join(",")];
  ranking().filter((r) => r.done).forEach((r, i) => {
    const ch = String(r.choices).split(",").map((x) => (Number(x) >= 0 ? LETTERS[Number(x)] : "-"));
    lines.push([r.time < DNF ? i + 1 : "-", r.nick, r.time < DNF ? r.time : "결승 못 함", r.correct].concat(ch).join(","));
  });
  const blob = new Blob(["\uFEFF" + lines.join("\r\n")], { type: "text/csv" });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = `소인수레이싱_방${T.code}_${T.info.round}판.csv`;
  a.click();
}

async function closeRoom() {
  if (!confirm("방을 닫을까요? 이 방의 기록이 모두 지워져요. 필요하면 먼저 결과 CSV를 받아 두세요.")) return;
  await remove(ref(db, `rooms/${T.code}`));
}

// ---------- 시작 ----------
$("make-room").onclick = makeRoom;
$("start").onclick = startRace;
$("end").onclick = endRace;
$("again").onclick = nextRound;
$("again2").onclick = nextRound;
$("to-review").onclick = () => setReview(0);
$("prev").onclick = () => setReview(T.info.review < 0 ? T.set.items.length - 1 : T.info.review - 1);
$("next").onclick = () => setReview(T.info.review < 0 ? 0 : T.info.review + 1);
$("csv").onclick = downloadCsv;
$("csv2").onclick = downloadCsv;
for (const id of ["close", "close2", "close3"]) $(id).onclick = closeRoom;
document.addEventListener("keydown", (e) => {
  if (T.info && T.info.state === "review") {
    if (e.key === "ArrowRight" || e.key === "PageDown" || e.key === " ") $("next").click();
    if (e.key === "ArrowLeft" || e.key === "PageUp") $("prev").click();
  }
});
setInterval(() => { if (T.info && T.info.state === "race") renderRace(); }, 500);

window.PrimeTeacher = { state: () => T };  // 자동 시험용

drawPickers();
show("wait");
onAuthStateChanged(auth, async (user) => {
  if (!user) return;
  T.uid = user.uid;
  await loadSets();
  const saved = localStorage.getItem("primerace-room");
  if (saved) {
    const snap = await get(ref(db, `rooms/${saved}/info`));
    if (snap.exists() && snap.val().owner === T.uid) { openRoom(saved); return; }
    localStorage.removeItem("primerace-room");
  }
  show("set");
});
signInAnonymously(auth).catch((e) => { console.error(e); setStatus("연결하지 못했어요. 인터넷을 확인해 주세요", true); });
