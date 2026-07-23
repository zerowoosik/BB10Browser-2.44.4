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
종료된 것**으로 좁혀졌다.

기록된 핵심 시점은 다음과 같다.

| 항목 | reCAPTCHA frame 생성 후 시점 |
|---|---:|
| `reCAPTCHA Timeout` rejection | 25.984초 |
| 실제 transferred port 도착 | 36.933초 |

따라서 현재 제품 코드는 해당 timeout callback 하나만 60초로 늘린다.
토큰을 만들거나 응답을 위조하지 않으며 CAPTCHA 검증 자체는 Google에
그대로 맡긴다.

다만 과거 실기기 캡처는 이 60초 패치가 커밋되기 약 6분 전에 끝났다.
그러므로 **패치 방향은 코드와 로그로 검증됐지만, 현재 B127 설치본에서
Slack 가입 완료까지 통과했다는 실기기 증거는 아직 없다.**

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

## 3. 현재 B127 패치

패치 커밋:

```text
0a6916f fix: extend reCAPTCHA MessagePort handshake wait
```

현재 HEAD 및 B127 BAR는 이 커밋을 포함한다.

기본 설정:

```text
recaptcha-handshake-timeout-ms=60000
recaptcha-math-compat=off
recaptcha-worker-mode=native
slack-ua=supported-safari
slack-captcha-probe=off
```

동작 범위:

- Google 또는 `recaptcha.net`의 `/recaptcha/` frame에만 설치
- 문서 시작 시점에 `window.setTimeout`을 감싼다.
- 10초 이상 60초 미만 timer 중 callback 함수 소스에
  `reCAPTCHA Timeout` 문자열이 직접 들어간 경우만 60초로 변경한다.
- 나머지 timer와 Slack 최상위 페이지는 변경하지 않는다.
- extra callback arguments와 `this` 전달을 보존한다.

캡처한 Google 스크립트에는 다음 구조가 실제 존재한다.

```text
v = v === void 0 ? 15E3 : v
setTimeout(function () {
    reject(Error("reCAPTCHA Timeout"))
}, v)
```

현재 hook 정적 시험 결과:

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
- 시험 전 설정을 byte-identical하게 복원

이 도구 수정은 BAR 재빌드가 필요하지 않다.

## 6. 다음 실기기 판정 절차

기기 잠금이 풀리고 사용자가 이메일 입력 및 CAPTCHA를 조작할 수 있을 때
현재 Debug B127을 다음 조건으로 실행한다.

```powershell
Set-Location C:\bb10dev\BB10Browser44
.\tools\windows\Run-WPE2444SiteTest.ps1 `
  -Name b127-slack-captcha-handshake60 `
  -StartUrl https://slack.com/get-started `
  -ExpectedHost slack.com `
  -Mode compat-js `
  -Ua safari `
  -RecaptchaMathCompat off `
  -RecaptchaWorkerMode native `
  -RecaptchaHandshakeTimeoutMs 60000 `
  -SlackCaptchaProbe `
  -RequireCaptchaResponse `
  -DomProbe on `
  -WaitSeconds 240
```

통과 판정:

- `handshake-timeout-extended` 이벤트가
  `from=15000|to=60000`으로 기록
- timeout 전에 `ports=1` MessagePort 도착
- `frame-rejection ... reCAPTCHA Timeout` 없음
- CAPTCHA response가 생성되고 Slack이 다음 단계로 이동
- 앱, WebProcess, NetworkProcess 생존

분기:

1. 60초 안에 port가 도착하고 가입 단계가 진행되면 현재 패치를 유지한다.
2. timeout 연장 이벤트는 있으나 60초 뒤에 port가 도착하면 설정만
   90초, 필요 시 120초로 올려 재시험한다.
3. 연장 이벤트 자체가 없으면 현재 Google 스크립트에서 timer owner가
   바뀐 것이므로 그 callback을 다시 계측한다.
4. port가 제한시간 안에 도착했는데 promise가 계속 reject되면
   generic Worker 문제가 아니라 실제 reCAPTCHA multi-hop
   MessagePort protocol을 분석한다.

## 7. 남은 제한

현재 기기는 `passwordLocked` 상태에서 앱을 강제로 실행하면
`bbutil_init_egl` 이전 단계에서 막힌다. 잠긴 상태의 강제 실행 결과는
Slack 호환성 판정에 사용하지 않는다.

따라서 다음 실기기 CAPTCHA 조작 전까지 최종 상태는:

```text
원인: 느린 MessagePort handshake timeout으로 강하게 확인
현재 수정: 정적 검증 완료
실제 Slack 단계 통과: 미검증
```

## 8. B127 증거 보존 R1 빌드·설치

추가 커밋:

```text
2a50812 Preserve Slack CAPTCHA success evidence
```

이 변경은 app-only 진단 경로다. Telegram R12 호환 코드, WPE/JSC,
dependency, 제품 기능 설정은 바꾸지 않았다.

공통 입력:

```text
BuildId=127
artifact=bb10browser-2444-artifacts-input-gate-v20-r1
dependencies=bb10browser-2444-deps-input-gate-v20-r1
ENGINE_SHA256=DC72162BEC55C8CAE3AFDC849231125CC8C5DD21EA3CA4E162AD31D106CECA83
SETTINGS_SHA256=A76EF7501C53F97DF321083163E0031301AC8A07528C6834E0818A50298B4BA0
```

| Flavor | BAR | BAR SHA-256 | entry SHA-256 |
|---|---|---|---|
| Debug | `BB10Browser44-WPE2444-B127-SlackCaptchaEvidenceR1-Debug-Rooted.bar` | `68F7819980D452824C205B4BBCA1EAE510332F2CE947278A9E724BA7C1B74D81` | `49C374FDEE02C55E9EF5389DFFDCA005D2E3EA8333772C0A15B5EFFEEC89B563` |
| Release | `BB10Browser44-WPE2444-B127-SlackCaptchaEvidenceR1-Release-Rooted.bar` | `0B1E27AC5DE1E691C631505CF240069834690C066F44603AF88C801924DE5EDB` | `2D707FB1C0BD511D6399B953215015825018BF7EF0068E4F2817D1A241E672B7` |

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
