# WPE 2.44.4 Kinetic Progress V16 / Input R7 B124 실행 보고서

작성일: 2026-07-23  
대상: BB10Browser44 Debug/Release, WPE WebKit 2.44.4, BlackBerry Q20 rooted USB

## 1. 결론

V16 엔진과 R7 앱을 별도 named Docker volume에서 빌드하고, Debug/Release를 같은 BuildId 124로 패키징·감사·설치했다. 두 설치 job은 모두 `progress::100`, `result::success`를 기록했다.

자동 네이버 시험에서는 navigation commit/load 완료, DOM 생성, 앱/WebProcess/NetworkProcess 생존, 치명 오류와 EGL/GL 오류 0을 확인했다. 초기 pending texture upload watchdog은 1회 발생했지만 반복 폭주는 없었다. 입력 없는 시험에서 V16 fallback tick은 0회였으며, 이는 active kinetic animation이 없을 때 타이머가 정지한다는 설계와 일치한다.

실기기 손가락·트랙패드 관성 품질과 화면 off 뒤 첫 스크롤 반응은 자동 시험으로 판정할 수 없으므로 물리 검증이 남아 있다.

## 2. 수정 배경과 원인

이전 실조작 로그에서는 WebCore native kinetic이 최대 약 4,200px/s로 시작했지만, backend compositor frame이 계속되는 동안 scrolling-thread의 display refresh callback이 수 초 동안 오지 않는 구간이 있었다. V14 watchdog은 마지막에 animation을 종료했으나 그 전까지 관성 위치가 진행되지 않았다.

또한 R6 앱은 로딩 정체 뒤 trackpad elapsed time을 최대 48ms짜리 한 이벤트로 합치고 나머지 capture timeline을 버렸다. 이 때문에 WebCore가 관성 속도를 계산할 때 사용할 연속적인 16ms 표본이 부족해질 수 있었다.

## 3. V16 엔진 변경

- QNX scrolling thread에 active scroll animation 전용 16ms fallback timer 추가
- 정상 display refresh가 최근 12ms 안에 도착했으면 fallback tick 생략
- 마지막 active animation이 끝나면 timer 즉시 정지
- coordinator invalidate 시 timer 정리
- 이벤트 timestamp가 역행하거나 동일하면 native kinetic history 초기화
- 정상 refresh 경로와 WebCore kinetic curve는 변경하지 않음

주요 바이너리 표식:

- `BB10_WPE2444_SCROLL_PRIORITY_V16`
- `fallback-tick=scrolling-thread-v1`
- `native-kinetic-history=reset-nonmonotonic-v1`

엔진 소스 커밋:

- `7a9bf37054977919b973b530e4908833fdfa54ba`

빌드 입력/출력:

- parent: `idle-compositor-v15-r2`
- source: `bb10browser-2444-source-kinetic-progress-v16-r1`
- deps: `bb10browser-2444-deps-kinetic-progress-v16-r1`
- build: `bb10browser-2444-build-kinetic-progress-v16-r1`
- ccache: `bb10browser-2444-ccache-kinetic-progress-v16-r1`
- artifacts: `bb10browser-2444-artifacts-kinetic-progress-v16-r1`
- build log: `C:\bb10dev\BB10Browser_2444\logs\wpe2444-kinetic-progress-v16-r1-20260723-013548Z.log`
- build result: `WPE2444_KINETIC_PROGRESS_V16R1_COMPLETE=1`
- parent 대비 public ABI/NEEDED: 동일

모든 Docker 입력은 named volume으로 분리했으며 bind mount는 사용하지 않았다. 병렬 빌드는 `-j8`, PGO는 미사용이다.

## 4. R7 앱 변경

- 앱 버전 표식: `b124-input-kinetic-r7`
- trackpad capture horizon: 최근 96ms만 유지
- 한 outer-loop에서 최대 3개의 16ms 표본만 catch-up
- 각 표본에 단조 증가하는 별도 timestamp 부여
- 오래된 backlog는 버리고 bounded work 유지
- catch-up을 정상 coalescing으로 다시 합치지 않고 WebCore에 개별 전달
- retained timeline이 현재 시점에 도달한 뒤 native WebCore kinetic으로 handoff
- 작은 주소창의 translate/crop geometry 코드는 변경하지 않음

앱 소스 커밋:

- `27bead080db03c2d489e71ef107fb528124cd1ab`

## 5. BAR 빌드와 감사

두 flavor는 같은 엔진·dependency·기능 설정·BuildId 124를 사용한다. Debug만 진단 코드가 활성화되고 Release는 quiet profile이다.

