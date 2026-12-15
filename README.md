# Alien Rush

캐주얼 3D 쿼터뷰 슈팅 디펜스 프로토타입. 기획서: [docs/alien-rush-plan.md](docs/alien-rush-plan.md)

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
| 1 / 2 / 3, 버튼 클릭 | 보급 상자 보상 선택 |
| R, Space, 클릭 | 게임 오버 또는 클리어 후 재시작 |

사격은 자동이다. 주황색 보급 상자를 12발 맞히면 열리고, HP 회복과 무작위 임시 강화 2개 중 하나를 고른다.

## 구조

| 파일 | 역할 |
|---|---|
| `scenes/main.tscn` | 카메라, 조명, 필드, 플레이어, HUD |
| `scripts/main.gd` | 게임 루프: 웨이브 스폰, 자동 사격, 충돌, 방어선 HP, 승패 |
| `scripts/game_tuning.gd` | 튜닝값 모음 (기획서 2.1~2.4 시작값) |
| `scripts/enemy_types.gd` | 외계인 종류별 데이터 표 |
| `scripts/enemy_swarm.gd` | 외계인 저장 및 렌더링 (배열 + MultiMesh, 노드 없음) |
| `scripts/bullet_pool.gd` | 탄환 저장 및 렌더링 (배열 + MultiMesh) |
| `scripts/player.gd` | 플레이어 좌우 이동 |
| `scripts/supply_crate.gd` | 보급 상자 (노드 기반, 동시에 몇 개만 존재) |

적과 탄환은 개체마다 노드를 만들지 않고 배열로 관리하며, 충돌은 물리 엔진 대신 X축 격자와 이동 선분으로 판정한다. 대량의 적을 다루기 위한 구조다.

입력 액션(`move_left`, `move_right`, `restart`)은 `main.gd`에서 코드로 등록하므로 에디터의 Input Map에는 나타나지 않는다.

## 개발용 명령줄 인자

`--` 뒤에 붙인다.

| 인자 | 설명 |
|---|---|
| `--autopilot` | 플레이어 자동 이동 (상자가 있으면 상자를 노림), 보상 자동 선택 |
| `--crate-now` | 시작하자마자 중앙에 보급 상자 하나 스폰 |
| `--hold-choice` | `--autopilot`이어도 보상을 자동 선택하지 않음 (선택 화면 캡처용) |
| `--stress=N` | 시작 시 젤리 외계인 N마리 추가 |
| `--god` | 방어선 HP 감소 없음 |
| `--log-stats` | 1초마다 FPS와 개체 수 출력 |
| `--quit-after=SEC` | SEC초 후 종료 |
| `--screenshot=PATH` | 종료 직전 화면을 PNG로 저장 (`--quit-after`와 함께 사용) |

예: 적 400마리 성능 측정

```powershell
& "<Godot 콘솔 실행 파일 경로>" --path . -- --autopilot --god --stress=400 --log-stats --quit-after=10
```
