class_name StageTable
extends RefCounted
## 스테이지 데이터 표 (기획서 2.5, 6장). 인덱스 0이 스테이지 1이다.
##
## 난이도는 기획서 2.5의 우선순위대로 올린다: 적의 수 → 적 조합 → 이동 속도.
## 적 HP는 올리지 않는다. 젤리 HP가 1이라 배율을 조금만 올려도 2발이 필요해져
## 난이도가 계단식으로 뛰기 때문이다. 영구 성장(무기 강화)이 생긴 뒤에 검토한다.
##
## 필드:
##   title, note  스테이지 시작 배너 문구
##   waves        웨이브별 적 수 (GameTuning.wave_size_mult가 곱해진다)
##   interval     무리 하나가 스폰되는 간격(초) (GameTuning.spawn_interval_mult가 곱해진다)
##   donut, pizza 스폰되는 적 중 도넛(추적형), 피자(방패형) 비율. 나머지는 젤리
##   speed        전진 속도 배율 (GameTuning.enemy_speed_mult가 곱해진다)
##   crates       샐러드 박스 수 (GameTuning.crate_count_add가 더해진다)
##   hotdog_every 웨이브 스폰 중 핫도그(돌격형) 무리가 나오는 간격(초)
##   hotdog_group 한 번에 나오는 핫도그 수
##   boss         보스 자리 (아직 보스가 없어 표시만 한다)

const STAGES := [
	{
		"title": "Snack Attack", "note": "Jelly, plus hot dogs that charge fast!",
		"waves": [60, 80, 100, 120, 150], "interval": 0.42,
		"donut": 0.0, "pizza": 0.0, "speed": 1.0, "crates": 4, "hotdog_every": 7.0, "hotdog_group": 1,
		"boss": false,
	},
	{
		"title": "Pizza Night", "note": "Pizza boxes soak up shots and shield snacks.",
		"waves": [70, 90, 110, 140, 170], "interval": 0.42,
		"donut": 0.0, "pizza": 0.05, "speed": 1.05, "crates": 4, "hotdog_every": 6.0, "hotdog_group": 1,
		"boss": false,
	},
	{
		"title": "Donut Rush", "note": "Donuts chase you. Dodge or take a bite!",
		"waves": [80, 100, 130, 160, 190], "interval": 0.40,
		"donut": 0.10, "pizza": 0.03, "speed": 1.08, "crates": 5, "hotdog_every": 5.5, "hotdog_group": 1,
		"boss": false,
	},
	{
		"title": "Shield Wall", "note": "Pizza walls with snacks hiding behind.",
		"waves": [90, 120, 150, 180, 210], "interval": 0.40,
		"donut": 0.06, "pizza": 0.12, "speed": 1.10, "crates": 5, "hotdog_every": 5.0, "hotdog_group": 2,
		"boss": false,
	},
	{
		"title": "Buffet", "note": "Everything at once.",
		"waves": [100, 130, 160, 200, 240], "interval": 0.38,
		"donut": 0.10, "pizza": 0.10, "speed": 1.12, "crates": 5, "hotdog_every": 4.5, "hotdog_group": 2,
		"boss": true,
	},
	{
		"title": "Convenience Store", "note": "Faster, and more of it.",
		"waves": [110, 140, 180, 220, 260], "interval": 0.38,
		"donut": 0.12, "pizza": 0.10, "speed": 1.15, "crates": 5, "hotdog_every": 4.5, "hotdog_group": 2,
		"boss": false,
	},
	{
		"title": "Midnight Cravings", "note": "Six waves. Pace yourself.",
		"waves": [120, 150, 190, 230, 270, 300], "interval": 0.37,
		"donut": 0.12, "pizza": 0.12, "speed": 1.18, "crates": 6, "hotdog_every": 4.0, "hotdog_group": 2,
		"boss": false,
	},
	{
		"title": "Fast Food Lane", "note": "Donuts everywhere.",
		"waves": [130, 160, 200, 240, 280, 320], "interval": 0.36,
		"donut": 0.15, "pizza": 0.12, "speed": 1.20, "crates": 6, "hotdog_every": 3.5, "hotdog_group": 2,
		"boss": false,
	},
	{
		"title": "Dessert Storm", "note": "Thick pizza walls.",
		"waves": [140, 170, 210, 260, 300, 340], "interval": 0.35,
		"donut": 0.14, "pizza": 0.15, "speed": 1.22, "crates": 6, "hotdog_every": 3.5, "hotdog_group": 3,
		"boss": false,
	},
	{
		"title": "Final Feast", "note": "The last stand before your goal weight.",
		"waves": [150, 190, 230, 280, 330, 380], "interval": 0.34,
		"donut": 0.15, "pizza": 0.16, "speed": 1.25, "crates": 6, "hotdog_every": 3.0, "hotdog_group": 3,
		"boss": true,
	},
]

const COUNT := 10


static func get_stage(index: int) -> Dictionary:
	return STAGES[clampi(index, 0, STAGES.size() - 1)]
