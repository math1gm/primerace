class_name Nick
extends RefCounted
## 자동 별명(이름·학번 대신). 방마다 seed가 달라 판마다 바뀌고, 출발 칸(slot)마다 동물이 달라 겹치지 않는다.
## web/src/nicknames.js 와 같은 목록이어야 한다(tests가 비교).

const ADJ: Array[String] = ["빠른", "용감한", "씩씩한", "반짝이는", "슬기로운", "날쌘", "신나는", "든든한", "재빠른", "즐거운"]
const ANIMALS: Array[String] = ["수달", "여우", "펭귄", "고래", "판다", "너구리", "다람쥐", "토끼", "사자", "호랑이",
	"치타", "부엉이", "독수리", "돌고래", "코알라", "캥거루", "기린", "하마", "고슴도치", "햄스터",
	"거북이", "문어", "해파리", "앵무새", "참새", "오리", "두더지", "비버", "물개", "알파카"]


static func make(slot: int, seed: int) -> String:
	return ADJ[(seed % 1000 + slot * 3) % ADJ.size()] + " " + ANIMALS[(seed % 1000 + slot) % ANIMALS.size()]
