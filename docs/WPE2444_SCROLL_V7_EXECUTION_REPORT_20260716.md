# WPE 2.44.4 스크롤 V7 실행 보고서 (2026-07-16)

## 1. 결론

- 설치본: `BB10Browser44-WPE2444-B65-LayerOnlyV7-Release-Rooted.bar`
- 패키지 버전: `1.0.0.55`
- 앱 패키징 입력 커밋: `f5ac9cc` (실행 코드 커밋 `a4a9c5f`)
- 엔진 변경 커밋: `b5b885e`, `3a6c5e2`
- 설치 결과: `progress::100`, `result::success`
- 앱, `WPENetworkProcess`, `WPEWebProcess`: 설치 후 모두 실행 확인

V7은 V6에서 남은 “세로 제스처 중 본문만 화면 절반가량 오른쪽으로 밀리는 현상”을 QNX/Nicosia의 범위 밖 수평 탄성 스크롤 가설로 검증했다. 빌드와 설치는 성공했지만 사용자 재현 결과 현상은 남았고, 재발 순간 root X가 범위 안이었으므로 이 가설은 주원인에서 제외한다.

## 2. 재현 증거와 원인 판정

재현 시 앱 진단 로그의 모든 동작은 세로 축으로 잠겼다.

- 세로 판정 예: 누적 이동 `(-1,-13)`, `(-4,-10)`, `(-10,-13)`
- `GATE9_HORIZONTAL_TOUCH_*`: 없음
- pinch 이벤트: 없음
- 앱이 보낸 2D scroll의 X축: `0`

동일 재현의 기기 캡처:

- `/accounts/1000/shared/camera/IMG_20260716_022503.png`: 본문 시작 약 `x=263`
- `/accounts/1000/shared/camera/IMG_20260716_002757.png`: 본문 시작 약 `x=296`

고정 헤더는 정상 위치인데 본문/root overflow layer만 오른쪽으로 이동했다. 따라서 빈 texture tile이 아니라 layer X 위치 문제다.

WPE 2.44.4 소스 확인 결과:

- `ScrollingTreeFrameScrollingNodeNicosia::repositionScrollingLayers()`는 layer position에 `-scrollPosition`을 적용한다.
- kinetic/rubber-band animation은 `ScrollClamping::Unclamped` 위치를 전달할 수 있다.
- QNX/Nicosia 경로에는 범위를 벗어난 수평 위치를 확실히 원위치로 돌려놓는 spring-back이 없다.
- 음수 X scroll position이 남으면 layer에는 양수 X translation이 적용되어 캡처와 같은 왼쪽 공백과 오른쪽 본문 이동이 생긴다.

이는 로그, 캡처 방향, 실제 Nicosia 위치 계산을 함께 만족해 V7에서 우선 검증한 가설이었다. 다만 아래 실기기 재발 증거로 주원인에서는 제외됐다.

## 3. V7 변경

`ThreadedScrollingTreeScrollingNodeDelegate::adjustedScrollPosition()`의 QNX 경로에서 X축만 다음 범위로 제한한다.

```text
minimumScrollPosition.x <= adjusted.x <= maximumScrollPosition.x
```

- Y축은 기존 동작 그대로 유지한다.
- 범위 안의 네이버 캐러셀, CSS overflow-x, scroll snap은 유지한다.
- 제거되는 것은 좌우 끝을 넘는 수평 elastic/rubber-band 구간뿐이다.
- 앱의 세로/수평 제스처 분류와 V6 히스테리시스 값은 바꾸지 않았다.
- latest-only scene, compositor scrollbar, scrolling 우선 정책도 그대로 유지한다.

compositor 상태 파일은 V6의 첫 네 필드와 호환하면서 정규화된 X 범위를 뒤에 추가한다.

```text
offsetY viewportHeight contentsHeight timestamp offsetX 0 maximumOffsetX
```

기존 reader는 앞 세 필드만 읽으므로 BAR 내부 앱과의 ABI는 유지된다.

## 4. 빌드 격리와 결과

엔진은 Clang 17/QNX ARM 혼합 툴체인, `-j8`, 새 named volume만 사용했고 bind mount는 사용하지 않았다.

