class_name EnemyTypes
extends RefCounted
## 음식 몬스터 종류별 데이터 표. 인덱스가 곧 종류 ID다.

enum { JELLY, DONUT, PIZZA }

const COUNT := 3
const NAMES := ["jelly", "donut", "pizza"]
const HP := [1.0, 1.0, 8.0]
## 전진 속도 (m/s). 젤리는 30m를 약 15초에 주파한다.
const MOVE_SPEED := [2.0, 3.2, 1.4]
const RADIUS := [0.35, 0.3, 0.55]
const MAX_RADIUS := 0.55
## 메시 중심의 높이
const HEIGHT := [0.28, 0.12, 0.45]
## 방어선 통과 피해 (기획서 2.2)
const LINE_DAMAGE := [1, 1, 3]
## 처치 시 떠오르는 칼로리 숫자 (연출용, 게임 규칙에는 영향 없음)
const KCAL := [80, 250, 800]
## 플레이어 X좌표 추적 여부 (기획서 2.3)
const TRACKING := [false, true, false]
## 젤리: 포도색(초록 샐러드 박스와 구분), 도넛: 분홍 글레이즈, 피자: 구운 치즈 주황
const COLOR := [Color(0.62, 0.4, 0.95), Color(1.0, 0.5, 0.72), Color(1.0, 0.6, 0.12)]
