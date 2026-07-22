# WPE 2.44.4 Idle Compositor V15 / B124 실행 보고서

작성일: 2026-07-22  
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20

## 1. 결론

초기 V15 설계였던 `50 -> 100 -> 250 -> 500ms` 재시도 백오프는 근본 해결이 아니었다. 미완료 타일을 덜 자주 확인할 뿐, 진전이 없어도 재시도를 계속한다는 지적이 맞다.

최종 V15에서는 이 백오프 설계를 폐기하고 다음과 같이 변경했다.

- CPU painting이 끝나지 않은 타일을 compositor가 매 프레임 다시 확인하지 않는다.
- `PaintingThread -> Nicosia Buffer -> SceneIntegration -> CompositingCoordinator -> ThreadedCompositor` 완료 이벤트로만 다음 compositor pass를 요청한다.
- 완료 이벤트 유실에 대비한 watchdog은 1,000ms 뒤 한 번만 실행한다.
- 같은 정체 queue에는 watchdog을 다시 무한 재무장하지 않는다.
- 실제 upload 진전 또는 queue 해소 뒤에만 다음 정체 건에서 watchdog 사용 권한을 복원한다.

따라서 **미완료 타일의 매-frame busy retry는 근본 구조를 변경해 해결했다.**

다만 사이트 자체의 CSS/JS/compositor animation은 별개다. 로드 완료 후 입력이 없는 상태에서 기본 33ms, 약 30fps로 제한했지만 정당한 페이지 animation 자체를 중단하지는 않는다. 이 부분은 부하 절감 정책이며 animation wake를 완전히 제거하는 근본 정지는 아니다.

## 2. V15 구현

엔진 커밋:

- `2a6a5dd Make V15 tile wake event-driven`

앱 커밋:

- `40d8983 Package event-driven idle compositor V15`
- `e59bac9 Distinguish V15 source and staged engine hashes`

엔진 patch가 변경하는 소스는 정확히 9개다.

1. `NicosiaBuffer.h`
2. `NicosiaBuffer.cpp`
3. `NicosiaSceneIntegration.h`
4. `NicosiaPlatformLayer.h`
5. `CoordinatedGraphicsLayer.cpp`
6. `CoordinatedBackingStore.h`
7. `CoordinatedBackingStore.cpp`
8. `CoordinatedGraphicsScene.h`
9. `CoordinatedGraphicsScene.cpp`

완료 통지는 thread-safe weak pointer를 사용한다. Buffer가 Scene을 강하게 보유해 순환 참조하거나, Scene 파괴 후 painting task가 잘못된 객체를 깨우는 것을 막는다.

진단 표식:

- `pending-upload=await-completion-v2`
- `pending-upload=completion-watchdog-fired-v2`
- `idle-animation=throttled-v1`

런타임 노브:

- `idle-animation-frame-ms=33`
- `0`: V14와 같은 animation 60fps 경로
- `16..100`: 로드 완료·입력 유휴 animation 간격
- loading, 직접 터치, trackpad, native kinetic 경로는 16ms 경로를 유지한다.

## 3. 독립 빌드와 ABI 검증

V14 부모 볼륨은 변경하지 않고 V15 전용 named volume을 사용했다. bind mount는 사용하지 않았다.

- source: `bb10browser-2444-source-idle-compositor-v15-r1`
- deps: `bb10browser-2444-deps-idle-compositor-v15-r1`
- build: `bb10browser-2444-build-idle-compositor-v15-r1`
- ccache: `bb10browser-2444-ccache-idle-compositor-v15-r1`
- artifacts: `bb10browser-2444-artifacts-idle-compositor-v15-r1`
- toolchain: `bb10browser-2444-toolchain-r1`
- image ID: `sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba`

조건:

- `-j8`
- PGO 미사용
- ARM Baseline/DFG/Concurrent JIT 유지
- Brotli와 Worker Runtime R2 유지
- WebAssembly 런타임 비활성 유지

검증 결과:

- V14와 V15의 public dynamic defined symbol set 동일
- NEEDED와 SONAME 동일
- V14 원본 엔진: 62,203,116 bytes
- V15 원본 엔진: 62,207,912 bytes
- 증가량: 4,796 bytes
- V15 원본 엔진 SHA-256: `269556b805e3951583760cfb1c5e509f772556e07b3c8cba3e2a96224de0987f`
- 패키지용 strip 엔진 SHA-256: `fb25e71a30f760740545e6a591d6d21d66f1aea612108522a4695769bf84d7b8`

원본 엔진과 strip된 패키지 엔진은 파일 해시가 다른 것이 정상이다. 각 계층의 provenance를 따로 검증했다.

## 4. BAR 결과와 설치

Debug와 Release 모두 BuildId 124다. 기능 설정은 같고 진단만 Debug `debug-on`, Release `release-off`다.

### Debug

