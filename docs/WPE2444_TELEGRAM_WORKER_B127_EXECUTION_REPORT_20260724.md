# WPE 2.44.4 Telegram Worker Build 127 실행 보고서

최종 갱신: 2026-07-24  
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20

## 1. 현재 판정

Build 127의 목표는 Telegram Web K의 메인 스레드 호환 모드
(`noWorker=1`)를 전용 Worker 경로로 되돌려 UI 반응성과 장기 실행 성능을
개선하는 것이다.

현재 결론은 다음과 같다.

- Worker Runtime R2의 기본 기능은 Q20에서 실제로 동작한다.
- Telegram 로그인 저장소는 손상되지 않았고 Worker 안에서도 읽을 수 있다.
- Telegram 전용 Worker는 생성되고 메인 페이지와 양방향 메시지를 주고받는다.
- 전용 Worker 경로의 첫 정지점은 Worker API 자체가 아니라
  `DOMContentLoaded` 뒤에 Telegram이 기다리는 첫
  `requestAnimationFrame` 콜백이었다.
- R10에서 100ms timer fallback으로 그 콜백을 한정적으로 보완하자
  `isLocked`, `state`, manager, mirror, localStorageProxy 메시지가 실제로
  진행됐다.
- R10은 15초 뒤 보완을 종료해 후속 UI bootstrap이 다시 멈췄다.
- R12는 채팅 UI가 실제 내용과 함께 보일 때까지 보완을 유지하도록 수정했다.
- R12 Debug/Release BAR는 감사·설치까지 완료됐다.
- 다만 기기가 `passwordLocked`, `DisplayIsActive=false`인 동안에는
  `bbutil_init_egl` 단계에서 실행 자체가 실패하므로 R12 실기기 판정은
  아직 보류다.

따라서 **전용 Worker를 제품 기본값으로 바꾼 상태는 아니다**.
현재 설치본의 기본값은 계속 검증된 `telegram-worker-mode=main`,
즉 `noWorker=1`이다. R12 코드는 진단 시험에서 명시적으로
`telegram-worker-mode=dedicated`를 선택했을 때만 검증 대상이 된다.

## 2. 안전 경계

- Telegram 로그인 저장소는 시험 전에 두 번 별도 백업했다.
- 백업 SHA-256:
  `AC07F416D915B84F5D65DBAD597E67998D190D4031A9048313809B2E68FD2970`
- 백업 위치:
  - `C:\bb10dev\BB10Browser44\.device\telegram-storage-backups\20260723-224817-b126-pre-worker\telegram-debug-20260723-224817.tar`
  - `C:\bb10dev\BB10Browser44\.device\telegram-storage-backups\20260723-224931-b126-pre-worker\telegram-debug-20260723-224931.tar`
- Worker 저장소 시험은 read-only cursor 순회만 수행하며 값을 로그로
  기록하지 않는다.
- WebAssembly는 계속 OFF다.
- PGO는 사용하지 않았다.
- 2.40.5 및 2.42.5 프로젝트·이미지·컨테이너·볼륨은 건드리지 않았다.
- 엔진과 앱 조립은 격리된 Docker named volume과 `docker cp` 경로만
  사용했고 bind mount는 사용하지 않았다.
- Debug와 Release는 같은 BuildId 127과 같은 기능 설정을 사용한다.
  진단만 Debug에서 활성화된다.
- 실패한 반복 빌드 때문에 BuildId를 추가로 올리지 않았다.

## 3. 검증된 기준선

### 3.1 Build 126 메인 스레드 경로

URL:

```text
https://web.telegram.org/k/?noWorker=1#93372553
```

증거:

```text
C:\bb10dev\BB10Browser44\.device\site-tests\20260723-210225-e6a2a376-b126-telegram-webapp-layout
```

결과:

- navigation commit: 1.590초
- load finished: 5.825초
- `pageChatsDisplay=flex`
- `pageChatsVisible=true`
- `telegram_ui_ready=true`
- 앱·WebProcess·NetworkProcess 생존
- fatal marker 없음
- resource 13개, 약 674KB

