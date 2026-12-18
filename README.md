# Diet Rush (다이어트 러시)

다이어트 중인 주인공에게 몰려오는 음식 몬스터를 막는 캐주얼 3D 쿼터뷰 슈팅 디펜스 프로토타입. 기획서: [docs/diet-rush-plan.md](docs/diet-rush-plan.md)

- 엔진: Godot 4.8 표준판 (Forward+, GDScript만 사용하므로 .NET판 불필요)
- 화면: 세로 9:16 (기준 720×1280, PC 창 540×960)

## 실행

Godot 에디터에서 이 폴더의 `project.godot`를 열고 F5를 누르거나, 명령줄에서 실행한다.

```powershell
& "<Godot 실행 파일 경로>" --path .
```

## 조작

| 입력 | 동작 |
|---|---|
| A / D, ← / → | 좌우 이동 |
| 마우스 왼쪽 버튼(터치) 누른 채 이동 | 포인터 위치로 이동 |
| R, Space, 클릭 | 게임 오버 또는 클리어 후 재시작 |
| F1, ` , 오른쪽 위 TUNE 버튼 | 디버그 튜닝 패널 열기/닫기 |

사격은 자동이다. 음식(보라 젤리, 분홍 도넛, 주황 피자, 빨간 핫도그, 노란 감자튀김, 하늘색 팝콘 통)이 방어선을 넘으면 먹은 것으로 보고 화면 맨 위 칼로리 게이지가 차오르며, 가득 차면 게임 오버다. 게이지는 초록 → 노랑 → 빨강으로 바뀌고 75% 이상이면 깜빡인다. 처치한 음식은 칼로리 숫자를 남기며, HUD의 `Blocked`가 이번 스테이지에서 막아 낸 칼로리 합이다.

## 스테이지

10스테이지이며 `scripts/stage_table.gd`에 스테이지별 웨이브 크기, 출현 패턴(가로 한 줄, 피자 벽, 종대, 도넛 떼, 감자튀김 줄, 팝콘 통 등)과 그 비중, 무리의 적 조합, 전진 속도, 핫도그 빈도, 샐러드 박스 수가 있다. 스테이지마다 패턴과 적 조합이 다르다. 적 속도는 기본 배율 2.5(튜닝값 `enemy_speed_mult`)에 스테이지 배율(x1.00~x1.25)이 곱해진다. 스테이지마다 칼로리 게이지가 초기화되고 무기는 유지된다. 게임 오버 후 R/클릭은 같은 스테이지를 그 스테이지 시작 때의 무기로 다시 하고, 10스테이지를 모두 깨면 처음부터 다시 한다. 스테이지 5와 10은 보스 자리지만 보스는 아직 없다.

빨간 핫도그(돌격형)는 따로 나타나 잠깐 번쩍인 뒤 빠르게 돌진한다. 여러 마리라도 시차를 두고 다른 레인에 하나씩 나온다. 감자튀김은 지그재그로 내려오고, 팝콘 통은 처치하면 팝콘 알 4개로 갈라진다.

## 무기와 아이템

아이템은 떨어지고, 플레이어가 닿으면 먹는다. 게임은 멈추지 않는다.

- **샐러드 박스(초록 상자):** 12발 맞히면 열리고 무기 아이템이 떨어진다.
- **무기 아이템:** 1초마다 SPREAD(빨강) → LASER(파랑) → HOMING(초록)으로 바뀐다. 같은 계열이면 레벨 +1, 다르면 레벨을 유지한 채 계열이 바뀐다.
- **P 아이템(노랑):** 레벨 +1 (최대 5). 핫도그를 처치하면 30% 확률로 떨어진다.
- **물병(WATER):** 칼로리 게이지 -5. 스테이지당 1개.

| 계열 | 특징 | 레벨이 오르면 |
|---|---|---|
| SPREAD | 부채꼴 확산 | 탄 1/3/5/7/9발 |
| LASER | 빠른 직선 관통 | 관통 수와 피해 증가, 줄 1/1/2/2/3 |
| HOMING | 유도 미사일 | 한 번에 1/2/2/3/4발 |

## 디버그 튜닝 패널

게임을 실행한 채로 튜닝값을 바꾼다. 대부분 즉시 반영되고, `base_hp`, `crate_count_add`는 다음 스테이지 시작(Restart 포함) 때, `start_stage`는 새 게임 때 반영된다. Stages 그룹의 값은 스테이지 표 전체에 곱하거나 더하는 배율이다.

- **항목 자동 생성:** `scripts/game_tuning.gd`에서 `@export_range`가 붙은 값은 슬라이더와 입력칸으로 나타난다. 새 튜닝값을 추가할 때 `@export_range`만 붙이면 된다. 범위가 없는 값(필드 규격)은 회색 읽기 전용이다.
- **그룹 접기:** 그룹 머리글(`+ Weapon (fork)` 등)을 누르면 펼치고 다시 누르면 접는다. 처음에는 모두 접혀 있고, 패널 높이는 펼친 내용에 맞게 줄고 늘어난다.
- **바뀐 값 표시:** 기본값과 다른 항목은 이름이 노란색이 되고, 그 그룹 머리글에 `(N changed)`가 붙는다.
- **HUD 자리 비키기:** 패널이 열려 있으면 왼쪽 위 상태 표시가 좁은 여러 줄 형태로 바뀌고, 가운데 안내 문구는 패널 왼쪽 영역의 가운데로 옮겨진다.
- **버튼:**

| 버튼 | 동작 |
|---|---|
| Save / Load | 현재 값을 `user://tuning.tres`에 저장하고 불러온다 (Windows: `%APPDATA%\Godot\app_userdata\Diet Rush\`) |
| Defaults | `game_tuning.gd`의 기본값으로 되돌린다 |
| Copy changes | 기본값과 다른 값만 `이름 = 값` 형식으로 클립보드에 복사한다. 확정할 값은 `game_tuning.gd` 기본값에 옮긴다 |
| Pause | 게임 진행을 멈춘다 |
| Restart | 현재 스테이지를 처음부터 다시 시작한다 |
| Prev stage / Next stage | 이전/다음 스테이지로 바로 옮긴다. Prev는 무기도 SPREAD 레벨 1로 되돌린다 |
| Crate | 플레이어 앞에 샐러드 박스를 하나 만든다 |
| Weapon item / P item | 플레이어 앞쪽에서 무기 아이템 / P 아이템을 떨어뜨린다 |
| +100 enemies | 젤리 100개를 추가한다 |
| God | 방어선 HP 감소를 끈다 |

