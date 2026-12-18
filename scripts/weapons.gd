class_name Weapons
extends RefCounted
## 무기 데이터 (기획서 4장).
##
## 메인 무기 3계열. 순서는 BulletPool의 탄 종류와 같다.
##   SPREAD (빨강, 포크 발사기)  좁은 부채꼴 확산. 레벨이 오르면 탄 수가 는다.
##   LASER  (파랑, 밀대 레이저)  빠른 연사, 관통. 좁아서 레인을 맞춰야 한다.
##   HOMING (초록, 당근 미사일)  앞쪽 폭 안의 적을 나눠 맡아 쫓는 유도탄. 한 발씩은 약하고 관통하지 않는다.
## 같은 색 무기 아이템을 먹거나 P 칸(P_NEED)을 다 채우면 레벨이 오른다. 다른 색을 먹으면 레벨을 유지한 채 계열만 바뀐다.
## 레벨이 올라도 한자리에 가만히 서서는 필드 전체를 막을 수 없게 상승 폭을 작게 둔다.
##
## 보조 무기: 칼질 오라 (KNIFE). 뱀파이어 서바이버류처럼 플레이어 주변을 주기적으로 베어
## 반경 안의 모든 음식에 피해를 준다. 칼 아이템으로 얻고(레벨 0 = 없음) 레벨이 오르면
## 반경과 피해가 커지고 간격이 짧아진다.
##
## 메인 무기와 보조 무기는 스테이지마다 SPREAD 레벨 1, 칼 레벨 0으로 처음부터 다시 쌓는다.

enum { SPREAD, LASER, HOMING }

const COUNT := 3
const MAX_LEVEL := 5
const NAMES := ["SPREAD", "LASER", "HOMING"]
## 아이템과 HUD에 쓰는 계열 색
const COLOR := [Color(1.0, 0.3, 0.25), Color(0.3, 0.6, 1.0), Color(0.35, 0.9, 0.3)]

## 레벨별로 다음 단계에 필요한 P 아이템 수. 최고 레벨에서는 다 채우면 RUSH(잠깐 연사 강화)가 발동한다
const P_NEED := [1, 2, 3, 4, 4]

## 레벨별 확산탄 수 (레벨 1이 인덱스 0)
const SPREAD_SHOTS := [1, 2, 3, 3, 4]
## 레벨별 레이저 줄 수와 관통 수
const LASER_LINES := [1, 1, 1, 2, 2]
const LASER_PIERCE := [1, 1, 2, 2, 3]
## 레벨별 유도탄 한 번 발사 수
const HOMING_SHOTS := [1, 1, 2, 2, 3]

## 칼질 오라 최대 레벨과 레벨별 값 (레벨 1이 인덱스 0)
const KNIFE_MAX := 5
const KNIFE_COLOR := Color(0.72, 0.76, 0.86)
const KNIFE_RADIUS := [1.6, 2.0, 2.4, 2.8, 3.2]
const KNIFE_DAMAGE := [1.0, 1.0, 2.0, 2.0, 3.0]
const KNIFE_INTERVAL := [1.3, 1.1, 1.0, 0.85, 0.7]


static func spread_shots(level: int) -> int:
	return SPREAD_SHOTS[clampi(level, 1, MAX_LEVEL) - 1]