이 경로는 기능 기준선으로 유지한다. 다만 Telegram의 무거운 작업이 메인
페이지에서 실행되므로 사용자 체감이 느리다.

### 3.2 Worker Runtime R2 기능

HTTPS Worker 안에서 다음 항목을 실제 실행해 통과했다.

- `crypto.getRandomValues`
- `crypto.subtle.digest`
- IndexedDB open/create/read/delete
- `fetch`
- WebSocket 생성·연결
- dynamic import
- MessagePort 및 transferable
- ArrayBuffer
- BigInt

Telegram의 실제 저장소도 Worker에서 열고 읽었다.

| DB | 버전 / store | 결과 |
|---|---|---|
| `tweb-common` | v8 / `session` | store 3개, record 3개 |
| `tweb-account-1` | v9 / `users` | store 14개, record 7개 |

따라서 “Worker에서 WebCrypto 또는 IndexedDB를 사용할 수 없어 Telegram이
멈춘다”는 가설은 기각한다.

## 4. 반복 시험

### 4.1 R9 — Worker 시작 지연

가설:

- 페이지 bootstrap과 전용 Worker 초기화가 동시에 진행돼 단일 코어를
  과점유한다.
- `state`가 준비될 때까지 메인 Worker 시작을 늦추면 UI가 나올 수 있다.

시험:

- Worker 시작을 `state`까지 미룸
- 최대 30초 fallback

증거:

```text
C:\bb10dev\BB10Browser44\.device\site-tests\20260724-010320-01f73d9f-b127-worker-bootstrap-dedicated-r9
```

결과:

- commit / load finished 성공
- `pageChatsDisplay=none`
- `telegram_ui_ready=false`
- `isLocked`와 `state` 메시지 자체가 나오지 않음
- 저장소와 Worker capability는 정상
- 앱·WebProcess·NetworkProcess 생존
- fatal marker 없음

판정:

**Worker 시작 순서 또는 단순 CPU 경합이 첫 원인은 아니다.**

### 4.2 R10 — 초기 rAF 15초 보완

Telegram source map을 통해 다음 순서를 확인했다.

```text
DOMContentLoaded
  -> preventCrossTabDynamicImportDeadlock()
  -> fastRafPromise()
  -> requestAnimationFrame()
  -> PasscodeLockScreenController.waitForUnlock()
  -> loadAllStates()
  -> sendAllStates()
```

전용 Worker 경로에서는 첫 native rAF가 한 번도 돌아오지 않았다. R10은
native rAF를 먼저 요청하고 100ms 안에 응답이 없을 때만 timer로 같은
콜백을 한 번 완료했다. 이 보완은 15초 뒤 종료했다.

증거:

```text
C:\bb10dev\BB10Browser44\.device\site-tests\20260724-011418-c9686fc7-b127-telegram-startup-raf-dedicated-r10
```

핵심 결과:

- `nativeCallbacks=0`
- `fallbackCallbacks=3`
- `scheduled=3`
- `isLocked=1`
- `state=8` — Telegram이 4개 state 작업을 두 차례 전송
- manager 호출 13개
- mirror 호출 45개
- localStorageProxy 호출 10개
- Worker 저장소 read 성공
- HTML 길이 13,289 -> 17,909
- `pageChatsDisplay=none`
- `telegram_ui_ready=false`
- 앱·WebProcess·NetworkProcess 생존
- fatal marker 없음

시간:

- navigation commit: 2.807초
- DOMContentLoaded: 8.681초
- load event: 10.383초
- load finished: 11.010초
- resource 5개, 약 375KB

판정:

첫 rAF 정지는 원인 경로로 검증됐다. 다만 15초 제한은 UI bootstrap이
끝나기 전에 보완을 꺼 버려 충분하지 않았다.

Worker 진단에 `id=3`, message `Error` 한 건이 있으나, Telegram의 주
Worker인 `id=2`는 이후에도 양방향 batch를 정상 처리했다. 이 오류가
보조 Worker의 정상 종료인지 실제 장애인지는 아직 확정하지 않았다.

### 4.3 R11 — UI 표시까지 보완

R11은 50ms fallback을 채팅 UI 표시 또는 90초 상한까지 유지하도록
확장했다.

