# WPE 2.44.4 Slack CAPTCHA 호환성 검증 보고서

최종 갱신: 2026-07-24  
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20

## 1. 현재 판정

Slack 가입 과정에서 사용하는 Google Enterprise reCAPTCHA는 이 포트에서
단순히 “지원되지 않는 브라우저”로 차단된 상태가 아니다.

2026-07-19 실기기 로그로 다음 항목은 실제 동작이 확인됐다.

- Slack `signup.checkEmail` 및 `auth.captcha` API 응답
- reCAPTCHA anchor 및 bframe 로드
- 전용 Worker 생성과 첫 응답
- Worker 안의 WebCrypto `digest`
- IndexedDB
- `MessageChannel` / transferable `MessagePort`
- `BigInt`, `TextEncoder`, `TextDecoder`, `URLSearchParams`
- `AbortController`, `fetch`, XHR

실패 원인은 API 부재나 Worker 크래시가 아니라 **느린 ARM32 기동 중
reCAPTCHA 내부 MessagePort가 도착하기 전에 15초 handshake timer가
종료된 것**으로 확인됐다.

기록된 핵심 시점은 다음과 같다.

| 항목 | reCAPTCHA frame 생성 후 시점 |
|---|---:|
| `reCAPTCHA Timeout` rejection | 25.984초 |
| 실제 transferred port 도착 | 36.933초 |

따라서 현재 제품 코드는 해당 timeout callback 하나만 60초로 늘린다.
토큰을 만들거나 응답을 위조하지 않으며 CAPTCHA 검증 자체는 Google에
그대로 맡긴다.

2026-07-24 현재 B127 R3 설치본에서 실제 사용자가 CAPTCHA를 조작한
실기기 시험도 통과했다.

| 최종 R3 판정 항목 | 결과 |
|---|---:|
| 정확한 handshake timer 연장 | `15000 -> 60000ms` |
| 실제 transferred `MessagePort` 도착 | 37.759초 |
| `reCAPTCHA Timeout` rejection | 없음 |
| 실제 CAPTCHA response | 생성됨, 2,276자 |
| 앱/WebProcess/NetworkProcess | 모두 생존 |
| 최종 site-test 판정 | `success=true` |

첫 challenge는 사용자의 조작이 늦어 만료됐지만, 같은 세션에서 다시
시도한 challenge는 `replaceimage`, `userverify` 응답을 거쳐 실제
CAPTCHA response를 생성했다. 따라서 현재 결론은 **원인 확인, 수정,
실기기 검증 모두 완료**다.

## 2. 복구한 증거

원본 실기기 RAM 로그:

```text
/dev/shmem/bb10browser44-slack-captcha.log
```

Windows에 복구한 사본:

```text
C:\bb10dev\BB10Browser44\.device\recovered\slack-captcha-20260721.log
```

SHA-256:

```text
D52A983D3CE7CECC822D9039F4D306F8C7D0683EF3B7ECC63B4CD325819ADBB8
```

이 B117 로그는 CAPTCHA 실행 전 상태라 frame/message가 0개였고,
직접적인 원인 판정에는 사용하지 않았다.

실제 원인을 보여 준 Windows 캡처:

```text
C:\bb10dev\BB10Browser44\.device\slack-live-20260719-095349
C:\bb10dev\BB10Browser44\.device\slack-live-20260719-095849
C:\bb10dev\BB10Browser44\.device\slack-live-20260719-101709
C:\bb10dev\BB10Browser44\.device\slack-live-20260719-102324
C:\bb10dev\BB10Browser44\.device\slack-live-20260719-102853
C:\bb10dev\BB10Browser44\.device\slack-live-20260719-103813
```

가장 늦은 `103813` 캡처에서 확인된 실패:

```text
Error|reCAPTCHA Timeout
recaptcha__ko.js:657:423
```

`/recaptcha/enterprise/pat` 요청의 HTTP 401은 선택적인
Private Access Token 경로의 정상적인 fallback이며 현재 원인이 아니다.

## 3. 현재 B127 R3 패치

제품 패치 커밋:

```text
26a14f6 Fix Telegram worker default and Slack handshake
f98ab4f Narrow reCAPTCHA handshake timer match
```

현재 B127 R3 Debug/Release BAR는 두 커밋을 포함한다.

기본 설정:

```text
recaptcha-handshake-timeout-ms=60000
recaptcha-math-compat=off
recaptcha-worker-mode=native
slack-ua=supported-safari
slack-captcha-probe=off
```

동작 범위:

