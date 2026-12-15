class_name EnemyTypes
extends RefCounted
## 외계인 종류별 데이터 표. 인덱스가 곧 종류 ID다.

enum { JELLY, SPEED, SHIELD }

const COUNT := 3
const NAMES := ["jelly", "speed", "shield"]
const HP := [1.0, 1.0, 8.0]
## 전진 속도 (m/s). 젤리는 30m를 약 15초에 주파한다.
const MOVE_SPEED := [2.0, 3.2, 1.4]
const RADIUS := [0.35, 0.3, 0.55]
const MAX_RADIUS := 0.55
## 메시 중심의 높이
const HEIGHT := [0.28, 0.4, 0.45]
## 방어선 통과 피해 (기획서 2.2)
const LINE_DAMAGE := [1, 1, 3]
## 플레이어 X좌표 추적 여부 (기획서 2.3)
const TRACKING := [false, true, false]
const COLOR := [Color(0.45, 0.9, 0.35), Color(1.0, 0.78, 0.2), Color(0.35, 0.55, 1.0)]