시험은 코드에 도달하기 전에 기기 상태 때문에 중단됐다.

증거:

```text
C:\bb10dev\BB10Browser44\.device\site-tests\20260724-012352-264a3ccd-b127-telegram-startup-raf-dedicated-r11
```

확인된 상태:

- `isDeviceLocked::passwordLocked`
- `DisplayIsActive:b:false`
- `curr_window::none`
- 앱 직접 실행 시 `bbutil_init_egl failed`
- 시험 전/후 설정 파일은 byte-identical

판정:

**R11 실패가 아니라 실행 전 차단**이다. 잠긴 화면에서 강제로 재시도하거나
재부팅하지 않았다.

### 4.4 R12 — 빈 wrapper 오판 방지

R11의 `#page-chats` 표시 여부만으로는 비어 있는 wrapper를 UI 완료로
오인할 수 있어 R12에서 종료 조건을 강화했다.

R12 동작:

- 최상위 `web.telegram.org`에만 적용
- `noWorker=1`에는 적용하지 않음
- native rAF를 항상 우선 요청
- 50ms 동안 native frame이 없을 때만 해당 callback을 timer로 한 번 완료
- opaque compatibility ID로 native ID 충돌 방지
- `cancelAnimationFrame` 취소 의미 보존
- `#page-chats`가 다음 조건을 모두 만족할 때만 UI 준비로 판정
  - `display != none`
  - `visibility != hidden`
  - `opacity > 0`
  - 자식 요소 또는 공백이 아닌 text 존재
- UI 준비 뒤 2초 grace 후 완전한 native delegation으로 전환
- 90초 safety ceiling
- 종료 시 interval과 safety timer 정리

정적 단위 시험 결과:

```json
{"ok":true,"scheduled":2,"fallbackCallbacks":1,"cancelled":1,"stopReason":"ui-visible"}
```

시험이 확인한 항목:

- 멈춘 native rAF에 fallback이 정확히 한 번만 실행됨
- 취소한 callback은 실행되지 않음
- 빈 `#page-chats`는 보완을 종료하지 않음
- 내용이 채워진 `#page-chats`는 2초 뒤 보완을 종료함
- 종료 뒤에는 timer가 가짜 frame을 만들지 않음
- `noWorker=1`에는 hook을 설치하지 않음

앱 커밋:

```text
68885a3 Harden Telegram startup frame handoff
```

## 5. R12 빌드·감사·설치

공통 입력:

- BuildId: 127
- engine artifact:
  `bb10browser-2444-artifacts-input-gate-v20-r1`
- dependencies:
  `bb10browser-2444-deps-input-gate-v20-r1`
- engine SHA-256:
  `DC72162BEC55C8CAE3AFDC849231125CC8C5DD21EA3CA4E162AD31D106CECA83`
- settings SHA-256:
  `A76EF7501C53F97DF321083163E0031301AC8A07528C6834E0818A50298B4BA0`

| Flavor | BAR | BAR SHA-256 | entry SHA-256 |
|---|---|---|---|
| Debug | `BB10Browser44-WPE2444-B127-TelegramStartupRafR12-Debug-Rooted.bar` | `0F4D50CFFE651B0ADDF11C9BDA83C9200289903DDAD658126FD0A429B044E444` | `46DC46CD3CDA4BF5242C5D92C672F1646169712DB4DE3435879821C1FF88D735` |
| Release | `BB10Browser44-WPE2444-B127-TelegramStartupRafR12-Release-Rooted.bar` | `B22F99A9C0F7B804C35C51830A5C23B55C8DF96A0F7CE51CB422B185C5B3FE04` | `43CAE61F2D65E7EBA0CFF25243145A5F10C534562B38753F2A7B23BC2D146713` |

두 BAR 모두:

```text
AUDIT_OK elf_files=62 needed_edges=314 missing=0
```

설치:

- Debug: `1.0.0.127`, `progress::100`, `result::success`
- Release: `1.0.0.127`, `progress::100`, `result::success`
- Developer Mode 설치 경로를 사용하지 않음
- USB 기기 주소는 `169.254.0.1`만 사용

