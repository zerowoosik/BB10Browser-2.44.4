# WPE 2.44.4 YouTube · Telegram 호환성 Build 125 실행 보고서

최종 갱신: 2026-07-23  
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20

## 1. 최종 판정

Build 125는 기존 Input Gate V20 엔진과 스크롤 정책을 그대로 유지한 **앱 계층 호환성 빌드**다.

- YouTube 모바일 검색 결과 목록: **자동 실기기 검증 완료**
- Telegram 로그인 세션·채팅 목록·기존 대화방: **자동 실기기 검증 완료**
- Telegram 실제 손가락 탭 감도: 2px 스크롤 시작을 유지하면서 짧은 탭 흔들림만 보완했으며 **최종 체감 확인 필요**
- Worker/Wasm 동작: **변경 없음**
- WPE/JSC/WebCore: **재빌드 없음**
- Debug/Release: 같은 소스·BuildId 125·엔진·설정, Debug만 진단 활성
- Docker bind mount 및 PGO: 사용하지 않음

## 2. 확인한 원인

### 2.1 YouTube 목록이 나오지 않던 원인

Build 124에서 두 경로를 분리해 확인했다.

1. `m.youtube.com` 진입 뒤 저장된 YouTube 데스크톱 선택 상태 때문에 `www.youtube.com/?app=desktop`으로 전환됐다.
2. 무거운 데스크톱 번들은 이 no-video 포트에 없는 `HTMLVideoElement` 전역을 타입 메타데이터 초기화 중 직접 참조해 중단됐다.
3. 모바일 경로를 강제하면 데스크톱 오류는 사라졌지만, 모바일 검색 UI가 효과음을 준비하면서 `new Audio(...)`를 호출해 `ReferenceError: Can't find variable: Audio`로 초기화가 중단됐다.

메모리 부족, GL 오류, WebProcess 사망이 목록 미표시의 직접 원인은 아니었다.

### 2.2 Telegram이 다시 안 되는 것처럼 보인 원인

Build 124에서도 다음 엔진·사이트 상태는 정상이었다.

- `https://web.telegram.org/k/?noWorker=1`에서 로그인된 채팅 목록 생성
- IndexedDB, localStorage, WebCrypto 정상
- 기존 대화 해시 직접 진입 시 중앙 채팅 영역과 메시지 입력 영역 생성
- `pong`, 치명 오류, WebProcess 사망 없음

최근 입력 정책은 스크롤을 빠르게 시작하기 위해 손가락 이동이 2px를 넘으면 즉시 scroll gesture로 분류했다. Q20 터치 패널의 실제 탭에는 수 px의 흔들림이 섞일 수 있어, Telegram의 촘촘한 채팅 행 탭이 클릭 대신 짧은 스크롤로 끝날 가능성이 있었다.

## 3. Build 125 변경

### 3.1 YouTube 모바일 목록 모드

- 명시적으로 입력한 YouTube URL을 `m.youtube.com`으로 정규화
- `persist_app=1`, `app=m`을 붙여 데스크톱 셸 재선택 방지
- navigation policy에서는 **루트 페이지의 데스크톱 전환만** 다시 모바일로 전환
- subframe이나 일반 동영상/검색 경로를 최상위 페이지로 승격하지 않음
- 즉시 롤백 설정: `youtube-mobile-mode=off`

YouTube 호스트에서만 다음 최소 호환 표면을 제공한다.

- 빠진 `HTMLVideoElement` / `HTMLMediaElement` 이름을 unsupported sentinel constructor로 제공
- 빠진 `Audio`를 inert audio element factory로 제공
- `canPlayType()`은 빈 문자열
- `load()` / `pause()`는 no-op
- `play()`는 완료 Promise만 반환

이 패치는 **목록·검색 UI 초기화용**이다. 실제 오디오·동영상 재생 지원을 가장하지 않으며 재생 기능을 활성화하지 않는다.

### 3.2 Telegram 탭 허용폭 분리

- scroll start slop: 기존 **2px 유지**
- 짧은 탭 시간: 기존 **700ms 유지**
- release click forgiveness: 총 이동량 **8px 이하**
- 8px 이하의 짧은 움직임이면 speculative smooth-scroll을 관성 없이 종료하고 원래 누른 좌표에 click 전달
- 8px를 넘긴 gesture는 기존 scroll/kinetic 경로 유지

따라서 과거의 “8px를 움직이기 전까지 스크롤이 시작되지 않는 dead zone”을 복원하지 않았다.

### 3.3 시험 도구 보완

- 사이트 자동 시험의 기본 대상 앱을 Release에서 Debug로 변경
- BB10 페이지 문자열의 잘못된 replacement character 때문에 Windows PowerShell 5.1 JSON 변환이 실패해도, Telegram 채팅 목록의 핵심 scalar 값을 정확히 복구
- 정상 채팅 목록을 실패로 오판하던 시험 도구 문제를 제거

## 4. 빌드·감사·설치

앱 커밋:

- `e8671e1` — `Fix YouTube list bootstrap and touch tap tolerance`

공통 입력:

