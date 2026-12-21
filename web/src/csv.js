// 문제 CSV 읽기(Godot의 problem_set.gd와 같은 열). 큰따옴표로 감싼 칸, 칸 안 쉼표·줄바꿈 지원.
export function parseCsv(text) {
  const rows = [];
  let row = [], cell = "", q = false;
  text = text.replace(/^\uFEFF/, "");
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (q) {
      if (c === '"' && text[i + 1] === '"') { cell += '"'; i++; }
      else if (c === '"') q = false;
      else cell += c;
    } else if (c === '"') q = true;
    else if (c === ",") { row.push(cell); cell = ""; }
    else if (c === "\n" || c === "\r") {
      if (c === "\r" && text[i + 1] === "\n") i++;
      row.push(cell); rows.push(row); row = []; cell = "";
    } else cell += c;
  }
  if (cell !== "" || row.length) { row.push(cell); rows.push(row); }
  return rows;
}

const LETTERS = ["A", "B", "C", "D"];

// 문제 목록과 오류 목록
export function readProblems(text) {
  const items = [], errors = [];
  parseCsv(text).forEach((row, i) => {
    if (i === 0) return;
    if (row.length === 1 && row[0].trim() === "") return;
    if (row.length < 8) { errors.push(`${i + 1}번째 줄: 칸이 모자라요`); return; }
    const answer = LETTERS.indexOf(row[6].trim().toUpperCase());
    const options = row.slice(2, 6).map((s) => s.trim());
    if (!row[1].trim() || options.includes("")) { errors.push(`${i + 1}번째 줄: 문제나 보기가 비었어요`); return; }
    if (answer < 0) { errors.push(`${i + 1}번째 줄: 정답은 A~D 중 하나`); return; }
    items.push({
      question: row[1].trim(), options, answer, explain: (row[7] || "").trim(),
      miscon: [9, 10, 11, 12].map((k) => (row[k] || "").trim()),
    });
  });
  return { items, errors };
}

// 화면용: 2^3, 2^□, 2^(n+1) → 위 첨자 HTML(그 밖의 글자는 안전하게 바꿈)
export function mathHtml(s) {
  const esc = String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  return esc
    .replace(/\^\(([^)]+)\)/g, "<sup>$1</sup>")
    .replace(/\^([0-9]+|[□?a-z+\-])/g, (_, e) => `<sup>${e === "?" ? "□" : e}</sup>`);
}

export { LETTERS };
