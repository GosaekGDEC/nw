# 설명서와 포스터 제작

Windows에서 맑은 고딕 일반·굵게, Arial Black, Consolas Bold 글꼴이 필요합니다. Python 3.13에서 아래 명령을 저장소 루트부터 실행하세요.

```powershell
Set-Location docs
python -m pip install reportlab pymupdf
New-Item -ItemType Directory -Force generated
python tools/begin.py
```

최종 특별판은 `generated/NeuralWorks_Monthly_Beginner.pdf`로 저장됩니다. 페이지 미리보기도 생성합니다. 발행본은 [guides](../guides)에 따로 보관합니다.

다른 자료도 같은 작업 폴더에서 생성합니다. 아래 파일들은 서로의 코드를 읽으므로 함께 보관하세요.

- `design.py`에서 포스터와 간편 가이드를 만듭니다.
- `book.py`에서 미션 공략집을 만듭니다.
- `mag.py`에서 창간호와 표지를 만듭니다.
- `check.py`에서 두 학습 방식의 결과를 계산합니다.
