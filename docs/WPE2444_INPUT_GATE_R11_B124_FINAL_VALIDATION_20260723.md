# WPE 2.44.4 Input Gate R11 / V20 · Build 124 최종 실기기 검증

최종 갱신: 2026-07-23  
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20

## 1. 최종 판정

R11 앱과 V20 엔진 조합은 이번 범위의 핵심 회귀를 해결한 상태로 판정한다.

- 페이지 로딩 중에도 터치와 트랙패드 입력이 WebKit으로 계속 전달된다.
- 빠른 터치 및 트랙패드 입력 뒤 WebCore native kinetic이 실제로 시작하고 정상 종료된다.
- 작은 주소창은 WPE Site View의 크기를 바꾸지 않고 720×720 화면을 Y축으로만 이동한다.
- 화면을 약 10분 42초 끈 뒤 복귀해도 이전의 약 1분 정지는 재현되지 않았다.
- 앱, WebProcess, NetworkProcess가 모두 생존했고 crash, EGL allocation 오류, GL OOM은 없었다.

완전한 고정 60fps를 의미하는 판정은 아니다. WebCore가 새 scroll offset을 적용하기까지 드물게 100ms 이상 걸리는 꼬리가 남아 있다. 특히 아주 작은 트랙패드 packet은 누락되지 않지만 누적·resample되는 동안 늦게 보일 수 있다.

## 2. 구성

- BuildId: Debug/Release 모두 `124`
- 앱 실행 표식: `b124-input-gate-r11`
- 앱 기능 커밋: `bedfff1700e731abb4254be79719797b439cc249`
- rooted launch 검증 도구 커밋: `1adb2b77a57885cf60b11f860af8308d718084ec`
- 엔진 V20 커밋: `c330de16c0adac3a4294032e9a630d7c91aa9fbc`
- Debug entry SHA-256: `b2200aa1fab853fd72eb5d21fb9f117f286d281f4adf031145b9acd124292810`
- Release entry SHA-256: `5a52b97afb85e1e333321b98da0b20c49dd7325bcd16fdcd7c3496b6c82485d9`
- PGO: 사용하지 않음
- Debug/Release 기능 설정: 동일
- 상세 interaction 진단: Debug만 활성

시험을 위해 일시적으로 켠 `test-auto-start-url`은 최종적으로 `off`로 복원했다.

## 3. 일반 로드 완료 상태

보존 경로:

- Windows: `C:\bb10dev\BB10Browser44\.device\manual-tests\20260723-1826-r11-v20-live`
- Mac 분석 사본: `/private/tmp/bb10-r11-v20-live`

결과:

- touch 세션 9회
- trackpad 세션 15회
- touch input→dispatch 평균 26.8ms, 최대 60ms
- touch input→swap 평균 100.2ms, 최대 194ms
- trackpad input→dispatch 평균 5.3ms, 최대 17ms
- trackpad input→swap 평균 78.6ms, 최대 221ms
- native kinetic 입력 24회
- kinetic `active=1` 24회 / `active=0` 24회
- V20 physical-wheel refresh preemption 실제 발화
- 사용자가 터치·트랙패드 관성과 반응 개선을 체감
- 주소창 show/hide 때 화면 찌그러짐이 사라졌다고 사용자 확인

## 4. 페이지 로딩 중 실조작

보존 경로:

- Windows: `C:\bb10dev\BB10Browser44\.device\manual-tests\20260723-1837-r11-loading-physical`
- Mac 분석 사본: `/private/tmp/bb10-r11-loading-physical`

로드 구간:

- main load start: `272850169`
- commit: `272850634`
- FCP/white-cover retire: `272856085`
- white cover hide: `272856159`
- load finished: `272868722`

### 4.1 터치

- 로딩 중 gesture 12회
- input→dispatch 평균 14.4ms
- input→dispatch 최대 33ms
- 100ms 초과 main-loop gap 0회
- 관측된 input→swap 평균 72.0ms
- 관측된 input→swap 최대 131ms

### 4.2 트랙패드

- 로딩 중 완료 gesture 23회
- input→dispatch 평균 10.0ms
- input→dispatch 최대 18ms
- 100ms 초과 main-loop gap 0회
- 관측된 input→swap 평균 44.3ms
- 관측된 input→swap 최대 172ms

### 4.3 엔진 상태

