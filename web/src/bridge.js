// 학생 게임(Godot 웹)과 Firebase를 잇는 다리. Godot는 JavaScriptBridge로 window.PrimeNet을 부른다.
// Godot 쪽은 version()이 바뀌었을 때만 state()(JSON 글자)를 읽어 간다.
import { initializeApp } from "firebase/app";
import { getAuth, signInAnonymously, onAuthStateChanged, connectAuthEmulator } from "firebase/auth";
import {
  getDatabase, ref, get, set, onValue, onChildAdded, onChildChanged, onChildRemoved,
  runTransaction, onDisconnect, connectDatabaseEmulator, off,
} from "firebase/database";
import { firebaseConfig, useEmulator, MAX_PLAYERS } from "./config.js";

const app = initializeApp(firebaseConfig);
const auth = getAuth(app);
const db = getDatabase(app);
if (useEmulator()) {
  connectAuthEmulator(auth, "http://127.0.0.1:9099", { disableWarnings: true });
  connectDatabaseEmulator(db, "127.0.0.1", 9000);
}

const S = {
  status: "idle",      // idle / auth / joining / joined / error
  uid: "",
  room: "",
  slot: -1,
  info: null,          // {state, startAt, round, review, problems, setName, seed}
  players: {},         // uid → {slot, look}
  pos: {},             // uid → {s, d, v, t, r}
  results: {},         // uid → {time, correct, choices, round}
  offset: 0,           // 서버 시각 - 내 시각(ms)
  error: "",
  connected: false,
};
let version = 1;
let unsub = [];
const bump = () => { version += 1; };

onValue(ref(db, ".info/serverTimeOffset"), (snap) => { S.offset = snap.val() || 0; bump(); });
onValue(ref(db, ".info/connected"), (snap) => { S.connected = snap.val() === true; bump(); });

function ensureAuth() {
  return new Promise((resolve, reject) => {
    const stop = onAuthStateChanged(auth, (user) => {
      if (user) { stop(); S.uid = user.uid; resolve(user.uid); }
    });
    signInAnonymously(auth).catch((e) => { stop(); reject(e); });
  });
}

function fail(msg) {
  S.status = "error";
  S.error = msg;
  bump();
}

function watch(code) {
  unsub.forEach((u) => u());
  unsub = [];
  const base = `rooms/${code}`;
  unsub.push(onValue(ref(db, `${base}/info`), (snap) => {
    S.info = snap.val();
    if (!S.info && S.status === "joined") fail("선생님이 방을 닫았어요");
    bump();
  }));
  for (const key of ["players", "pos", "results"]) {
    const r = ref(db, `${base}/${key}`);
    unsub.push(onChildAdded(r, (s) => { S[key][s.key] = s.val(); bump(); }));
    unsub.push(onChildChanged(r, (s) => { S[key][s.key] = s.val(); bump(); }));
    unsub.push(onChildRemoved(r, (s) => { delete S[key][s.key]; bump(); }));
  }
}

async function join(code, look) {
  code = String(code).trim();
  if (!/^[0-9]{4}$/.test(code)) return fail("방 번호는 숫자 4자리예요");
  S.status = "joining"; S.error = ""; S.room = code; S.players = {}; S.pos = {}; S.results = {}; bump();
  try {
    await ensureAuth();
    const info = await get(ref(db, `rooms/${code}/info`));
    if (!info.exists()) return fail("없는 방 번호예요. 선생님 화면의 번호를 확인해요");
    const mine = await get(ref(db, `rooms/${code}/players/${S.uid}`));
    let slot;
    if (mine.exists()) {
      slot = mine.val().slot;               // 새로고침해도 같은 칸·같은 별명
    } else {
      const tx = await runTransaction(ref(db, `rooms/${code}/nextSlot`), (v) => {
        const n = v || 0;
        return n >= MAX_PLAYERS ? undefined : n + 1;
      });
      if (!tx.committed) return fail("방이 가득 찼어요(30명)");
      slot = tx.snapshot.val() - 1;
    }
    await set(ref(db, `rooms/${code}/players/${S.uid}`), { slot, look: String(look || "0,0,0") });
    onDisconnect(ref(db, `rooms/${code}/pos/${S.uid}`)).remove();
    S.slot = slot;
    S.status = "joined";
    watch(code);
    bump();
  } catch (e) {
    console.error(e);
    fail("연결하지 못했어요. 인터넷을 확인하고 다시 해 봐요");
  }
}

function sendPos(s, d, v, round) {
  if (S.status !== "joined") return;
  set(ref(db, `rooms/${S.room}/pos/${S.uid}`), {
    s: Math.round(s * 10) / 10, d: Math.round(d * 10) / 10, v: Math.round(v * 10) / 10,
    t: Date.now() + S.offset, r: round | 0,
  }).catch(() => {});
}

function sendResult(time, correct, choices, round) {
  if (S.status !== "joined") return;
  set(ref(db, `rooms/${S.room}/results/${S.uid}`), {
    time: Math.round(time * 10) / 10, correct: correct | 0, choices: String(choices), round: round | 0,
  }).catch((e) => console.error(e));
}

function leave() {
  unsub.forEach((u) => u());
  unsub = [];
  S.status = "idle"; S.room = ""; S.slot = -1; S.info = null; S.players = {}; S.pos = {}; S.results = {};
  bump();
}

window.PrimeNet = {
  join, sendPos, sendResult, leave,
  version: () => version,
  state: () => JSON.stringify(S),
  serverNow: () => Date.now() + S.offset,
  roomParam: () => new URLSearchParams(location.search).get("room") || "",
};
