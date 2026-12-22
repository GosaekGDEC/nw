# NEURAL WORKS

신경망의 기본 원리를 직접 조립하며 배우는 모듈 부착형 퍼즐 게임입니다.
SHENZHEN I/O처럼 넓은 빈 작업대에 부품(모듈)을 놓고 핀과 핀을 선으로 연결해 회로를 만듭니다.
왼쪽의 작업 안내서가 5개 장의 튜토리얼을 단계별로 안내하며, 각 단계는 실제 회로 상태를 자동으로 판정합니다.

- 엔진: Godot 4.7.2 (GDScript, 외부 이미지 없이 도형 그리기로 화면 구성)
- 플랫폼: Windows 10/11 64비트
- 언어: 한국어

## 실행 방법

[Windows ZIP](https://github.com/144Dream1ng/nw/releases/latest/download/NeuralWorks.zip)을 풀고 `NeuralWorks.exe`를 두 번 클릭하면 바로 실행됩니다. 설치가 필요 없습니다.

## 조작법

| 조작 | 기능 |
|---|---|
| 하단 부품 바 클릭 | 작업대에 부품 놓기 (부품 7종) |
| 핀에서 핀으로 드래그 | 선 연결 (출력 → 입력, 양방향 가능) |
| 카드 몸통 드래그 | 모듈 이동 |
| 빈 곳 드래그 | 화면 이동 (팬) |
| 마우스 휠 | 확대·축소 (55% ~ 170%) |
| 카드의 `-` / `+` 클릭 | 가중치·편향·문턱값 조절 |
| 선 오른쪽 클릭 | 선 삭제 |
| 모듈 선택 후 `Delete` | 모듈 삭제 |
| `R` 또는 상단 `실행` | 테스트 케이스 실행 |
| `F` | 전체 회로가 보이도록 화면 맞추기 |
| `Esc` | 선택 해제 |
| `M` 또는 `소리 켬/끔` | 효과음 켜기/끄기 |
| 상단 `작업대 비우기` | 두 번 클릭으로 확인 후 전체 삭제 |

## 부품 7종

| 부품 | 역할 | 핀 |
|---|---|---|
| 신호 입력기 | 테스트용 숫자 신호 A, B | 출력 `A`, `B` (숫자) |
| 패턴 입력기 | 3×3 패턴 신호 (테스트 케이스의 무늬) | 출력 `P` (패턴) |
| 뉴런 | 가중치 `w1·w2·w3`과 편향 `b`로 `z = w1·in1 + w2·in2 + w3·in3 + b` 계산 | 입력 `in1~in3`, 출력 `z` |
| 활성화 | ReLU 또는 Sigmoid (카드에서 전환) | 입력 `x`, 출력 `y` |
| 출력 램프 | 입력이 문턱값보다 크면 ON, 램프 점등 | 입력 `x` |
| 필터 | 3×3 패턴에 커널 가중치를 곱해 점수 `z` 계산, 가중치 초기화 가능 | 입력 `P`(패턴), 출력 `z` |
| 학습기 | 필터를 경사하강법(GD) 또는 Momentum으로 학습, 손실 곡선 표시 | 출력 `teach`(학습) → 필터의 `learn` |

숫자(원형)·패턴(다이아몬드)·학습(사각) 핀은 같은 종류끼리만 연결됩니다.
입력 핀에는 선 하나만 꽂히며, 새 선을 꽂으면 기존 선이 바뀝니다. 출력 핀은 여러 곳에 연결할 수 있습니다.

## 튜토리얼 5장 (같은 작업대에 이어서 쌓임)

1. **첫 회로: 신호 전달** — 입력기 → 뉴런 → 램프. 가중치와 편향으로 신호를 전달합니다.
2. **안전 스위치: AND** — 입력 B를 뉴런 `in2`에 연결하고 `w1, w2 > 0`, `b < 0`으로 AND 조건을 만듭니다.
3. **비선형 조합: XOR** — 숨은 뉴런 2개와 ReLU 2개를 추가해 기존 뉴런을 출력층으로 사용합니다.
4. **방향 필터** — 패턴 입력기와 필터를 연결하고 3×3 가중치를 조절해 수평 무늬만 ON, 수직 무늬는 OFF로 만듭니다.
5. **학습기: GD vs Momentum** — 필터의 `가중치 초기화` 후 학습기로 7개 이상 신호 샘플을 학습시킵니다. 같은 초기 가중치에서 Momentum은 11에포크, GD는 56에포크에 수렴합니다.

5장을 모두 마치면 상단 상태줄에 완료 안내가 표시되고, 이후에는 작업대에서 자유롭게 실험할 수 있습니다.
각 장에는 `힌트 보기` 버튼이 있습니다.

## 폴더 구성

```
game/
├─ licenses/                Godot 및 글꼴 라이선스
├─ README.md                이 설명서
└─ source/                  Godot 프로젝트 전체 소스
   ├─ project.godot         프로젝트 설정 (메인 씬, 자동 로드, 창 설정)
   ├─ main.tscn             메인 씬
   ├─ export_presets.cfg    Windows 내보내기 설정
   ├─ scripts/              게임 소스 코드
   │  ├─ main.gd            화면 조립, 키 입력, 테스트 하네스 로드
   │  ├─ workbench.gd       작업대 캔버스, 모듈·선·실행·학습·튜토리얼 판정
   │  ├─ parts.gd           부품 7종 정의, 핀 위치, 기본값
   │  ├─ sim.gd             회로 계산 로직
   │  ├─ neural.gd          램프·필터·학습 계산 (ReLU, Sigmoid, 경사하강법, Momentum)
   │  ├─ tutorial.gd        튜토리얼 5장 데이터와 테스트 케이스
   │  ├─ manual_panel.gd    왼쪽 작업 안내서 UI
   │  ├─ top_bar.gd         상단 바 (실행, 작업대 비우기, 소리)
   │  ├─ parts_bar.gd       하단 부품 바
   │  ├─ title_screen.gd    타이틀 화면
   │  ├─ gfx.gd             색상 팔레트와 도형 그리기 도구
   │  └─ sfx.gd             효과음 재생 (자동 로드 Sfx)
   ├─ tests/                테스트 코드
   │  ├─ test_logic.gd      순수 로직 테스트
   │  └─ devtools.gd        흐름 테스트(--flowtest), 스크린샷(--autoshot)
   ├─ assets/               리소스
   │  ├─ fonts/             Noto Sans KR 글꼴
   │  ├─ sfx/               합성 효과음 WAV 13개
   │  └─ icon.png           앱 아이콘
   └─ build/NeuralWorks.exe 로컬 빌드 시 생성
```

## 다시 빌드하기

Godot 4.7.2와 Windows 내보내기 템플릿이 필요합니다. Godot 실행 파일을 `godot`으로 PATH에 등록하고 `game` 폴더에서 실행하세요. 테스트 전에도 최초 한 번은 가져오기를 실행하세요.

```powershell
godot --headless --path source --import
New-Item -ItemType Directory -Force source/build
```

```
godot --headless --path source --export-release "Windows Desktop" "build/NeuralWorks.exe"
```

`source` 폴더를 Godot 편집기에서 열어 F5로 바로 실행할 수도 있습니다.

## 테스트 실행

```
godot --headless --path source --script res://tests/test_logic.gd
godot --headless --path source -- --flowtest
```

- `test_logic.gd`: 회로 계산, XOR, 필터, 학습 수렴·정확도 검증
- `--flowtest`: 실제 클릭·드래그 이벤트로 5장 전체 흐름을 자동 검증 (68개 항목)

## 참고

- 모든 그래픽은 이미지 없이 Godot의 `_draw()` 도형 그리기로 만들었습니다. 외부 이미지 파일은 아이콘뿐입니다.
- 효과음은 `assets/sfx`의 합성 WAV 13개를 사용합니다.
- `source/tests/devtools.gd`는 실행 파일 인자에 `--flowtest` 또는 `--autoshot`이 있을 때만 동작하며, 일반 실행에는 영향이 없습니다.