| Flavor | BAR | BAR SHA-256 | entry SHA-256 |
|---|---|---|---|
| Debug | `BB10Browser44-WPE2444-B124-InputR7-Debug-Rooted.bar` | `0b825d0877eeb1af3abfd6db1322b3b833098b7102574c732533679f9199c6ff` | `bedc6419688cfbc9b53235b5c59093bd39e1385b57613fc9d3a4f3011432aa14` |
| Release | `BB10Browser44-WPE2444-B124-InputR7-Release-Rooted.bar` | `e08834403fb9af44225674b060ed4f1e291af621183a338fb89f122d875245ee` | `f06aa9dd2b80b731fdf82d40eb3b6167ce32a5cf334d2c34eb04a0bf045a80aa` |

공통 결과:

- packaged engine SHA-256: `848868e4a88c29b7bc3db92d619ae0ed871eea290c2e083fe63ffe40648301c0`
- settings SHA-256: `ef974d1ec3db9dae7fceb13979dbcade896caeb03013b8b537008db7ab6e1605`
- ELF files: 62
- NEEDED edges: 314
- missing dependencies: 0
- Development Mode: false

## 6. 기기 설치

경로는 Windows 빌드 노드에서 PLINK/PSCP를 통해 rooted USB `root@169.254.0.1`만 사용했다.

| Flavor | DName | 결과 |
|---|---|---|
| Debug | `com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b` | `progress::100`, `result::success` |
| Release | `com.example.BB10Browser44.testRel_10Browser44d41af1d8` | `progress::100`, `result::success` |

설치 스크립트의 180초 대기가 먼저 끝난 뒤 기기 installer가 비동기로 계속 진행했으므로, 스크립트 반환만으로 성공 처리하지 않고 두 job의 최종 상태를 별도로 감시했다.

## 7. 자동 네이버 시험

결과 경로:

- `C:\bb10dev\BB10Browser44\.device\site-tests\20260723-110749-ee23d49d-inputr7-v16-debug-naver-60s`

결과:

- Debug launch detection: 3.382초
- navigation commit: 0.919초
- FCP: 8.958초
- DOMContentLoaded: 28.554초
- loadEvent: 41.309초
- app load-finished: 41.351초
- 종료 시 app/WebProcess/NetworkProcess 생존
- fatal marker: 0
- EGL/GL 오류: 0
- V16 fallback tick: 0 — 입력/active kinetic이 없으므로 정상
- non-monotonic history reset: 0
- trackpad catch-up/end: 0 — 물리 입력이 없으므로 정상
- pending upload wait: 2
- pending upload completion watchdog: 1
- 설정 복원 전/후 SHA-256: `3521986c565e1d071b7519f1e018ca9a75999bd6636233ed89152508323dd6cc`, byte-identical

첫 자동 시도는 시험 도구의 과거 기본 DName이 Release를 가리켜 navigation 진단이 수집되지 않았다. 제품 실패가 아니며, 별도 Debug DName으로 수정해 위 시험을 통과했다.

Release는 Debug를 완전히 종료한 상태에서 35초 단독 실행했으며 Release 앱 프로세스가 생존하고 Debug 프로세스가 섞이지 않았음을 확인했다. 이 시험은 native home 상태의 quiet-profile 생존 검사이며 Release 웹페이지 load 성능 시험은 아니다.

## 8. 물리 검증 상태

이전 R6 실조작에서 작은 주소창 표시/숨김은 더 자연스러워졌다는 사용자 확인을 받았다. R7은 해당 geometry 경로를 건드리지 않았지만, R7 설치 후 재확인은 아직 하지 않았다.

남은 물리 검증:

1. 빠른 touch flick 뒤 손을 떼도 관성이 계속 진행되는지
2. 빠른 trackpad 이동 뒤 WebCore native kinetic handoff가 보이는지
3. 로딩/흰 미렌더 영역에서 반복 trackpad 입력이 씹히지 않는지
4. 손가락 입력의 간헐적 present 누락이 줄었는지
5. 화면을 약 60초 끈 뒤 unlock하고 즉시 drag할 때 첫 입력이 바로 반응하는지
6. R7에서도 작은 주소창 show/hide가 늘어짐 없이 translate/crop만 하는지

V16의 최종 성공 판정은 위 실조작 로그에서 kinetic start 뒤 regular refresh 또는 fallback tick으로 위치가 계속 진전되고, V14 stale watchdog 종료 전에 자연스럽게 animation이 끝나는 것을 확인해야 한다.
