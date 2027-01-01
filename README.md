# NEURAL WORKS

부품을 놓고 핀을 연결해 신경망을 만드는 한국어 퍼즐 게임입니다. 첫 회로부터 AND와 XOR, 3×3 필터를 거쳐 마지막 장에서는 같은 필터가 경사하강법과 모멘텀으로 어떻게 달라지는지 비교합니다.

**[Windows 64비트 게임 다운로드](https://github.com/144Dream1ng/nw/releases/latest/download/NeuralWorks.zip)** · **[초보자 조립 특별판 PDF](docs/guides/NeuralWorks_Monthly_Beginner.pdf)** · **[전체 기획안](docs/planning/README.md)**

Windows 10 또는 11에서 ZIP을 풀고 **NeuralWorks.exe**를 실행하세요. 하단에서 부품을 고르고 출력 핀에서 입력 핀까지 드래그해 연결하세요. **R**로 회로를 테스트하고 **F**로 회로 전체를 볼 수 있습니다.

![3장 XOR 회로 실행 화면](docs/screenshots/05_ch3_xor_running.png)

## 게임 코드

[Godot 프로젝트](game/source)에서 project.godot을 열고 F5를 누르면 실행됩니다. [조작법과 빌드·테스트 안내](game/README.md)에서 개발 환경을 확인하세요.

| 파일 | 역할 |
| --- | --- |
| [neural.gd](game/source/scripts/neural.gd) | 활성화 함수, 이진 교차 엔트로피 손실, 필터 가중치와 편향 갱신 |
| [sim.gd](game/source/scripts/sim.gd) | 연결된 부품의 신호 계산과 램프 판정 |
| [workbench.gd](game/source/scripts/workbench.gd) | 부품 배치, 배선, 학습 실행과 손실 그래프 |
| [tutorial.gd](game/source/scripts/tutorial.gd) | 5개 챕터의 단계별 목표와 테스트 케이스 |
| [tests](game/source/tests) | 연산 검증과 조작 흐름 자동 테스트 |

## 기획과 제작 자료

| 자료 | 내용 |
| --- | --- |
| [월간 신경공학 · 초보자 조립 특별판](docs/guides/NeuralWorks_Monthly_Beginner.pdf) | 최종 28쪽 설명서. 각 장의 조립 순서와 해답을 화면으로 따라갑니다. |
| [노션 기획안 전체](docs/planning/README.md) | 아이디어 보드, 레벨 설계, 구현 자료, 결정 기록과 개발 작업 보드 |
| [포스터 PNG](docs/posters/NeuralWorks_Poster.png) · [인쇄용 PDF](docs/posters/NeuralWorks_Poster.pdf) · [JPG](docs/posters/poster.jpg) | 게임 홍보 이미지 |
| [게임 화면](docs/screenshots) · [단계별 캡처](docs/screenshots/steps) | 챕터별 진행 화면과 조립 과정 |
| [이전 발행본](docs/guides/archive) | 간편 가이드, 공략집, 월간 신경공학 창간호와 표지 |
| [제작 스크립트](docs/tools) | 설명서와 포스터를 만드는 Python 코드 |

![NEURAL WORKS 게임 포스터](docs/posters/poster.jpg)
