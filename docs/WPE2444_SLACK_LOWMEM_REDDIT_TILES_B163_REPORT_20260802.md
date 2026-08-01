# WPE 2.44.4 Slack 저메모리·Reddit 타일 최종 보고서 (2026-08-02)

## 1. 결론

- Slack 전체 워크스페이스 종료는 앱의 100MB guard나 WebProcess crash가 아니라,
  시스템 여유 메모리가 약 133~145MB까지 내려간 뒤 BB10 OS가 현재 전면 앱을
  종료한 것이다.
- `jsc-ram=512`, `ram-http-cache=off`, `memory-resource-cache-mb=64`,
  `page-cache=off` 조합은 시험용 Slack 로드에서 454초 이상 프로세스를
  유지했지만, 로그인된 전체 워크스페이스 생존을 증명하지 못했다.
- 위 Slack 저메모리 후보를 일반 웹 기본값으로 쓰면 로딩 성능을 잃으므로, 일반
  기본값은 `jsc-ram=768`, HTTP cache 192MB, resource cache 128MB,
  page cache on을 유지한다.
- Reddit의 군데군데 늦게 채워지는 화면은 이미지 디코더/GL 실패보다,
  무한 피드가 스크롤 중 DOM과 이미지를 대량 추가하는 동안 direct scroll이
  raster 0타일 정책을 유지하고 scene/tile 재생을 350ms 더 보류하는 현상과
  일치한다.
- 로딩 우선 정책을 보존하기 위해 idle raster/upload를 항상 4개로 강제하지
  않고, physical scroll 종료 후 복구 시작만 `350ms -> 200ms`로 앞당긴다.
  이 변경은 앱-only이며 E5 엔진은 그대로 유지한다.

## 2. Slack 100MB 원인 귀속

기준 수집:

`C:\bb10dev\BB10Browser44\.device\site-tests\20260802-021715-ad252e9c-b162-slack-guard100-memory-attribution-r3`

- WebProcess: 약 111MB에서 약 707MB까지 증가
- UI process: 약 50MB
- NetworkProcess: 약 42~55MB
- MemFree: 약 805,320KiB에서 169,828KiB까지 감소
- 시스템 로그: free RAM 약 133MB에서 severe low-memory 임계값 160MB 아래로
  진입한 뒤 현재 전면 Debug 앱에 종료 요청
- 앱 guard, memguard, signal crash 및 engine assertion 증거 없음

따라서 100MB guard를 더 낮추는 방식은 해결책이 아니다. OS가 앱 guard보다
앞선 160MB 부근에서 전체 앱을 종료한다.

## 3. Slack 생존 조합과 기능 재활성화

생존 기준:

`C:\bb10dev\BB10Browser44\.device\site-tests\20260802-022533-17343368-b162-slack-guard100-lowmem-survival-r1`

- `mem-guard=100`
- `jsc-ram=512`
- `ram-http-cache=off`
- `memory-resource-cache-mb=64`
- `page-cache=off`
- baseline JIT threshold 1000, concurrent JIT off
- 454초 이상 생존, Slack 두 로드 완료, 최소 free RAM 약 226MB

독립 재활성화 결과:

| 후보 | 결과 | 판정 |
|---|---|---|
| page cache on | 생존했으나 두 번째 로드 120초 timeout | 제외 |
| resource cache 128MB | free 약 143MB에서 OS 종료 | 제외 |
| JSC 768MB | free 약 145MB에서 OS 종료 | 제외 |
| HTTP cache on | free 약 145MB에서 OS 종료 | 제외 |

이 결과만으로 현재 WPE 2.44.4/Q20에서 전체 Slack 워크스페이스가 생존한다고
판정해서는 안 된다. 당시 시험은 실제 로그인된 워크스페이스가 화면을 구성하는
최대 메모리 구간과 동등하지 않았다.

### 3.1 실사용 전체 워크스페이스 반증 (2026-08-02)

동일한 shared 저메모리 설정을 적용한 뒤 사용자가 로그인된 워크스페이스에
진입한 실사용 시도에서 다음 시스템 로그를 확인했다.

| 시각 | BB10 여유 메모리 | 상태 |
|---|---:|---|
| 08:06:33 | 349MB | EarlyWarning 진입 |
| 08:07:32 | 249MB | Warning 진입 |
| 08:07:48 | 196MB | Warning 지속 |
| 08:08:04 | 148MB | Severe 진입 |
| 08:08:04 | 148MB | 백그라운드 종료 대상이 없어 현재 브라우저에 exit 요청 |
| 08:08:06 | 265MB 이상 회복 | 브라우저 전체 프로세스 종료 확인 |

crash signal이나 WebKit assertion보다 BB10 `MemoryMonitor`의 현재 앱 종료 요청이
먼저 기록됐다. 따라서 100MB guard, JSC 512MB, HTTP cache off, resource cache
64MB, page cache off까지 적용해도 **실제 전체 워크스페이스에서는 OS 저메모리
종료를 막지 못한다.**