- 모든 frame의 document-start에 wrapper를 준비한다. reCAPTCHA frame이
  처음에는 `about:blank`로 시작한 뒤 Google URL로 바뀌는 경우를
  놓치지 않기 위해서다.
- 실제 timer를 예약할 때 Google 또는 `recaptcha.net`의
  `/recaptcha/` 문서인지 다시 검사한다.
- callback 함수 소스에 `reCAPTCHA Timeout`이 직접 들어간 경우, 또는
  지연값이 정확히 15,000ms이고 stack이
  `recaptcha__*.js:657`을 가리키는 경우만 60초로 변경한다.
- Slack 최상위 페이지와 무관한 15초 timer는 변경하지 않는다.
- extra callback arguments와 `this` 전달을 보존한다.

캡처한 Google 스크립트에는 다음 구조가 실제 존재한다.

```text
v = v === void 0 ? 15E3 : v
setTimeout(function () {
    reject(Error("reCAPTCHA Timeout"))
}, v)
```

R2는 같은 15초 timer 여러 개를 함께 연장해 범위가 넓었으므로
폐기했다. R3는 실제 실기기 로그에서 handshake timer 하나만 연장했다.

hook 정적 시험 결과:

```json
{
  "ok": true,
  "scriptBytes": 922,
  "installedOnRecaptcha": true,
  "installedOnSlackTop": false,
  "delays": [60000, 15000, 5000],
  "preservedExtraArgs": true,
  "eventKinds": ["handshake-timeout-extended"]
}
```

즉 대상 callback만 `15000 -> 60000`으로 바뀌고, 같은 15초의 무관한
timer와 5초 timer는 그대로다.

## 4. 하지 말아야 할 우회

현재 증거로 다음 변경은 정당화되지 않는다.

- reCAPTCHA Worker 전체 비활성화
- Slack 최상위 페이지의 Worker 비활성화
- `Math.max` JavaScript 대체 재활성화
- CAPTCHA 응답 또는 토큰 생성·주입
- PAT 401을 강제로 성공 처리
- 모든 15초 timer를 일괄 연장

현재 엔진에는 QNX ARM32 `Math.log2`/storage capacity 수정과 Worker
Runtime R2가 이미 포함돼 있다. 과거의 광범위한 JavaScript 우회는
기본 OFF 상태를 유지한다.

## 5. 시험 도구 보완

2026-07-24에 다음 테스트 도구 보완을 추가했다.

```text
702a3bf Capture Slack CAPTCHA site-test diagnostics
238d4be Align CAPTCHA timeout test range
7a59d14 Keep Slack CAPTCHA site tests interactive
41d7e36 Preserve successful Slack CAPTCHA session
```

`Run-WPE2444SiteTest.ps1`은 이제:

- 시험 시작 전에 오래된 RAM CAPTCHA 로그를 제거
- CAPTCHA 성공 직후 Slack 내부 이동이 발생해도 이전 probe 구간을
  truncate하지 않고 같은 앱 세션 안에서 이어서 보존
- `-SlackCaptchaProbe` 시험 뒤 로그를 결과 폴더의
  `slack-captcha.log`로 자동 회수
- `-RecaptchaHandshakeTimeoutMs`로 30,000~120,000ms 값을
  시험별로 지정
- `-RequireCaptchaResponse`로 실제 CAPTCHA response가 없는 실행을
  실패 처리
- handshake 연장, 실제 MessagePort, timeout rejection, response 길이를
  결과 JSON에 자동 기록
- 결과 JSON에 지정 timeout을 기록
- `-WaitForCaptchaResponse` 사용 시 한 개의 persistent device SSH
  연결로 실제 response 생성까지 대기
- 성공 시 기다린 시간과 `wait_outcome=captcha-response`를 기록
- 시험 전 설정을 byte-identical하게 복원
- response 성공 뒤에는 실행 중인 Slack 세션을 종료하지 않고 유지

마지막 항목은 최초 성공 시험 직후 정리 루틴이 앱을 종료·재실행해
사용자가 보고 있던 성공 화면을 닫은 workflow 오류를 수정한 것이다.
디스크의 제품 설정은 원복하되, 현재 프로세스와 성공 세션은 유지한다.
다음 자연스러운 앱 실행부터 원복된 제품 설정을 읽는다.

이 도구 수정은 BAR 재빌드가 필요하지 않다.

## 6. 최종 실기기 판정

현재 Debug B127 R3을 다음 조건으로 실행했다.

