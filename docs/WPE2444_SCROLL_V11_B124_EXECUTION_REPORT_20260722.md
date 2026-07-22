# WPE 2.44.4 Scroll Priority V11 / B124 실행 보고서

작성일: 2026-07-22

대상 앱: `BB10Browser44`

대상 엔진: WPE WebKit 2.44.4 V11R2

논리 빌드 번호: `124`

## 1. 최종 적용 범위

이번 사이클은 다음 네 목표를 한 번에 적용했다.

1. 직접 터치·트랙패드·관성 구간에서 스크롤을 타일 작업보다 우선한다.
2. 앱이 별도 관성을 중복 생성하지 않고 WebCore 네이티브 관성을 사용한다.
3. 스크롤 속도에 따라 CPU 타일 raster 빈도와 개수를 제한한다.
4. Q20의 남는 자원을 사용하도록 RAM resource cache, painting thread, GPU texture budget을 상향한다.

현재 주요 값은 다음과 같다.

| 항목 | 값 |
|---|---:|
| `kinetic-scroll` | `native` |
| `trackpad-kinetic-idle-ms` | `60` |
| RAM resource cache | `96MB` |
| Nicosia painting threads | `2` |
| GPU texture budget | `160MB` |
| fast raster threshold | `0.70 px/ms` |
| fast raster interval | `32ms` |
| slow raster interval | `16ms` |
| active raster quota | `1 tile` |
| idle raster quota | `2 tiles` |
| idle upload quota | `2 tiles` |
| retained CPU 범위 | 최대 `50,000px` |
| idle prepaint | `6 viewport` |
| upload band / drain | `512KB / 16MB` |
| GPU fence | `0` |

WebGL, WebAudio, Video/MediaSource, WebAssembly 등 이번 목표 밖의 기능은 켜지 않았다.

## 2. V11R2 엔진 검증

엔진 소스 커밋:

- `9a1027f fix: harden V11 kinetic raster scheduling`
- `104af86 chore: report all V11 patched sources`

Windows 엔진 artifact:

```text
C:\bb10dev\BB10Browser_2444\artifacts\scroll-priority-v11-r2-20260722-100612
```

검증 해시:

```text
source engine SHA-256:
cb791bfc3551f38a3388dc4798b646d82b81d727d65b6ac7b4d19315ba350572

staged/packaged engine SHA-256:
7472449d624a5372d68058a3626be2d049dce03a4287d804ad95daadc7cb4c39
```

V11R2는 다음 안전 보완을 포함한다.

- 실제 async overlay가 적용된 경우만 native kinetic publication으로 인정
- 새 root/layer tree에 overlay를 적용할 수 없으면 full-scene으로 fail-open
- visible tile raster를 backing store 사이에서 round-robin 처리
- 현재 viewport 후보가 없을 때 빈 raster flush를 반복하지 않음
- direct/kinetic 구간에 bounded visible raster와 지연 upload 재예약 적용
- texture budget `64..256MB` 범위를 실제 엔진이 수용

## 3. 실기기 측정

측정 실행은 Debug PID `697045093`, WebProcess PID `699977969`에서 진행했다. 모든 입력은 `loading=0`이었으므로 이 표는 **로드 완료 후 스크롤**만 대표한다. 로딩 중 스크롤은 별도 재측정이 필요하다.

### 3.1 터치

| 구간 | 결과 |
|---|---:|
| input → app dispatch | median `21ms`, p95 `54ms` |
| dispatch → WebKit scroll | median `97ms`, p95/max `673ms` |
| WebKit scroll → swap | median `17ms`, p95/max `73ms` |
| input → swap | median `144ms`, mean `196ms`, p95/max `691ms` |
| expected present 누락 | `1/18`, `5.6%` |

터치는 이전 보존 로그보다 중앙값과 present 누락률이 개선된 방향이다. 다만 이전 로그의 BAR/settings provenance가 완전하지 않으므로 동일 조건 A/B로 단정하지 않는다.

### 3.2 트랙패드

| 구간 | 결과 |
|---|---:|
| input → app dispatch | median `1ms`, mean `1.7ms`, max `5ms` |
| dispatch → WebKit scroll | median `112ms`, p95 `350ms`, max `1726ms` |
| WebKit scroll → swap | median `21.5ms`, p95 `68ms`, max `72ms` |
| input → swap | median `127.5ms`, mean `218ms`, p95 `378ms`, max `1775ms` |
| expected present 누락 | `4/26`, `15.4%` |

최악 seq 27은 다음과 같다.

```text
input       158610344
app dispatch 158610347  (+3ms)
WebKit scroll 158612073  (+1726ms)
swap          158612119  (+46ms)
```

따라서 트랙패드의 주 병목은 앱의 Screen/BPS 입력 큐나 8ms coalescing이 아니다. `wpe_view_backend_dispatch_axis_event()` 호출이 빠르게 끝난 뒤, WebKit/WebCore가 실제 scrolling node에 이벤트를 반영하기 전 구간이다. `trackpad-dispatch-ms=8→4`는 최대 수 ms만 줄이면서 이벤트 flood를 늘릴 수 있어 현재 근거로는 적용하지 않는다.

