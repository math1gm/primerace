class_name ProblemSet
extends RefCounted
## 문제 파일(CSV, UTF-8) 읽기.
## 열: 번호,문제,A,B,C,D,정답,해설,생각시간,오개념A,오개념B,오개념C,오개념D
## 정답은 A~D 중 하나(정답 코스 1개). 생각시간(초)은 문제가 뜬 뒤 갈림길까지 걸리는 시간이다.
## 오개념 칸은 비워도 된다(그 보기를 고르면 해설만 보여 준다).
## 지수는 2³처럼 위 첨자로 쓰거나 2^3, 2^□, 2^?, 2^(12)처럼 ^로 써도 된다(SupFont가 위 첨자로 바꿈).

const MIN_THINK := 4.0
const MAX_THINK := 40.0
const DEFAULT_THINK := 15.0

var items: Array[Dictionary] = []
var errors: Array[String] = []


static func from_file(path: String) -> ProblemSet:
	var ps := ProblemSet.new()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		ps.errors.append("문제 파일을 열 수 없어요: %s" % path)
		return ps
	var rows: Array[PackedStringArray] = []
	while not f.eof_reached():
		var row: PackedStringArray = f.get_csv_line()
		rows.append(row)
	ps._parse(rows)
	return ps


static func from_text(text: String) -> ProblemSet:
	var tmp := "user://_problems_tmp.csv"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	return from_file(tmp)


func _parse(rows: Array[PackedStringArray]) -> void:
	var line := 0
	for row in rows:
		line += 1
		if line == 1:
			continue  # 머리글
		if row.size() == 0 or (row.size() == 1 and row[0].strip_edges() == ""):
			continue
		if row.size() < 8:
			errors.append("%d번째 줄: 칸이 모자라요(번호,문제,A,B,C,D,정답,해설 필요)" % line)
			continue
		var q := SupFont.normalize(row[1].strip_edges())
		var opts: Array[String] = []
		for i in 4:
			opts.append(SupFont.normalize(row[2 + i].strip_edges()))
		var ans_letter := row[6].strip_edges().to_upper()
		var ans := Pal.LANE_LETTERS.find(ans_letter)
		if q == "" or opts.has(""):
			errors.append("%d번째 줄: 문제나 보기가 비었어요" % line)
			continue
		if ans < 0:
			errors.append("%d번째 줄: 정답은 A, B, C, D 중 하나여야 해요 (지금: %s)" % [line, row[6]])
			continue
		var think := DEFAULT_THINK
		if row.size() > 8 and row[8].strip_edges() != "":
			think = clampf(row[8].to_float(), MIN_THINK, MAX_THINK)
		var miscon: Array[String] = ["", "", "", ""]
		for i in 4:
			if row.size() > 9 + i:
				miscon[i] = SupFont.normalize(row[9 + i].strip_edges())
		items.append({
			"no": items.size() + 1,
			"question": q,
			"options": opts,
			"answer": ans,
			"explain": SupFont.normalize(row[7].strip_edges()),
			"think": think,
			"miscon": miscon,
		})


func size() -> int:
	return items.size()


## 고른 코스에 대한 피드백 문장들. 오답이면 오개념 문장을 덧붙인다(단정하지 않는 말투).
static func feedback(item: Dictionary, chosen: int) -> Dictionary:
	var ans: int = item["answer"]
	var opts: Array = item["options"]
	var correct := chosen == ans
	var title := ""
	var miscon := ""
	if correct:
		title = "정답! %s) %s  가속 발판으로 달려요" % [Pal.LANE_LETTERS[ans], opts[ans]]
	else:
		title = "정답은 %s) %s 예요. 던전 구간에서 이유를 읽어 봐요" % [Pal.LANE_LETTERS[ans], opts[ans]]
		miscon = String(item["miscon"][chosen])
	return {"correct": correct, "title": title, "explain": String(item["explain"]), "miscon": miscon}