```powershell
Set-Location C:\bb10dev\BB10Browser44
.\tools\windows\Run-WPE2444SiteTest.ps1 `
  -Name b127-slack-handshake-r3-persistent `
  -StartUrl https://slack.com/get-started `
  -ExpectedHost slack.com `
  -Mode compat-js `
  -Ua safari `
  -RecaptchaMathCompat off `
  -RecaptchaWorkerMode native `
  -RecaptchaHandshakeTimeoutMs 60000 `
  -SlackCaptchaProbe `
  -RequireCaptchaResponse `
  -WaitForCaptchaResponse `
  -DomProbe on `
  -CapabilityProbe off `
  -TelegramWorkerStorageProbe off `
  -WaitSeconds 900
```

결과 보존 경로:

```text
C:\bb10dev\BB10Browser44\.device\site-tests\20260724-194945-e27cb499-b127-slack-handshake-r3-persistent
```

핵심 결과:

```text
captcha_handshake_extended=true
captcha_message_port_received=true
captcha_timeout_rejected=false
captcha_response_present=true
captcha_response_length=2276
captcha_clean_handshake=true
captcha_evidence_satisfied=true
wait_outcome=captcha-response
waited_seconds_actual=875.229
app_process_alive=true
web_process_alive=true
network_process_alive=true
fatal_marker=false
success=true
```

테스트 도구 최종 출력:

```text
WPE2444_SITE_TEST_OK name=b127-slack-handshake-r3-persistent
```

## 7. 남은 제한

다음 항목은 현재 수정의 제한이다.

- CAPTCHA 이미지 선택은 사용자 상호작용이 필요하다.
- 첫 challenge를 오래 방치하면 Google 측에서 만료시킬 수 있으며,
  같은 세션에서 다시 시도해야 한다.
- Google이 난독화 스크립트 위치나 timeout 구현을 바꾸면 R3의
  stack fallback을 다시 확인해야 한다.
- `passwordLocked` 상태에서 강제 실행한 결과는 Slack 호환성 판정에
  사용하지 않는다.
- 이번 검증은 CAPTCHA response 생성과 프로세스 생존까지다. 새 Slack
  계정 생성, 이메일 확인 등 CAPTCHA 이후의 전체 가입 절차를
  자동화하거나 대신 검증한 것은 아니다.

최종 상태:

```text
원인: 느린 MessagePort handshake timeout으로 확인
현재 수정: R3 범위 축소 및 정적 검증 완료
실제 CAPTCHA response 생성: 실기기 검증 완료
프로세스 안정성: 검증 완료
```

## 8. B127 R3 빌드·설치

이 변경은 app-only 호환 및 진단 경로다. WPE/JSC와 dependency는
다시 빌드하지 않았다.

공통 입력:

```text
BuildId=127
artifact=bb10browser-2444-artifacts-qnx-short-digest-v1-r1
dependencies=bb10browser-2444-deps-qnx-short-digest-v1-r1
ENGINE_SHA256=34440E489DEECB1FDF670CFB84CA634229CA6B6C79B53683ECCBED08402F584F
SETTINGS_SHA256=0AEF2A2FD68E73DF1203FB41A1B5F79E6F0B22E44B7C031AE2B089395BA71971
```

| Flavor | BAR | BAR SHA-256 | entry SHA-256 |
|---|---|---|---|
| Debug | `BB10Browser44-WPE2444-B127-TelegramDedicated-SlackHandshakeR3-Debug-Rooted.bar` | `D89B61169E2522B6AF7491DE1ADFC581617BF90B96892E057352D4C398FB5568` | `06370AEBC95B1B5232BCBC9B03E4FA925FC88AB9E152D43B77D90CBC0BE3D2B6` |
| Release | `BB10Browser44-WPE2444-B127-TelegramDedicated-SlackHandshakeR3-Release-Rooted.bar` | `326AF62517A1A3AA3D0C2C0BFCCD0D204FB3C15072EE3A9ED82FAC4FD5D913AD` | `C5A9C3A36E7B1D5A716FED7516C3343B718F84D54A52FFABFCD0264C648AC9F4` |

두 BAR 모두:

```text
AUDIT_OK elf_files=62 needed_edges=314 missing=0
```

rooted USB 설치 결과:

```text
Debug   1.0.0.127 progress::100 result::success
Release 1.0.0.127 progress::100 result::success
Device  169.254.0.1
```

Developer Mode 설치 경로는 사용하지 않았다. 반복 수정이므로 빌드번호도
추가로 올리지 않았다.

설치 뒤 `/apps/<dname>/native/BB10Browser44`를 기기에서 다시 회수해
SHA-256을 계산했으며 Debug와 Release 모두 위 표의 entry SHA-256과
정확히 일치했다.
