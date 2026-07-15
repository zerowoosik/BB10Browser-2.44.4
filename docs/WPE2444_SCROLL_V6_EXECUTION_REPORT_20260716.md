# WPE 2.44.4 스크롤 V6 실행 보고서 (2026-07-16)

## 1. 결론

- 설치본: `BB10Browser44-WPE2444-B64-LayerOnlyV6-Release-Rooted.bar`
- 패키지 버전: `1.0.0.54`
- 앱 커밋(패키징 입력): `a4a9c5f`
- 엔진 커밋: `ee69990`
- 기기 프로필: `feel-p1-layer-v6`
- 앱, `WPENetworkProcess`, `WPEWebProcess`: 설치 후 모두 실행 확인

V6는 V5에서 남은 세 문제를 함께 수정한다.

1. 짧은 초기 X 흔들림이 긴 세로 드래그 전체를 수평으로 오판하던 축 잠금
2. 스크롤 중 쌓인 과거 Nicosia scene을 손을 놓은 뒤 순서대로 다시 적용하던 stale replay
3. QNX coordinated scrolling thread가 갱신하지 않는 WebCore/CSS 스크롤바

## 2. 실기기 증거와 원인

### 화면 절반 이동

- 최신 캡처: `IMG_20260716_022503.png`
- 비교 캡처: `IMG_20260716_002757.png`
- 두 캡처 모두 고정 상단 헤더는 정상인데 본문만 각각 약 `x=263`, `x=296`부터 시작한다.
- 따라서 단순 빈 texture가 아니라 별도 본문 layer/container의 오래된 X 위치가 다시 합성된 형태다.

이전 진단 로그에는 다음 오판 사례가 남아 있다.

- axis lock 시작값: `total=-7,5`, threshold `6px`, ratio `1.25x`
- 실제 전체 이동: `(561,229) -> (454,562)`
- 실제로는 Y가 `+333px`인 세로 드래그인데 첫 샘플만 보고 수평 TouchEvent 경로로 잠겼다.

### V5 scene queue

`CoordinatedGraphicsScene::applyStateChanges()`는 전달된 scene마다 `commitSceneState()`를 호출하지만, 이 함수는 `m_nicosia.scene`을 덮어쓴다. 실제 `updateSceneState()`는 뒤에서 한 번 실행되므로 vector의 마지막 scene만 의미가 있다.

V5가 과거 scene을 한 프레임에 하나씩 재생한 것은 upstream 의미와 달랐다. 오래된 X/Y layer 위치까지 다시 반영해 화면이 되감기거나 옆으로 이동할 수 있었고, 긴 동작 뒤 catch-up 시간도 늘렸다.

### 늦는 오른쪽 스크롤바

WPE 2.44.4 QNX/Nicosia 경로에서 `ScrollingTreeScrollingNode`는 content layer 위치를 직접 갱신하지만 vertical scrollbar layer는 같은 scrolling-thread 경로에서 재배치하지 않는다. 따라서 CSS/WebCore scrollbar도 WebProcess main-thread scene commit을 기다렸고, 페이지가 바쁠 때 본문보다 뒤늦게 따라왔다.

## 3. V6 변경

### 축 히스테리시스

- 세로: 기존처럼 `6px` 이상 및 X 대비 `1.25x` 우세 시 즉시 잠금
- 수평: `16px` 이상 및 Y 대비 `1.5x` 우세할 때만 잠금
- `24px` 거리 상한에서도 수평 조건이 불충분한 대각선은 세로로 결정
- 노브: `touch-horizontal-axis-min-px=16`
- 수평 전체 차단이 아니므로 네이버의 명확한 좌우 캐러셀 TouchEvent는 유지

### latest-only scene

- 직접/settling 스크롤 동안 과거 scene vector를 보관하지 않는다.
- 가장 최근 `RefPtr<Nicosia::Scene>` 하나만 교체 보존한다.
- 마지막 입력 후 `350ms` one-shot wake는 유지한다.
- idle 전환 시 최신 scene을 한 번만 적용한다.
- `didRenderFrame()` ACK는 upstream 그대로 유지한다.
- settling 중 texture upload 0, idle prepaint 1 tile/frame 정책도 유지한다.

