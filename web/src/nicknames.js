// 자동 별명: 방마다 seed가 달라 같은 학생도 판마다 다른 별명. 출발 칸(slot)마다 동물이 달라 겹치지 않는다.
// scripts/nick.gd 와 같은 목록이어야 한다(tests/run_tests.gd 가 비교).
export const ADJ = ["빠른", "용감한", "씩씩한", "반짝이는", "슬기로운", "날쌘", "신나는", "든든한", "재빠른", "즐거운"];
export const ANIMALS = ["수달", "여우", "펭귄", "고래", "판다", "너구리", "다람쥐", "토끼", "사자", "호랑이",
  "치타", "부엉이", "독수리", "돌고래", "코알라", "캥거루", "기린", "하마", "고슴도치", "햄스터",
  "거북이", "문어", "해파리", "앵무새", "참새", "오리", "두더지", "비버", "물개", "알파카"];

export function nickname(slot, seed) {
  return ADJ[(seed % 1000 + slot * 3) % ADJ.length] + " " + ANIMALS[(seed % 1000 + slot) % ANIMALS.length];
}
