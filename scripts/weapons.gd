class_name Weapons
extends RefCounted
## 무기 3계열 (기획서 4장). 순서는 BulletPool의 탄 종류와 같다.
##   SPREAD (빨강, 포크 발사기)  레벨마다 부채꼴 탄이 2발씩 는다. 넓게 덮어 젤리 떼에 강하다.
##   LASER  (파랑, 밀대 레이저)  빠른 연사, 관통. 좁지만 피자 벽을 뚫는다.
##   HOMING (초록, 당근 미사일)  적을 쫓아가는 유도탄. 도넛과 핫도그에 강하다.
## 같은 색 무기 아이템이나 P 아이템을 먹으면 레벨이 오른다. 다른 색을 먹으면 레벨을 유지한 채 계열만 바뀐다.

enum { SPREAD, LASER, HOMING }

const COUNT := 3
const MAX_LEVEL := 5
const NAMES := ["SPREAD", "LASER", "HOMING"]
## 아이템과 HUD에 쓰는 계열 색
const COLOR := [Color(1.0, 0.3, 0.25), Color(0.3, 0.6, 1.0), Color(0.35, 0.9, 0.3)]

## 레벨별 레이저 줄 수 (레벨 1이 인덱스 0)
const LASER_LINES := [1, 1, 2, 2, 3]
## 레벨별 유도탄 한 번 발사 수
const HOMING_SHOTS := [1, 2, 2, 3, 4]


static func spread_shots(level: int) -> int:
	return 2 * clampi(level, 1, MAX_LEVEL) - 1