### compositor 스크롤 표시기

- root scrolling node가 실제 `currentScrollOffset`, viewport 높이, content 높이를 `/dev/shmem`에 기록한다.
- `CoordinatedGraphicsScene`이 page root를 그린 직후 같은 GL frame에서 3px thumb를 그린다.
- DOM, JS scroll event, main-thread layout/scene commit을 기다리지 않는다.
- 페이지 hit-test 영역이 없고 CSS scrollbar는 숨긴다.
- 롤백 모드 `scroll-indicator=webcore`, `scroll-indicator=legacy-js`는 유지한다.

## 4. 빌드와 감사

엔진은 `-j8`, Clang 17/QNX ARM 혼합 툴체인, 새 named volume만 사용했다. bind mount는 없다.

- source: `bb10browser-2444-source-p234-scroll-r7`
- build: `bb10browser-2444-build-p234-scroll-r7`
- ccache: `bb10browser-2444-ccache-p234-scroll-r7` (`r6` 복제)
- artifacts: `bb10browser-2444-artifacts-p234-scroll-r7`
- deps: `bb10browser-2444-deps-p234-scroll-r7`
- runtime: `bb10browser44-runtime-b64-layer-only-v6-release-r1`

검사 결과:

- V6 layer-only binary marker: 통과
- P2/P3/P4 integrated marker: 통과
- Release60 JIT marker: 통과
- ABI: `exports=921`, `dynamic=34`, 통과
- BAR 감사: `elf_files=60`, `needed_edges=306`, `missing=0`
- BAR SHA-256: `28c506954fe9099cdf0d1f3e1dc4cd3a8f92451061ef047491b4adfecdaee964`
- engine SHA-256: `79b9744d7a656806a57a1e78170ac3b6f1be997495a60b22f513e735cbbcd8be`

## 5. 적용값

```ini
layer-only-scroll=on
smooth-first=on
scroll-settle-ms=350
scroll-indicator=compositor
touch-axis-min-px=6
touch-horizontal-axis-min-px=16
active-frame-ms=16
loading-frame-ms=16
texture-budget-mb=128
upload-band-kb=512
upload-budget=16777216
gpu-fence=0
render-downscale=100
zoom-level=150
```

설치 후 런타임 검증:

- 앱 PID: `1246908474`
- Network PID: `1246933107`
- Web PID: `1246937208`
- compositor state file: `/dev/shmem/bb10browser-scrollbar-1246908474.txt`
- 실제 사용자 스크롤 뒤 값: `6488.000 720.000 20149.000 274878064`

이는 root scrolling thread가 `scrollY=6488`, viewport `720`, content
`20149`를 새 RAM 경로에 게시했음을 확인한다. 표시기가 같은 프레임에
보이는지와 화면 절반 이동의 재발 여부는 아래 사용자 체감 판정에 남긴다.

## 6. 남은 실기기 판정

사용자 조작으로 다음을 확인해야 한다.

1. 로딩 중 세로 스크롤을 5~10회 연속해도 멈추지 않는다.
2. 미렌더 영역은 흰색이고 정지 후 점진적으로 채워진다.
3. 오른쪽 표시기가 손가락·트랙패드와 동시에 이동한다.
4. 명확한 좌우 캐러셀은 동작하지만 세로 드래그는 본문을 옆으로 보내지 않는다.
5. 손을 놓은 뒤 과거 위치로 되감기거나 화면 절반이 옆으로 이동하지 않는다.

## 7. 롤백

설정 롤백:

```powershell
.\tools\device\Apply-AppOptSettings.ps1 -Profile feel-p1-layer-v5
```

layer-only 전체 롤백:

```powershell
.\tools\device\Apply-AppOptSettings.ps1 -Profile feel-p1-drain16
```

B63/V5 BAR와 r6 named volumes는 덮어쓰지 않고 보존했다.