- native kinetic 입력 49회
- `active=1` 49회 / `active=0` 49회
- kinetic state 누수 없음
- crash, EGL_BAD_ALLOC, OOM 없음
- 사용자가 “확실히 좀 나아진 느낌”이라고 확인

따라서 로딩 자체와 입력 전달은 더 이상 직렬로 묶여 있지 않다. 다만 일부 frame에는 131~172ms짜리 compositor 꼬리가 남으므로 모든 동작이 항상 60fps라는 의미는 아니다.

## 5. 장시간 화면 끄기 후 복귀

보존 경로:

- Windows: `C:\bb10dev\BB10Browser44\.device\manual-tests\20260723-1852-r11-idle-wake-physical`
- Mac 분석 사본: `/private/tmp/bb10-r11-idle-wake-physical`

수명주기:

- background: `273097659`
- 첫 foreground: `273739088`
- 최종 중복 foreground: `273739482`
- 최장 기록된 background: 641,808ms, 약 10분 42초
- 첫 사용자 touch down: `273742553`
- foreground 후 실제 입력까지 3,071ms이며 이 시간은 사용자가 화면을 켜고 잠금을 풀고 조작한 시간이다.

첫 touch:

- touch down→첫 move: 97ms
- 첫 move→WebKit dispatch: 8ms
- dispatch→첫 swap: 31ms
- 첫 move→첫 swap: 39ms

즉 실제 움직임이 시작된 뒤 화면 반영까지 39ms였으며, 과거의 약 1분 정지는 재현되지 않았다.

복귀 후 4회 touch:

- raw touch-down 기준 input→dispatch: 105, 8, 23, 39ms
- 첫 항목의 105ms 중 97ms는 손가락이 touch-down 뒤 실제 이동을 시작하기까지의 시간
- move→swap: 39, 16, 69, 77ms
- 100ms 초과 main-loop gap: 0회

복귀 후 trackpad 10개 packet group:

- input→dispatch 평균 5.6ms
- input→dispatch 최대 16ms
- 첫 group input→swap 61ms
- 전체 input→swap 평균 110.7ms, 최대 254ms
- 최대 241~254ms 항목은 `raw_y=1` 수준의 작은 optical packet이 120ms group/160ms capture resampler에서 누적된 구간과 겹친다.
- 입력 누락이나 앱 main-loop 정지는 아니며, 지연의 대부분은 dispatch 뒤 WebCore scroll offset 적용 전 구간이다.
- 실제 compositor frame 구간은 이후 대부분 평균 15~18ms로 진행했다.

복귀 후 native kinetic generation 117~144는 시작과 종료가 모두 짝을 이뤘다. kinetic state 누수, WebProcess 정지, crash는 없다.

## 6. 주소창 geometry

실제 주소창 이동 로그는 다음 불변조건을 유지했다.

- destination height: 항상 720
- WPE source/buffer/backend resize: 없음
- Site View 적용 시 `size_preserved=1`
- `mismatch=0`
- 변경 값: `POSITION.y=0..36`만 이동

따라서 작은 주소창이 보일 때 화면은 축소·확대되지 않는다. 720×720 Site View가 아래로 이동하고 하단은 물리 화면 경계에서 같은 양만큼 crop된다.

## 7. 남은 한계

1. 로딩 및 무거운 페이지 작업과 겹치면 scroll offset 적용에 드물게 100~172ms 꼬리가 남는다.
2. 아주 작은 trackpad packet은 이벤트가 누락되는 대신 resampler 누적 때문에 180~254ms 뒤 처음 눈에 보일 수 있다.
3. Q20에서 HTML/CSS raster와 WebCore main-thread 작업을 완전히 제거할 수 없으므로 모든 사이트에서 고정 60fps는 보장하지 않는다.
4. foreground 이벤트가 짧은 시간에 중복 전달되어 restore pass가 반복되는 로그가 있다. 이번 시험에서는 첫 입력 전에 완료됐고 정지를 만들지 않았지만, 향후 즉시-unlock 입력을 더 다듬을 때 coalescing 후보로 남긴다.

## 8. 결론

이번 목표였던 로딩 중 입력 유지, 실제 관성, 주소창 순수 이동, 장시간 화면 끄기 후 즉시 복귀는 실기기 증거로 확인됐다. 현재 남은 성능 문제는 입력 수신 실패나 1분 정지가 아니라 WebCore scroll 적용의 간헐적 tail latency와 작은 optical trackpad packet의 누적 지연이다.
