# WinkDraw ✨

> 📚 본 프로젝트는 패스트캠퍼스(FastCampus) 강의 자료입니다.

양손 제스처로 맥 화면 위에 형광펜이 반짝이며 그려지는 메뉴바 앱.

웹캠으로 양손을 추적합니다. 별도 창이 아니라 **현재 맥 화면 전체 위에 떠 있는 투명 오버레이**에 그려지며, 마우스 클릭은 그대로 아래 앱으로 통과합니다.

![WinkDraw 데모 — 터미널 위에 네온 형광펜으로 그린 "Hello"](assets/demo.png)

## 동작 방식

- 👉 **오른손 검지 끝** = 펜 위치 (항상 따라다님)
- ✊ **왼손 주먹** = 그려짐 (펜 다운)
- 🖐️ **왼손 펴기 / 왼손 안 보임** = 커서만 이동
- ✌️ **왼손 브이** = 색 변경 (커서 색이 곧 펜 색)
- ✌️✌️ **양손 브이** = 전체 지우기

## 기술 스택

순수 네이티브 — 외부 의존성 없음.

| 기능 | 사용 |
|------|------|
| 메뉴바 | `NSStatusItem` |
| 웹캠 | `AVCaptureSession` |
| 양손 추적 + 좌/우 구분 | Vision `VNDetectHumanHandPoseRequest` (chirality) |
| 주먹 감지 | 손가락끝→손목 / MCP→손목 거리 비율 |
| 투명 오버레이 | borderless click-through `NSWindow` |
| 형광펜·반짝이 | `plusLighter` 글로우 스트로크 + `CAEmitterLayer` |

## 빌드 & 실행

정식 Xcode 없이 Command Line Tools만으로 빌드됩니다.

```bash
./build.sh        # build/WinkDraw.app 생성 (ad-hoc 서명)
./build.sh run    # 빌드 후 바로 실행
```

또는 직접 실행:

```bash
open build/WinkDraw.app
```

## 사용법

1. 메뉴바의 ✋ 아이콘 클릭 → **Start Drawing**
2. 첫 실행 시 카메라 권한 허용
3. 오른손 검지로 위치를 잡고, 그리고 싶을 때 왼손으로 주먹 ✊
4. **Clear Canvas** (⌘K) 로 지우기, **Stop Drawing** 으로 멈춤

## 메뉴

- **Start / Stop Drawing** — 추적 시작/중지
- **Clear Canvas** (⌘K) — 화면 지우기
- **Quit** (⌘Q) — 종료

## 조정 포인트

- `VisionProcessor.fistRatioThreshold` — 주먹 감지 민감도 (클수록 잘 인식, 오작동↑)
- `VisionProcessor.drawingChirality` / `signalChirality` — 손 좌우가 바뀌어 느껴지면 두 값 교체
- `OverlayWindowController.smoothing` — 펜 떨림 보정 (낮을수록 부드럽지만 느림)
- `DrawingView.palette` — 형광펜 색상
- `DrawingView` 글로우 lineWidth / 알파 — 형광펜 두께·발광