08:02의 이전 interaction 파일은 트랙패드 dispatch→scroll median `32ms`였지만, V11 관련 커밋들이 09:04 이후에 만들어졌고 해당 파일에는 APP_VERSION/settings/engine hash가 없다. 유효한 과거 참고값이지만 동일 V11R2 회귀 증거로 사용하지 않는다.

### 3.3 안정성

측정 중 다음 오류는 없었다.

- 앱/NetworkProcess/WebProcess crash 또는 signal
- `EGL_BAD_ALLOC`
- GL `0x506`
- FBO 오류
- fatal/assert

V11R2 설정과 엔진 런타임 로그도 실제로 확인됐다.

## 4. 800MB 반복 cache clear 발견과 수정

기존 앱은 여유 RAM이 약 `790..805MB`인 정상 상태에서도 30초마다 WebKit RAM resource cache를 비웠다.

```text
158612086  free 797MB, clear
158642302  free 790MB, clear
158672426  free 796MB, clear
```

이는 96MB RAM cache를 유지해 재디코드·재페인트를 줄이려는 목표와 반대다. 다만 seq 27의 1.726초 정지는 cache clear보다 먼저 시작됐고, clear는 정지가 풀린 뒤 13ms 후 실행됐다. 따라서 cache clear는 최악 지연의 직접 원인으로 확정하지 않는다.

앱 커밋 `22ad9f2`에서 다음 정책으로 교체했다.

| 여유 RAM / 상태 | 동작 |
|---|---|
| `>=620MB` | RAM resource cache 유지 |
| `<620MB`, idle | WebKit memory cache만 정리 |
| loading/recent input/post-load/editor/foreground grace | routine clear 보류 |
| `<560MB`, direct/kinetic 종료 후 | urgent memory-cache clear 허용 |
| `<560MB`, grace 종료 후 | page soft suspend 가능 |
| `<300MB` | cache clear/governor/watchdog를 건너뛰고 WebProcess hard guard 우선 |
| `>=620MB` | suspended page resume 경계 포함 |

쿠키, 로그인, localStorage 등 durable data는 cache clear 대상이 아니다.

새 Debug 실기기 로그:

```text
GATE9_GOVERNOR_CACHE_POLICY clear_mb=620 suspend_mb=560 resume_mb=620
    busy_defer=1 urgent_below_suspend=1
```

홈 화면에서 2분 이상 `997..1012MB`가 유지되는 동안 과거의 30초 반복 clear는 발생하지 않았다. Naver에서 약 790MB가 되는 조건은 새 빌드에서 다시 확인해야 한다.

## 5. 최종 BAR 및 설치

두 flavor는 기능 설정과 build ID가 같고, Debug만 정상 진단을 강제로 켜며 Release는 강제로 끈다. 엔진은 재빌드하지 않고 검증된 V11R2 artifact/dependency named volume을 재사용했다. bind mount는 사용하지 않았다.

| Flavor | BAR | SHA-256 | 진단 |
|---|---|---|---|
| Release | `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B124-V11R2-Cache620-Release-Rooted.bar` | `a130c262f707e16bc8b1425185922e760a53d46f12f61f82f2342310db6f7fa8` | off |
| Debug | `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B124-V11R2-Cache620-Debug-Rooted.bar` | `f86fcc20b591b8ed41792531d4b5bb1fb0c6db04958f3b1e3a52a3685be74b2e` | on |

공통 packaged settings SHA-256:

```text
991f03142042d9b59444569db949c1e532c83302f2b5b3569663d78da2db994f
```

두 BAR 모두 다음 감사를 통과했다.

```text
AUDIT_OK elf_files=62 needed_edges=314 missing=0
```

rooted installer 결과:

- Release `actual_version=1.0.0.124`, `progress::100`, `result::success`
- Debug `actual_version=1.0.0.124`, `progress::100`, `result::success`

## 6. 현재 판정과 다음 검증

완료된 것은 V11R2의 스크롤 우선·네이티브 관성·속도 기반 raster·자원 상향, BAR provenance, paired Debug/Release 설치, 반복 cache clear 제거다.

아직 확정하지 못한 것은 다음 두 항목이다.

1. 실제 Naver hydration 중 터치/트랙패드가 빈 흰 영역을 통과하면서도 부드럽게 움직이는지
2. 트랙패드의 WebKit 적용 전 긴 tail이 새 Cache620 Release 체감에서도 반복되는지

Debug는 병목 위치를 기록하기 위한 빌드라 각종 probe가 켜져 있다. 최종 체감은 Release에서 별도로 판단해야 한다. Debug에서 input→dispatch가 계속 수 ms인데 dispatch→scroll만 길다면 다음 단계는 앱 knob가 아니라 WPE/WebCore의 axis-event→scrolling-thread 전달 또는 in-flight raster 선점 구조다.
