# WPE 2.44.4 Slack 로그인 후 호환성 보고서

최종 갱신: 2026-07-24  
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20  
최종 제품 빌드: B128 R3

## 1. 결론

Slack 로그인 코드 입력 뒤 `For some reason, Slack couldn't load`로
돌아가던 직접 원인은 앱·WebProcess 크래시나 메모리 부족이 아니었다.

Slack Gantry client는 Q20에서 약 100초 이상 걸려 mount됐다. 그보다 먼저
Slack의 CDN watchdog이 자산 로딩 실패를 선언하고 다음 URL로 강제
재부팅을 예약했다.

```text
&cdn_fallback=1&force_cold_boot=1
```

실제 클라이언트 화면과 제목은 그 직후 만들어졌지만, 예약된 재부팅이
사용 가능한 화면을 다시 없애고 같은 부팅을 반복했다.

B128 R3는 최초 Slack 문서가 load-finished된 뒤 5~90초 사이에 들어오는
동일 `app.slack.com`의 위 강제 재부팅만 native policy에서 무시한다.
일반 링크, 로그인 이동, 최초 Slack 이동 및 다른 사이트에는 적용하지
않는다.

최종 자동 검증은 성공했다.

```text
success=true
fatal_marker=false
committed=true
load_finished=true
dom_probe_count=2
dom_substantial=true
app_process_alive=true
web_process_alive=true
network_process_alive=true
```

## 2. 확인된 기존 실패 흐름

B128 R1 Debug probe에서 다음 순서를 확인했다.

1. `app.slack.com/client/...` commit
2. Slack의 Gantry/Client Boot 스크립트 로드
3. 약 102~115초에 Slack 자체 watchdog 경고
4. Service Worker cache 제거 시도
5. 클라이언트 DOM과 `Setup Team Name ... - Slack` 제목 생성
6. 이미 예약된 `cdn_fallback=1&force_cold_boot=1` 재부팅 실행
7. 대체 CDN에서 같은 부팅 반복

핵심 콘솔 증거:

```text
[WD] The following assets had issues loading:
: Failed to load from CDN
[WD] [RELOAD] Removed all Service Worker caches
TRACER (...) (boot:time_to_mount_client) was forced closed
```

첫 CDN에서 확인한 주요 자산:

```text
gantry-v2-shared
gantry-v2-vendors
client-boot
gantry-v2-async-gantry-v2-shared-boot-async
gantry-v2-async-client-boot-render
gantry-v2-async-client-channel-list-view
```

앱과 두 자식 프로세스는 이 구간에서 계속 살아 있었고, 여유 RAM도
메모리 보호 한계보다 충분했다. 따라서 이 증상은 GL 크래시나 OOM이
아니다.

## 3. WebAssembly A/B

WebAssembly OFF 기준에서는 Worker, IndexedDB, WebCrypto, fetch,
WebSocket capability가 동작했다.

WebAssembly ON은 정확한 Slack URL에서 두 번 같은 WebProcess
`SIGSEGV`를 재현했다.

```text
BB10_WPE2444_QNX_WORKER_LOAD_R2 stage=scope-start-requested
Process ... WPEWebProcess.bin terminated SIGSEGV
libWPEWebKit-2.0.so.1@jsc_weak_value_get_value+0x4c829d
```

따라서 WebAssembly는 Slack 해결책에서 제외하고 제품 기본값 `off`를
유지했다.

## 4. B128 변경

### R1 진단

- Slack 상위 문서에 한정된 Debug probe 추가
- console error/warn의 개인정보 제거 요약
- 실패한 script/link element
- 느린 Gantry resource timing
- script host/path
- Slack root build/CDN 상태
- 비밀번호, 이메일, 토큰, 요청·응답 본문은 수집하지 않음
- `slack-captcha-probe=on` 시험에서만 활성

### R2

클라이언트 제목 변경을 fallback 차단 조건으로 사용했다. 정책 callback이
제목 변경보다 238ms 먼저 들어와 발동하지 않았으므로 불합격 처리했다.
BuildId는 올리지 않았다.

### R3