작업 재개 직후 BAR SHA-256과 Windows Git HEAD를 다시 확인했다.

- Windows HEAD:
  `68885a306f92dcaa242ef1327654c75bdf4a4555`
- Debug/Release BAR SHA-256: 위 표와 일치
- R12 이름의 잔여 Docker container: 없음

## 6. 아직 하지 않은 것

- R12 전용 Worker 경로의 실기기 UI 완료 판정
- R12 warm restart 반복
- `telegram-worker-mode=dedicated`를 제품 기본값으로 변경
- `id=3` Worker 오류의 정확한 script URL/역할 확정
- 일반적인 WPE rAF scheduler를 엔진 전체에서 변경

2026-07-24 후속 app-only
`BB10Browser44-WPE2444-B127-SlackCaptchaEvidenceR1` Debug/Release가
설치됐다. 이 패키지는 Slack CAPTCHA probe가 페이지 이동 중 성공 증거를
지우지 않도록 보존하는 진단 변경만 추가했다. Telegram startup rAF R12,
엔진 SHA-256, settings SHA-256은 위 R12 패키지와 동일하다. 따라서
Telegram dedicated Worker의 실기기 판정은 여전히 이 문서의 미완료
항목이며, 기기 잠금 해제 뒤 새 Debug 패키지로 진행한다.

특히 마지막 항목은 아직 하지 않는다. 정적 WPE 2.44.4 소스에서
`LayerTreeHostTextureMapper::createDisplayRefreshMonitor()`가 `nullptr`를
반환하는 것은 확인했지만, WebCore에는 `RenderingUpdateScheduler`의 timer
fallback도 있다. 따라서 null display refresh monitor 하나만으로 엔진
근본 원인이 입증됐다고 단정할 수 없다.

앱의 R12 보완은 Telegram startup에만 적용되는 제한적 우회다. 실기기
검증 전 엔진 전체의 rAF 의미를 바꾸면 다른 사이트의 애니메이션, idle
정책, 전력 소모와 스크롤 성능까지 흔들릴 수 있다.

## 7. 다음 실기기 판정 절차

기기 잠금을 풀고 화면이 켜진 상태에서 Debug R12를 다음 조건으로 시험한다.

```text
URL: https://web.telegram.org/k/?debug=1
telegram-worker-mode=dedicated
결과 URL 예상: https://web.telegram.org/k/?debug=1&noSharedWorker=1
wait: 90초
```

통과 조건:

- `committed=true`
- `load_finished=true`
- `pageChatsDisplay=flex`
- `pageChatsVisible=true`
- `telegram_ui_ready=true`
- `telegramStartupRaf.stopReason=ui-visible`
- `fallbackCallbacks > 0`이어도 허용
- 앱·WebProcess·NetworkProcess 생존
- fatal marker 없음
- 현재 Telegram 로그인 저장소 유지

첫 시험을 통과하면 같은 조건으로 warm restart를 한 번 더 수행한다.

두 번 모두 통과한 뒤에만:

1. packaged default를 `telegram-worker-mode=dedicated`로 변경한다.
2. Debug/Release를 같은 다음 논리 BuildId로 한 번 빌드한다.
3. 두 BAR를 감사하고 설치한다.
4. Release에서 Telegram 채팅 목록·대화방·스크롤 체감을 확인한다.

실패하면 fallback 시간을 무작정 늘리지 않는다. R12의 callback 수,
종료 사유, 마지막 Worker protocol, DOM 상태를 기준으로 다음 정지점을
다시 분리한다.

## 8. 현재 기기·제품 설정

작업 재개 시 기기 상태:

```text
isDeviceLocked::passwordLocked
DisplayIsActive:b:false
curr_window::none
```

제품 설정은 시험용 override를 남기지 않고 복구된 상태다.

- 시작 페이지: Naver
- app diagnostics: OFF
- keep-awake: ON
- WebAssembly: OFF
- Telegram Worker 기본값: `main` (`noWorker=1`)

즉 현재 설치본은 Telegram 기능을 잃지 않는 안전 기준선으로 실행되며,
전용 Worker 성능 개선은 R12 실기기 검증을 통과하기 전까지 opt-in 상태다.