- 파일: `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B124-V15R1-Debug-Rooted.bar`
- BAR SHA-256: `b6ddc6fb0360c27f44e77ec52d44c1e1bf2d714fafb88cd88c3859be96a9296d`
- entry SHA-256: `94c9b5cbecbe9667406a73c98babaaf6f65ec450c58936dba3f21de688c73201`
- 설치 package: `com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b`

### Release

- 파일: `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B124-V15R1-Release-Rooted.bar`
- BAR SHA-256: `685f4aa951392a30bca5eab5a3f7bcbf89de213081a8adea9d8e3de8ae60e91d`
- entry SHA-256: `112838a86f4209203baed0b473c1771910bc5dfd033c8bde615aae3e7ed868c9`
- 설치 package: `com.example.BB10Browser44.testRel_10Browser44d41af1d8`

공통:

- settings SHA-256: `e456a4a3c8988a90233450a6bccb1aeae0bdc84737d2c80e46a00c2a4cec7354`
- ELF 62개, NEEDED edge 314개, 누락 0
- Development Mode 미사용
- rooted USB `root@169.254.0.1`
- 두 앱 모두 `progress::100`, `result::success`, `actual_app_version::1.0.0.124`

## 5. 실기기 자동 검증

### 5.1 정적 페이지 30초

URL: `https://example.com/`

- navigation commit 및 load-finished 성공
- app/WebProcess/NetworkProcess 생존
- EGL/GL OOM 없음
- backend frame trace: 1회
- `await-completion-v2`: 2회
- `completion-watchdog-fired-v2`: 1회
- watchdog 반복 재무장: 없음
- idle animation: 없음

정적 페이지가 30초 동안 compositor를 계속 깨우지 않았으므로 과거의 무조건적인 per-frame retry는 제거됐다고 볼 수 있다. 한 번의 watchdog은 startup 타일 완료 wake가 늦거나 유실된 fallback이며, 이후 무한 반복하지 않았다.

증거 폴더:

`C:\bb10dev\BB10Browser44\.device\site-tests\20260722-224236-ae646d5f-b124-v15r1-debug-static`

### 5.2 네이버 75초

URL: `https://m.naver.com/`

성공한 두 번째 실행에서:

- navigation commit 및 load-finished 성공
- app/WebProcess/NetworkProcess 75초 뒤 생존
- DOM substantial
- EGL_BAD, GL_OUT_OF_MEMORY 없음
- `await-completion-v2`: 56회
- `completion-watchdog-fired-v2`: 0회
- idle animation throttle 표식: 17회
- 마지막 backend trace: frame 2070 / 74,276ms, 평균 약 27.9fps

네이버의 56개 타일 대기 건은 완료 이벤트가 다음 pass를 깨웠고 1초 watchdog까지 간 건이 하나도 없었다. 즉 56이라는 숫자는 매-frame 재시도 횟수가 아니라 서로 다른 painting 대기 구간의 시작 횟수다.

페이지 animation은 계속 존재하므로 compositor가 완전히 잠들지는 않았다. 약 28fps 결과는 설정한 33ms 정책과 기타 로딩·타일 완료 wake가 합쳐진 값이다.

첫 자동 launch에서는 compositor 생성 전 `webkit_network_session_get_default()` 진입 상태로 약 60초 정체한 뒤 SIGTRAP(005)이 발생했다. 자동 재실행은 성공했다. 이 신호는 V15 tile/compositor 코드가 실행되기 전 발생했으므로 V15 타일 수정의 회귀 증거는 아니지만, 빠른 앱 재실행 시 network-session startup race로 별도 추적해야 한다.

증거 폴더:

`C:\bb10dev\BB10Browser44\.device\site-tests\20260722-224742-8119670d-b124-v15r1-debug-naver`

## 6. 정확한 판정

| 항목 | 판정 |
|---|---|
| 미완료 타일을 매 frame 재시도 | 근본 구조 수정 완료 |
| 완료 이벤트 유실 시 복구 | 1,000ms 단발 watchdog |
| 같은 정체 queue의 watchdog 무한 반복 | 차단 |
| 정적 페이지 유휴 compositor spin | 실기기 30초 시험에서 재현되지 않음 |
| 사이트 자체 animation wake | 제거하지 않음, 기본 약 30fps로 제한 |
| 터치·trackpad·kinetic 60fps 체감 | 사용자 실조작 최종 확인 필요 |
| 빠른 재실행 network-session SIGTRAP | 별도 미해결 항목 |

## 7. 롤백

문제가 생기면 V14 엔진 artifact로 앱만 다시 패키징할 수 있다.

- `bb10browser-2444-artifacts-kinetic-recovery-v14-r1`
- `bb10browser-2444-deps-kinetic-recovery-v14-r1`

V15 named volume과 BAR는 독립되어 있으므로 V14 source/artifact를 복원하거나 덮어쓸 필요가 없다.