- engine artifact: `bb10browser-2444-artifacts-input-gate-v20-r1`
- dependencies: `bb10browser-2444-deps-input-gate-v20-r1`
- engine SHA-256: `dc72162bec55c8cae3afdc849231125cc8c5dd21ea3ca4e162ad31d106ceca83`
- settings SHA-256: `a98833efe921a5e6b9aff52351ba36d0229c9f83c7df6c9c5277cb60ed3d6f97`
- BuildId: Debug/Release 모두 125

| Flavor | BAR | SHA-256 | entry SHA-256 | 감사 |
|---|---|---|---|---|
| Debug | `BB10Browser44-WPE2444-B125-SiteCompatR1-Debug-Rooted.bar` | `7d0b730373cec4fa9f2d8d28b2fdbc44f76cedd3bc197a90cad7891682221e64` | `f17eaa1cf2b0c84149768cea0c76d3c251b88db45903bce3dee28a038e839b27` | ELF 62, NEEDED 314, missing 0 |
| Release | `BB10Browser44-WPE2444-B125-SiteCompatR1-Release-Rooted.bar` | `2e6607143ca81862076b3756b4e6a498fef6ec7f80c80481c3c3cc203cc1a8b1` | `fbee332a64d88f375c9c75f732b4344580a55aac70dff27cc45fed2d66cb48dd` | ELF 62, NEEDED 314, missing 0 |

rooted USB `169.254.0.1` 설치:

- Debug: `progress::100`, `result::success`, `1.0.0.125`
- Release: `progress::100`, `result::success`, `1.0.0.125`
- Development Mode 설치 사용 안 함

## 5. 실기기 자동 검증

### 5.1 YouTube 공개 검색 결과

URL:

- `https://m.youtube.com/results?search_query=blackberry&persist_app=1&app=m`

Windows 증거:

- `C:\bb10dev\BB10Browser44\.device\site-tests\20260723-200031-5c7edd98-youtube-search-debug-b125`

75초 결과:

- navigation commit: 성공
- load finished: 성공
- 앱·WebProcess·NetworkProcess: 모두 생존
- DOM 크기: 731,725 bytes
- `/watch?v=` 링크: 33개
- video renderer 표식: 75개
- 이미지: 64개
- `Can't find variable: Audio`: 0건
- `Can't find variable: HTMLVideoElement`: 0건
- 치명 오류: 0건

따라서 “앱은 살아 있지만 목록이 비어 있는 상태”가 아니라 실제 검색 목록 DOM이 만들어진 것을 확인했다.

### 5.2 Telegram 채팅 목록

URL:

- `https://web.telegram.org/k/?noWorker=1`

Windows 증거:

- `C:\bb10dev\BB10Browser44\.device\site-tests\20260723-200308-823b33e0-telegram-current-debug-b125`

75초 결과:

- navigation commit / load finished: 성공
- `pageChatsDisplay=flex`
- `pageChatsVisible=true`
- auth 화면 비노출
- localStorage / IndexedDB / WebCrypto: 정상
- 앱·WebProcess·NetworkProcess: 모두 생존
- 치명 오류: 0건

### 5.3 Telegram 기존 대화방 직접 진입

Windows 증거:

- `C:\bb10dev\BB10Browser44\.device\site-tests\20260723-200524-5fd8e799-telegram-direct-chat-debug-b125`

60초 결과:

- 중앙 채팅 컬럼 표식: 1개
- 메시지 bubble 표식: 23개
- 메시지 입력 관련 표식: 5개
- `pong`: 0건
- 치명 오류: 0건
- 앱·WebProcess·NetworkProcess: 모두 생존

### 5.4 Release smoke

- Release를 진단 비활성 상태로 실행
- 25초 후 앱 프로세스 생존 확인
- 기기 평상시 설정에서 `app-diagnostics=off`, `webassembly=off` 확인

각 사이트 시험 뒤 제품 설정 파일은 시험 전 파일과 byte-identical하게 복원됐다. 자동 시험이 남긴 임시 URL·진단 설정은 없다.

## 6. 변경하지 않은 정책

- Telegram: `noWorker=1` / 현재 main-realm 호환 경로 유지
- Worker 엔진 작업: 보류 유지
- WebAssembly: runtime OFF 유지
- 실제 미디어 재생: OFF 유지
- 기존 Input Gate V20 엔진 및 스크롤/타일 정책 유지
- RAM/JSC/GPU 예산 변경 없음

BAR provenance의 `require_worker_runtime_r2=true`와 `require_webassembly=true`는 재사용 엔진에 해당 capability binary가 들어 있는지 감사하는 빌드 입력 조건이다. 이번 패치가 runtime에서 Worker 또는 Wasm을 켰다는 뜻이 아니다.

## 7. 남은 물리 확인

자동화로 확인할 수 없는 마지막 항목은 실제 손가락으로 Telegram 채팅 행을 누르는 체감이다.

1. 채팅 목록에서 평범하게 한 번 탭했을 때 바로 대화방으로 들어가는지
2. 2px를 넘긴 세로 drag는 여전히 즉시 스크롤되는지
3. 8px를 넘긴 짧은 scroll이 click으로 오인되지 않는지

엔진·세션·DOM 대화방 진입은 이미 통과했으므로, 위 시험이 실패하면 다음 조정 대상은 Worker나 WPE가 아니라 앱의 release click tolerance다.
