# WPE 2.44.4 로딩 중 스크롤 V10 정적 분석 및 수정 기록

작성일: 2026-07-22  
대상: `BB10Browser44` + WPE WebKit 2.44.4 QNX ARM32  
기준 빌드: B122 / scroll-priority V9 r2  
후속 빌드: B123 / scroll-priority V10 r2

## 1. 사용자 재현 결과 판정

- 마지막 수동 Debug 세션은 크래시가 아니다.
- 로그에는 `NAVIGATOR_EXIT_RECEIVED`, `EXIT_QUIESCE`, 정상 로그 종료가 순서대로 남았다.
- 종료 직전 여유 RAM은 약 832MB였고 `EGL_BAD_ALLOC`, OOM, fatal/assert, GL 오류는 없었다.
- 앱 입력 수신과 WPE 전송은 대부분 0~15ms였으나, WPE scrolling-tree에서 compositor present까지는 로딩 중 54~469ms, 최악 약 4.45초가 걸렸다.
- 재현 중 핀치 이벤트와 device/render scale 변경은 없었다. 따라서 이번 “이미지가 크게 늘어남”의 주원인은 실제 pinch가 아니다.

## 2. 확정된 엔진 원인

### 2.1 불완전한 Nicosia 커밋

V9에서 스크롤 스레드는 `ScrollingTreeNicosia::applyLayerPositionsInternal()`을 즉시 호출한다. 이때 `SceneIntegration::UpdateScope` 소멸자는 모든 `CompositionLayer::flushState()`를 수행한다.

문제는 이 경로가 레이어의 다음 항목까지 한꺼번에 staging으로 올린다는 점이다.

- position / boundsOrigin
- size / transform / contentsRect
- backingStore / imageBacking
- children / mask / replica 등

그러나 같은 세대의 `Nicosia::BackingStore::flushUpdate()`는 호출하지 않는다. 따라서 로딩 중에는 새 레이어 크기와 이전 세대 타일 텍스처가 한 프레임에 섞일 수 있다.

### 2.2 이전 텍스처 확대 경로

`CoordinatedGraphicsScene::updateBackingStore()`는 TextureMapper 레이어의 새 size를 먼저 적용하고 `CoordinatedBackingStore::setSize()`에는 pending size만 기록한다.

직접 스크롤 중 upload budget이 0이면 `commitTileOperations()`가 호출되지 않아 backing의 실제 `m_size`는 이전 값으로 남을 수 있다. 이후 `rectToRect(oldBackingRect, newTargetRect)`가 기존 텍스처를 새 target 크기로 확대한다. 이것이 사용자가 본 “로드 중 스크롤 시 화면/이미지가 엄청 커짐”과 직접 일치한다.

### 2.3 스크롤 지연 경로

V9의 held `RefPtr<Nicosia::Scene>`은 스냅샷이 아니라 같은 mutable Scene 객체의 참조다. 또한 `states=0`인 compositor frame도 매번 `updateSceneState()`로 전체 레이어 트리, backing, proxy, animation을 순회한다.

따라서 로딩 중 DOM 높이가 `480 → 1,564 → 11,492px`로 증가할 때 스크롤 위치만 옮기려 해도 전체 scene lock 및 레이어 적용과 경쟁했다.

## 3. V10 엔진 수정

### 3.1 async-scroll overlay

- QNX scrolling thread의 `position`, `boundsOrigin`만 레이어별 overlay에 기록한다.
- main-thread pending/staging의 size, transform, contentsRect, backing은 건드리지 않는다.
- overlay는 compositor가 별도 lock으로 소비한다.
- 새 runtime rollback knob: `BB10_WPE_ASYNC_SCROLL_OVERLAY=1/0`.

### 3.2 scroll-only compositor frame

직접/settling 스크롤 중이고 resize가 없을 때:

- mutable Nicosia Scene을 읽지 않는다.
- layer set, size, backing, content proxy를 commit하지 않는다.
- animation traversal을 생략한다.
- 마지막으로 완전히 commit된 TextureMapper tree에 overlay 위치만 적용해 paint/swap한다.
- 타일이 없는 새 영역은 기존 white clear가 그대로 보인다.

