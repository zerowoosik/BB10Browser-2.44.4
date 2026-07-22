# WPE 2.44.4 B124 V14 kinetic recovery 실행 보고서

작성일: 2026-07-22  
대상: BB10Browser44 Debug/Release, WPE WebKit 2.44.4, BlackBerry Q20

## 1. 결론

V13에서 관찰된 완전 멈춤은 OOM이나 GL 크래시가 아니라 WebCore의 native kinetic 상태가 종료되지 않고 남은 경우와 일치했다. 앱, NetworkProcess, WebProcess는 살아 있었고 여유 RAM도 있었지만, 마지막 엔진 로그가 `native-kinetic-state active=1`에서 끝난 뒤 스크롤 상태가 더 진행되지 않았다.

V14는 정상 관성 스크롤의 단일 소유자를 WebCore로 유지하면서 다음 세 안전장치를 추가한다.

1. native kinetic 애니메이션 최대 지속 시간: 기본 4,000ms
2. kinetic 진행 신호가 끊겼을 때 소비자가 상태를 무시하는 stale lease: 기본 5,000ms
3. QNX foreground 복귀 순간 display ID가 일시적으로 어긋나도 진행 중인 스크롤 애니메이션의 display refresh를 전달하는 복구 경로

정상 Q20 관성 곡선은 약 2.6초 안에 종료되므로 4초/5초 안전장치는 정상 제스처를 자르지 않고, 종료 callback이 유실된 비정상 상태만 유계화한다.

V14R2 Debug/Release는 BuildId 124로 빌드·감사·설치됐다. 자동 페이지 로드와 8초 background/foreground 시험은 통과했다. 단, 사용자가 없는 동안 물리 터치·트랙패드 관성 제스처 자체는 만들 수 없었으므로 실제 `active=1 -> active=0` 전환과 원래 멈춤 재현의 최종 부정 시험은 사용자가 돌아온 뒤 필요하다.

## 2. V14 엔진 변경

엔진 저장소:

- Mac: `/Users/zerowoo6/blackberry/dev/BB10Browser_2444`
- Windows: `C:\bb10dev\BB10Browser_2444`
- Windows HEAD: `c30770685c32402e9dbc45ebbfec74799785b883`
- 핵심 패치 커밋: `109db34810faa5154d63e24095afbf5d48fe898a`

변경 대상은 WebCore 세 파일이다.

- `ScrollingEffectsController.cpp`: 32비트 atomic 진행 시각과 5초 stale lease
- `ScrollAnimationKinetic.cpp`: 4초 hard ceiling 및 clock reversal 정지
- `ThreadedScrollingTree.cpp`: QNX active-animation display refresh 복구

런타임 노브:

- `kinetic-max-duration-ms`: 허용 범위 2,000~12,000ms, 기본 4,000ms
- `kinetic-stale-timeout-ms`: 허용 범위 2,500~15,000ms, 기본 5,000ms

빌드 조건:

- Windows Docker named volume만 사용, bind mount 없음
- `-j8`
- PGO 미사용
- V13R1 immutable parent에서 별도 V14R1 source/deps/build/ccache/artifact volume 생성
- public ABI가 V13 parent와 동일함을 `nm -D` 결과 비교로 확인

엔진 결과:

- unstripped engine SHA-256: `eb0a512c336c09db4d4c0bc7de37b81af8821abd0ea60073bcdeb091e04fb3bc`
- BAR에 들어간 stripped engine SHA-256: `669c982a02a633fc06af486cb2bf06f8cafee132fbd17a113d1dd95a1035d8ca`
- 빌드 로그: `C:\bb10dev\BB10Browser_2444\logs\wpe2444-kinetic-recovery-v14-r1-20260722-104652Z.log`

## 3. V14R2 앱 교정

앱 소스 커밋: `18b9a7d5f4cda276edea987bc1455a11381be4be`

V14R1 설치 직후 로그 점검에서 두 포장 문제가 발견됐다.

1. 실행 로그의 `APP_VERSION`이 여전히 V13 문자열이었다.
2. 패키지 기본 설정 경로가 `data/settings.conf`여서 BB10 앱 샌드박스의 실제 패키지 경로를 찾지 못했다. 그 결과 새 kinetic 값이 빈 문자열로 전달됐다. 엔진은 잘못된 값을 자체 기본값 4,000/5,000ms로 되돌려 안전장치는 작동했지만, 노브 조절과 출처 검증은 불가능했다.

V14R2에서 다음과 같이 교정했다.

- 앱 버전: `b124-scroll-priority-v14-r2`
- 패키지 설정 경로: `app/native/data/settings.conf`
- 정상 제품 시작은 계속 native home으로 고정
- 원격 시험에서만 `test-auto-start-url=on`을 임시 적용해 물리 터치 없이 시작 URL로 진입
- 제품 기본값은 `test-auto-start-url=off`
- 시험 종료 후 shared `settings.conf`를 byte-identical하게 복구

실기기 정상 시작 로그:

```text
GATE14_KINETIC_RECOVERY max_duration_ms=4000 stale_timeout_ms=5000 sources=app/native/data/settings.conf,app/native/data/settings.conf
GATE5_TEST_AUTOSTART source=app/native/data/settings.conf enabled=0
GATE5_NATIVE_HOME visible=1 ... layout=2x4 search=google
```

## 4. BAR 산출물과 설치

공통:

