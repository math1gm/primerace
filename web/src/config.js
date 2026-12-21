// Firebase 웹 앱 설정(공개돼도 되는 값: 보안은 익명 인증 + database.rules.json 규칙이 맡는다)
export const firebaseConfig = {
  apiKey: "AIzaSyCCjFjUgaeyKGHXjB1m4qkVjlkhMauE_6g",
  authDomain: "primerace-b7df9.firebaseapp.com",
  databaseURL: "https://primerace-b7df9-default-rtdb.asia-southeast1.firebasedatabase.app",
  projectId: "primerace-b7df9",
  storageBucket: "primerace-b7df9.firebasestorage.app",
  messagingSenderId: "118982228399",
  appId: "1:118982228399:web:739fc4db113c059b48175a",
};

// 주소에 ?emu=1 이 있으면 내 컴퓨터의 Firebase 에뮬레이터에 붙는다(개발·자동 시험용)
export function useEmulator() {
  return new URLSearchParams(location.search).get("emu") === "1";
}

export const MAX_PLAYERS = 30;
