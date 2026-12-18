class_name Weapons
extends RefCounted
## 무기 데이터 (기획서 4장).
##
## 메인 무기 2계열. 순서는 BulletPool의 탄 종류와 같다.
##   SPREAD (빨강, 포크 발사기)  좁은 부채꼴 확산. 레벨이 오르면 탄 수가 는다.
##   LASER  (파랑, 밀대 레이저)  빠른 연사, 관통. 좁아서 레인을 맞춰야 한다.
## 같은 색 무기 아이템이나 P 칸을 다 채우면 레벨 +1, 다른 색 무기 아이템은 레벨을 유지한 채 계열만 바뀐다.
##
## 보조 무기 2종. 교체되지 않고 계속 더해진다. 메인 무기와 따로 저절로 나가며 둘 다 함께 쓴다.
##   KNIFE  칼질 오라. 플레이어 앞쪽 반원을 주기적으로 베어 그 안의 모든 음식에 피해를 주고 밀어낸다. 부스러기는 닿는 대로 없앤다.
##   HOMING 당근 미사일. 플레이어 양옆에 보조 기체가 붙어 하나씩 쏜다 (side_drones.gd). 좌우로 넓은 폭 안의 적을 나눠 맡아 쫓는다. 메인 무기가 놓친 옆 레인을 돕는다.
##
## 모두 스테이지마다 SPREAD 레벨 1, 보조 무기 없음으로 처음부터 다시 쌓는다.

enum { SPREAD, LASER }

const COUNT := 2
const MAX_LEVEL := 5
const NAMES := ["SPREAD", "LASER"]
## 아이템과 HUD에 쓰는 계열 색
const COLOR := [Color(1.0, 0.3, 0.25), Color(0.3, 0.6, 1.0)]

## 레벨별로 다음 단계에 필요한 P 아이템 수. 최고 레벨에서는 다 채우면 RUSH(잠깐 연사 강화)가 발동한다
const P_NEED := [1, 2, 3, 4, 4]

## 레벨별 확산탄 수 (레벨 1이 인덱스 0)
const SPREAD_SHOTS := [1, 2, 3, 3, 4]
## 레벨별 레이저 줄 수와 관통 수
const LASER_LINES := [1, 1, 1, 2, 2]
const LASER_PIERCE := [1, 1, 2, 2, 3]
## 칼질 오라 최대 레벨과 레벨별 값 (레벨 1이 인덱스 0)
const KNIFE_MAX := 5
const KNIFE_COLOR := Color(0.72, 0.76, 0.86)
const KNIFE_RADIUS := [2.4, 2.8, 3.2, 3.5, 3.8]
const KNIFE_DAMAGE := [1.0, 2.0, 2.0, 3.0, 3.0]
const KNIFE_INTERVAL := [1.0, 0.9, 0.8, 0.7, 0.6]

## 당근 미사일 최대 레벨과 레벨별 보조 기체 수(기체마다 한 발씩), 발사 간격(초)
const HOMING_MAX := 5
const HOMING_COLOR := Color(0.35, 0.9, 0.3)
const HOMING_DRONES := [1, 2, 2, 3, 4]
const HOMING_INTERVAL := [1.1, 1.5, 1.1, 1.15, 1.05]


static func spread_shots(level: int) -> int:
	return SPREAD_SHOTS[clampi(level, 1, MAX_LEVEL) - 1]