## 테스트

```powershell
& "<Godot 콘솔 실행 파일 경로>" --headless --path . -s res://tests/debug_panel_test.gd
```

```powershell
& "<Godot 콘솔 실행 파일 경로>" --headless --path . -s res://tests/stage_test.gd
```

새 `class_name` 스크립트를 추가한 직후에는 `--headless --path . --import`를 한 번 실행해야 테스트에서 클래스를 찾는다.

## 구조

| 파일 | 역할 |
|---|---|
| `scenes/main.tscn` | 카메라, 조명, 필드, 플레이어, HUD |
| `scripts/main.gd` | 게임 루프: 스테이지·웨이브 진행, 자동 사격, 충돌, 칼로리 게이지, 승패 |
| `scripts/game_tuning.gd` | 튜닝값 모음 (기획서 2.1~2.5 시작값, 스테이지 표 전체 배율) |
| `scripts/stage_table.gd` | 10스테이지 데이터 표 |
| `scripts/kcal_gauge.gd` | 칼로리 게이지 막대 |
| `scripts/kcal_popups.gd` | 처치·먹음 때 떠오르는 숫자 (Label3D 풀) |
| `scripts/enemy_types.gd` | 음식 몬스터 종류별 데이터 표 (젤리, 도넛, 피자) |
| `scripts/enemy_swarm.gd` | 음식 몬스터 저장 및 렌더링 (배열 + MultiMesh, 노드 없음) |
| `scripts/bullet_pool.gd` | 탄환과 궤적 저장 및 렌더링 (배열 + MultiMesh) |
| `scripts/player.gd` | 플레이어 좌우 이동 |
| `scripts/supply_crate.gd` | 보급 상자 = 샐러드 박스 (노드 기반, 동시에 몇 개만 존재) |
| `scripts/weapons.gd` | 무기 3계열 데이터 (SPREAD, LASER, HOMING) |
| `scripts/pickup.gd` | 떨어지는 아이템 (무기, P, 물병) |
| `scripts/debug_panel.gd` | 디버그 튜닝 패널 (GameTuning에서 UI 자동 생성) |
| `tests/debug_panel_test.gd` | 튜닝 패널 자동 테스트 |
| `tests/stage_test.gd` | 스테이지 진행, 게이지, 숫자, 궤적 자동 테스트 |

적과 탄환은 개체마다 노드를 만들지 않고 배열로 관리하며, 충돌은 물리 엔진 대신 X축 격자와 이동 선분으로 판정한다. 대량의 적을 다루기 위한 구조다.

입력 액션(`move_left`, `move_right`, `restart`)은 `main.gd`에서 코드로 등록하므로 에디터의 Input Map에는 나타나지 않는다.

## 개발용 명령줄 인자

`--` 뒤에 붙인다.

| 인자 | 설명 |
|---|---|
| `--stage=N` | 스테이지 N부터 시작 |
| `--wave-mult=X` | 웨이브 적 수 배율 (예: 0.1로 스테이지 진행을 빠르게 확인) |
| `--autopilot` | 플레이어 자동 이동 (상자, 떨어지는 아이템 순으로 노림) |
| `--weapon=N` | 무기 계열 N으로 시작 (0 SPREAD, 1 LASER, 2 HOMING) |
| `--level=N` | 무기 레벨 N으로 시작 (1~5) |
| `--crate-now` | 시작하자마자 중앙에 샐러드 박스 하나 스폰 |
| `--debug-panel` | 튜닝 패널을 연 상태로 시작 |
| `--debug-group=NAME` | 튜닝 패널을 열고 NAME 그룹을 펼친 상태로 시작 (예: `"--debug-group=Weapon (fork)"`) |
| `--stress=N` | 시작 시 젤리 N개 추가 |
| `--god` | 방어선 HP 감소 없음 |
| `--log-stats` | 1초마다 FPS와 개체 수 출력 |
| `--quit-after=SEC` | SEC초 후 종료 |
| `--screenshot=PATH` | 종료 직전 화면을 PNG로 저장 (`--quit-after`와 함께 사용) |

예: 적 400마리 성능 측정

```powershell
& "<Godot 콘솔 실행 파일 경로>" --path . -- --autopilot --god --stress=400 --log-stats --quit-after=10
```