- BuildId: 124
- settings SHA-256: `2877ea5407e422aca13a622c62f2368fcf0fbead63a6474adc5340d9d2e4bb8d`
- engine SHA-256: `669c982a02a633fc06af486cb2bf06f8cafee132fbd17a113d1dd95a1035d8ca`
- Brotli: required
- Worker runtime R2: required
- Scroll V12, QNX QoS V13, kinetic recovery V14: required
- ELF 감사: 62개 파일, NEEDED edge 314개, 누락 0

Debug:

- 파일: `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B124-V14R2-Debug-Rooted.bar`
- BAR SHA-256: `5ed00f05165371a994ac11a12fcffd42c9ea418b0bb3aed9b86f20d96ae09180`
- entry SHA-256: `aa431b1d2c6e9feea8dd9b56b7bf217589d2ba84ce19414b01b4f8230fd61f31`
- 진단 프로필: `debug-on`
- 설치 package: `com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b`

Release:

- 파일: `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B124-V14R2-Release-Rooted.bar`
- BAR SHA-256: `28bd0ed23e2e85eb817a09aef14932bcbaf23a5d1e57d913b0060082e32546a2`
- entry SHA-256: `d706f1a31648ab962451de66ce0c930bcef4bcf4ea4cd54407cb0ec963c94208`
- 진단 프로필: `release-off`
- 설치 package: `com.example.BB10Browser44.testRel_10Browser44d41af1d8`

두 패키지 모두 rooted USB `root@169.254.0.1`에서 `progress::100`, `result::success`, `actual_app_version::1.0.0.124`를 확인했다. Development Mode 설치는 사용하지 않았다.

## 5. 자동 네이버 시험

증거 폴더:

`C:\bb10dev\BB10Browser44\.device\site-tests\20260722-201841-944a527b-b124-v14r2-debug-naver`

결과:

- Navigator launch 감지: 3.996초
- navigation commit: 시작 후 560ms
- FCP: 6,853ms
- DOMContentLoaded: 17,944ms
- loadEvent: 26,342ms
- navigation load-finished: 26,345ms
- 75초 뒤 app/NetworkProcess/WebProcess 모두 생존
- DOM substantial: true
- fatal marker: false
- 여유 RAM: 로드 초반 약 1,012MB, 관찰 종료 부근 약 829MB
- mem guard 300MB 미도달

시험 전후 shared settings SHA-256는 모두 다음 값으로 동일하다.

`85a2c10af4628e9e2a94635afbf181b6b8dd3bdb7c6713fc7d9433ea092b9b04`

Release에서도 75초 뒤 세 프로세스 생존과 fatal marker 부재를 확인했다. 다만 Release는 설계대로 모든 진단이 compile-time off라 URL commit/load 표식 파일이 비어 있었고, 기존 상세 판정기는 `committed=false`로 종료했다. 이는 Release 런타임 사망이 아니라 상세 계측을 Debug에만 두기로 한 정책의 결과다.

## 6. background/foreground 시험

증거 폴더:

`C:\bb10dev\BB10Browser44\.device\site-tests\20260722-202252-ebab90c0-b124-v14r2-debug-lifecycle`

절차:

1. Debug가 네이버를 완전히 로드할 때까지 대기
2. stock browser를 전면으로 호출
3. 8초 뒤 Debug를 다시 전면 호출
4. 총 120초 동안 프로세스와 로그 관찰

확인 결과:

- background 이벤트에서 visible/focused activity 제거
- 약 8.6초 뒤 foreground 이벤트 수신
- 즉시 16ms pacing 복원
- foreground window/activity restore pass 1, 2 완료
- 이후 app/NetworkProcess/WebProcess 모두 생존
- load-finished 및 substantial DOM 유지
- crash, assertion, SIGSEGV/SIGBUS/SIGABRT, EGL_BAD_ALLOC, WebProcess termination 표식 없음
- 시험 전후 shared settings 해시 동일

물리 제스처가 없었으므로 watchdog/lease/display-refresh 복구 로그가 실제로 발동하지 않은 것은 정상이다. 이 시험은 복구 코드가 비활성 상태에서 정상 수명주기를 방해하지 않는다는 증거다.

## 7. 현재 기기 상태

- Debug와 Release V14R2 B124 설치 완료
- 현재 Debug가 정상 native home에서 실행 중
- `test-auto-start-url` shared override 없음; 패키지 기본값 `off` 적용
- native home 상태라 WebProcess는 아직 만들지 않고 app + NetworkProcess만 유지
- 화면은 켜져 있었고 `CurrentBrightness=26.578`
- 이번 빌드 이름의 잔여 Docker container 없음
- V14 엔진과 V14R2 runtime named volume은 재현성을 위해 보존

## 8. 남은 최종 실기기 검증

사용자가 돌아온 뒤 다음 한 번의 실제 조작 검증이 필요하다.

1. Debug에서 네이버 진입
2. 로딩 중 세로 터치 스크롤 여러 번
3. 빠른 flick로 관성 스크롤 발생
4. 관성 중 홈/앱 전환 후 복귀
5. 트랙패드 상하 burst 반복
6. 약 10초 대기 후 다시 스크롤

합격 기준:

- 스크롤/페이지가 완전히 멈추지 않음
- 정상 kinetic은 대략 2.6초 안에 끝남
- callback 유실이 생겨도 4초 hard stop 또는 5초 stale lease 뒤 renderer가 정상 경로로 복귀
- 검은 화면, 타일 확대/늘어짐, WebProcess 종료, EGL_BAD_ALLOC 없음

이 물리 검증 전까지의 판정은 “정적·빌드·자동 페이지·수명주기 검증 통과, 원래 제스처 멈춤의 최종 실기기 확인 대기”이다.