기기 이벤트상 Release는 시작 후 약 5초에 사용자 닫기 이벤트로 종료됐고,
직후 같은 shared 설정과 같은 E5 엔진의 Debug에서 전체 워크스페이스 시도가
진행됐다. 그러므로 정확한 Release 로그인 회차의 형식적 비교는 아니지만,
기존의 “저메모리 조합으로 Slack 전체 워크스페이스가 해결됐다”는 판정은
철회한다. 현재 증거로는 WPE 2.44.4/Q20의 앱 설정만으로 전체 Slack
워크스페이스를 안정적으로 사용하는 경로가 없다.

## 4. Reddit 원인과 후보 A/B

현대 Reddit 기준 수집:

`C:\bb10dev\BB10Browser44\.device\site-tests\20260802-030718-e6c74850-b162-reddit-modern-baseline-r1`

- 초기 FCP 약 2.424초, load 약 21.247초
- 초기 이미지 20개 중 `preview.redd.it` 15개, lazy 이미지 6개
- GL/texture/decode fatal 증거 없음
- 스크롤 probe 유효 기준값: 35프레임 모두 50ms 초과, p50 251ms,
  p95 1,404ms, max 38,095ms
- probe 동안 DOM +1,803, 이미지 +96, 완료 이미지 +34, 문서 높이
  +15,425px

후보 결과:

| 후보 | 결과 | 판정 |
|---|---|---|
| idle raster/upload base 3 -> 4 | 독립 회차 p50/p95는 개선됐지만 반복 회차에서 초기 load가 약 7~11% 느리고 probe 완료가 불안정 | 전역 승격 안 함 |
| scroll 중 raster 허용 | 페이지 load/probe를 굶김 | 제외 |
| offscreen tile culling 해제 | load 64초, p95 2.346초 | 제외 |
| settle 350 -> 200ms | 초기 로드·캐시·JIT는 그대로 두고 physical scroll 뒤 held scene/tile 재생만 150ms 앞당김 | B163 적용 |

최종값은 direct physical raster 0, kinetic visible tile 1, idle raster/upload
3..4 adaptive, recovery interval 16ms를 유지한다. 즉 입력 반응을 위해 만든
0-raster 경계를 무너뜨리지 않고, 손을 놓은 뒤 화면 복구를 더 빨리 시작한다.

## 5. 최종 일반 웹 설정

- JIT: baseline, threshold 1000, concurrent/RegExp JIT off
- JSC RAM: 768MB
- HTTP RAM cache: on, web-browser model, 192MB
- resource cache: 128MB
- page cache: on
- visible tiles during loading: on
- WebProcess prewarm: on
- style/query cache: 1024/512
- worker budget/message-port coalescing: 0/off
- mimalloc: off, system allocator
- scroll settle: 200ms
- idle raster/upload: 3..4 adaptive

## 6. 롤백

Reddit/스크롤 복구 변경만 되돌리려면 shared settings의
`scroll-settle-ms=350`을 적용하고 앱을 정상 종료 후 다시 실행한다. 엔진이나
BAR를 되돌릴 필요는 없다.

## 7. B163 설치 및 최종 회귀

- Debug/Release 실제 설치 버전: `1.0.0.163`, installer `result::success`,
  `progress::100`
- 두 설치본의 E5 엔진 SHA-256:
  `e433ac2bfdb9288610160e756ba196ce7ae8f7a5b4369557e9105267e3f0f10a`
- Debug/Release packaged settings와 shared settings SHA-256:
  `05400c42d8f97d41d318cfb819d2841c8146d57d136bee6148bf6edf134b1585`
- 최종 no-touch 회귀:
  `C:\bb10dev\BB10Browser44\.device\b163-final-regression\no-touch-r1`
- Naver, Daum, YouTube, Telegram, Reddit 탐색 성공 5/5, scroll probe 완료
  5/5, 각 완료 시점 process state `HEALTHY`
- Reddit 회귀에서 FCP 2.502초, load 19.778초, 스크롤 뒤 DOM +1,781,
  이미지 +96, 완료 이미지 +34, 문서 높이 +15,314px를 확인했다.

자동 scroll probe는 DOM의 `scrollTo()`를 쓰므로 physical scroll 종료 시점의
200ms settle 경로를 직접 A/B하지 않는다. 따라서 위 수치는 사이트 회귀와
lazy hydration 생존 증거이며, 150ms 빠른 물리 입력 후 복구는 실기기
트랙패드 스크롤로 최종 체감 확인한다.

## 8. 리팩터링 감사

- 실패한 Reddit 실험 전용 profile 분기 32줄을 제거했다.
- Build/Audit의 B160/B162 계약은 보존하고 B163부터 새 settings identity를
  요구하도록 조건을 분리했다.
- compiled settle 기본값 변경 후 남아 있던 진단 fallback 문구
  `default-350`을 `default-200`으로 맞췄다. 이 문자열 정리는 실행 정책이나
  패키지 동작을 바꾸지 않으므로 추가 앱/엔진 빌드는 필요하지 않다.