- source: `bb10browser-2444-source-p234-scroll-r9`
- build: `bb10browser-2444-build-p234-scroll-r9`
- ccache: `bb10browser-2444-ccache-p234-scroll-r9` (`r8` 복제)
- artifacts: `bb10browser-2444-artifacts-p234-scroll-r9`
- deps: `bb10browser-2444-deps-p234-scroll-r9`
- runtime: `bb10browser44-runtime-b65-layer-only-v7-release-r1`

`r8` 첫 시도는 진단 helper가 `ScrollingTreeScrollingNode`의 protected min/max API를 직접 호출해 컴파일 실패했다. clamp 본체는 delegate의 합법적인 protected wrapper를 사용했고, 진단 필드만 공개된 offset/size API로 바꾼 뒤 새 `r9`에서 다시 빌드했다. 실패한 `r8`과 기존 `r7`은 덮어쓰지 않았다.

검사 결과:

- 전체 빌드: `5771/5771`
- layer-only binary marker: 통과
- P2/P3/P4 integrated marker: 통과
- Release60 JIT marker: 통과
- ABI: `exports=921`, `dynamic=34`, 통과
- BAR 감사: `elf_files=60`, `needed_edges=306`, `missing=0`
- BAR SHA-256: `1b78cfbce5a3829861da05ad918f5dcf67fba12157ff8ecb22d7da14e439f145`
- engine SHA-256: `184e35fc70db21be20f2f41cfabcabf3dfc0097601fcc7634f22fd4a3c795d5d`
- provenance: `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B65-LayerOnlyV7-Release-Rooted.bar.provenance.json`

## 5. 설치 후 상태

- 최초 설치 확인 앱 PID: `1260417139`
- 사용자 재실행 후 앱 PID: `1261248627`
- 재실행 후 Network PID: `1261248632`
- 재실행 후 Web PID: `1261252729`
- 설정: production profile, `app-diagnostics=off`
- compositor state: `/dev/shmem/bb10browser-scrollbar-1261248627.txt`

설치 직후 사용자가 아직 스크롤하지 않은 초기 파일은 앱 초기값 `0 0 0 0`이었다. 사용자 재실행과 첫 compositor scroll update 뒤에는 다음 7필드 값이 확인됐다.

```text
279.000 720.000 19623.000 277921671 0.000 0.000 0.000
```

즉 `scrollY=279`, `viewport=720`, `contentsHeight=19623`, `offsetX=0`, 허용 X 범위 `0..0`이다. 현재 root 문서에서는 범위 밖 수평 위치가 compositor 상태에 게시되지 않았다.

## 6. 실기기 회귀 결과

사용자가 B65에서 본문 밀림을 다시 재현했다. 재발 상태를 움직이지 않고 읽은 값은 다음과 같다.

```text
app=1261248627
network=1261248632
web=1261252729
scrollbar=3217.000 720.000 19623.000 277929180 0.000 0.000 0.000
scroll-priority=0 0 1 1 1
```

- 앱과 두 자식 프로세스는 모두 실행 중이었다.
- `scrollY=3217`인 밀림 상태에서도 `offsetX=0`, 허용 X 범위 `0..0`이었다.
- 따라서 V7의 root horizontal clamp는 정상 작동했지만 화면 밀림을 해결하지 못했다.
- root scrolling node의 horizontal elastic overscroll은 이번 재발의 원인이 아니다.
- 다음 후보는 non-root overflow/content layer의 stale transform, Nicosia scene 내부의 개별 layer 위치, 또는 사이트 DOM/JS transform이다.

여기서 추가 빌드는 중단한다. 다음에 재개한다면 설정값이나 축 threshold를 더 조정하지 말고, 밀리는 layer ID별 `position/transform/clip`을 scene commit과 draw 시점에 비교하는 제한적 RAM trace부터 추가해야 한다. 이 증거 없이 retention, tile budget, frame pacing을 다시 바꾸면 스크롤 체감만 퇴행할 가능성이 높다.

## 7. 롤백

문제 발생 시 B64/V6 BAR로 되돌릴 수 있다.

```text
C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B64-LayerOnlyV6-Release-Rooted.bar
```

V6의 r7 named volumes와 B64 BAR는 보존돼 있다. 현재 기기에는 B65가 설치된 상태로 남겼다. B65에서 새 회귀가 확인된 것은 아니지만 화면 밀림 해결 효과도 확인되지 않았으므로, 안정 기준선이 필요하면 B64로 되돌릴 수 있다.