다음 조건을 모두 만족할 때만 fallback navigation을 차단한다.

- 대상 host가 정확히 `app.slack.com`
- 현재 commit도 `app.slack.com`
- 대상 query에 `cdn_fallback=` 존재
- 대상 query에 `force_cold_boot=1` 존재
- 이전 문서의 load-finished가 존재
- load-finished 후 5~90초
- 현재 문서가 새 로딩 중이 아님

설정 노브:

```text
slack-cdn-fallback=block-after-load-finished
```

즉시 원복:

```text
slack-cdn-fallback=allow
```

## 5. 최종 실기기 검증

최종 시험:

```text
C:\bb10dev\BB10Browser44\.device\site-tests\
20260724-215819-87209616-b128r3-slack-clean-final
```

차단 증거:

```text
GATE5_SLACK_CDN_WATCHDOG blocked=1
policy=after-load-finished
since_finish_ms=19484
```

마지막 probe:

```text
age_ms=215530
ready=complete
loadFailure=false
bodyTextLength=225
title=Setup Team Name - ... - Slack
cdn=https://a.slack-edge.com/bv1-13-br/
```

fallback URL은 commit되지 않았고, 210초 뒤에도 앱·WebProcess·
NetworkProcess가 모두 살아 있었다.

이 검증은 로그인 후 Slack client/setup 화면이 오류 페이지로 되돌아가지
않는 것까지 증명한다. 실제 특정 채널 열기, 메시지 입력·전송은 사용자
조작 검증이 별도로 필요하다.

## 6. 빌드·설치

두 flavor는 같은 BuildId와 기능 설정을 사용한다. Debug만 진단 기능이
활성화되고 Release는 진단이 컴파일 단계에서 비활성화된다.

```text
BuildId=128
ENGINE_SHA256=34440E489DEECB1FDF670CFB84CA634229CA6B6C79B53683ECCBED08402F584F
SETTINGS_SHA256=2B81C74EC56F4D744FBB0DD86CE9BB6FFC216694E3E370A9D7F08BFB946C0BA4
```

| Flavor | BAR | SHA-256 |
|---|---|---|
| Debug | `BB10Browser44-WPE2444-B128-SlackCdnWatchdogR3-Debug-Rooted.bar` | `87E7616E91277488DF860973199CBCA1055B3F38C2A522F22AC17941A0754626` |
| Release | `BB10Browser44-WPE2444-B128-SlackCdnWatchdogR3-Release-Rooted.bar` | `8A70476E3DDBBD372BC46D254EB6760F921766CC2A4FD6298B2FBBA4B4BA662F` |

두 BAR 모두:

```text
AUDIT_OK elf_files=62 needed_edges=314 missing=0
```

rooted USB `169.254.0.1` 설치:

```text
Debug   1.0.0.128 progress::100 result::success
Release 1.0.0.128 progress::100 result::success
```

빌드는 기존 검증 WPE/JSC와 dependency named volume을 읽기 전용으로
재사용한 app-only 빌드다. Docker bind mount는 사용하지 않았다.

## 7. 한계와 유지보수

Slack의 2026-07 공식 최소 브라우저는 Safari 26 이상이다. WPE 2.44.4는
그 요구 수준보다 오래된 엔진이므로 UA를 통과시켜도 향후 Slack bundle
변경으로 다른 API·문법 문제가 생길 수 있다.

또한 R3는 Q20에서 관찰된 느린 mount를 실제 CDN 장애로 오판하는
watchdog을 우회한다. 진짜 Slack CDN 장애가 발생했을 때는 자동 대체 CDN
전환도 차단될 수 있다. 이때 `slack-cdn-fallback=allow`로 되돌리거나
일반 새로고침을 사용한다.

현재 판정:

- 로그인/CAPTCHA: 기존 B127에서 검증
- 로그인 후 오류 페이지 재부팅 루프: B128 R3에서 해결
- client/setup DOM 유지: 자동 검증 완료
- 특정 채널과 메시지 송수신: 사용자 조작 검증 필요
- WebAssembly: 안전상 OFF 유지