스크롤이 멈추면 최신 full scene 하나를 정상 commit해 레이아웃과 타일을 따라잡는다.

### 3.3 backing size 세대 일치

- QNX 전용 GL-free `commitPendingSize()`를 추가했다.
- full scene에서 layer target size와 backing coordinate size를 동시에 반영한다.
- upload budget 0이어도 이전 texture가 새 화면 크기로 늘어나지 않고, 새 영역은 흰색으로 남는다.

### 3.4 안전 조건

- resize는 항상 full-scene 경로로 fail-open한다.
- WebCore synchronous-scrolling reason이 있으면 V9의 강제 scrolling-thread 우회를 사용하지 않는다.
- raw horizontal TouchEvent 경로는 기존 full-scene 동작을 유지한다.
- `didRenderFrame()`, `swapBuffers()`, GPU fence 계약은 변경하지 않는다.
- QNX FBO snapshot 방식은 기존 FBO 오류/복사 stall 위험 때문에 사용하지 않는다.

## 4. 앱 수정

- 새 navigation 시작 시 Screen magnifier/source crop을 반드시 100%로 초기화한다.
- 로딩 중 touch-highlight JavaScript 호출을 생략한다.
- tap slop 기본값을 8px에서 2px로 낮춘다.
- Debug DOM/waterfall/language/login probe는 load-finished 후 10초 및 마지막 입력 후 2초 idle 조건에서 시작한다.
- Debug performance probe는 로딩과 경쟁하지 않도록 load 후 2초에 시작하며 250ms 대신 1000ms 간격으로 실행한다.
- Release 진단 OFF 정책은 그대로 유지한다.

## 5. 검증 범위

사용자 직접 조작 없이 가능한 검증:

- 패치의 실제 V9 r2 source volume 적용 및 재적용 멱등성
- fresh named-volume `-j8` engine build
- V9/V10 source marker, binary knob, manifest 및 ABI 비교
- Debug/Release 동일 B123 빌드·설치
- 자동 실행 후 프로세스 생존, child log, EGL/GL/OOM/fatal 오류 확인
- 자동 axis injection을 통한 input→scroll publication, compositor frame 지연 확인

사용자 조작이 나중에 필요한 최종 검증:

- 실제 손가락/트랙패드 체감
- Naver 동적 이미지 로딩 중 늘어짐 재현 여부
- 수평 carousel과 fixed/sticky 요소의 시각적 정확성

PGO는 사용자 요청에 따라 사용하지 않는다. Docker build는 bind mount 없이 새 named volume과 `-j8`만 사용한다.

## 6. 엔진 빌드 결과

- 엔진 패치 커밋: `c4ca8295304cdbdbac828e300387cc572e3297d9`
- 첫 `scroll-priority-v10-r1` 링크는 QNX 10.3 런타임에
  `__tls_get_addr`가 없어 실패했다. 컴파일러 TLS를 억지로 링크하지
  않고, WebKit의 pthread-specific `Thread::current().uid()`와 32비트
  Atomic owner/depth scope로 교체했다.
- 실패한 r1 볼륨은 재사용하지 않았다. 불변
  `qnx-worker-runtime-r2` 부모에서 새 named volume 세트를 만든
  `scroll-priority-v10-r2`가 `-j8`로 최종 성공했다.
- artifact volume:
  `bb10browser-2444-artifacts-scroll-priority-v10-r2`
- dependency volume:
  `bb10browser-2444-deps-scroll-priority-v10-r2`
- `WPE2444_SCROLL_PRIORITY_V10_BINARY_OK`, Worker Runtime R2, JIT,
  WASM LLInt capability, P2/P3/P4 통합 검사가 모두 통과했다.
- 기존 라이브러리와의 ABI 비교도 통과했다:
  exports 921, dynamic entries 34.
- 빌드에는 bind mount와 PGO를 사용하지 않았다.
