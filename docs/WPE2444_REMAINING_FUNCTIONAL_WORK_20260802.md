# WPE 2.44.4 남은 기능 작업 요약 (2026-08-02)

이 문서는 BB10Browser44에서 성능 최적화와 별도로 남아 있는 기능 작업을 짧게
정리한다. Claude가 진행 중인 코드에는 손대지 않으며, 현재 논의된 범위와 권장
순서만 기록한다.

## 1. 남은 핵심 항목

| 순서 | 항목 | 현재 상태 | 성격 |
|---:|---|---|---|
| 1 | YouTube 영상·음성 실제 재생 | 미완료 | 엔진·미디어 빌드 가능성 큼 |
| 2 | Slack 등 현대 웹앱 호환성 | Slack workspace에서 `engine stopped` 미해결 | 설정 또는 엔진/WPE 호환 작업 |
| 3 | 로딩 후 60fps에 가까운 동작 | 부분 개선, 전체 완료 아님 | 렌더링 성능 목표 |
| 4 | Q20 트랙패드 마우스 모드 | 미구현 | 앱 입력·포인터 기능 |

## 2. YouTube 실제 재생

현재 YouTube 페이지가 열리고 로딩되는 것과 영상이 재생되는 것은 별개다. 완료
기준은 다음과 같다.

- 영상과 음성이 실제로 재생됨
- pause/resume과 seek가 동작함
- 5분 이상 재생해도 WebProcess가 종료되지 않음
- 심각한 frame drop과 A/V sync 문제가 없음

검토 대상은 `ENABLE_VIDEO`, `ENABLE_WEB_AUDIO`, codec, GStreamer/MediaSource
경로다. compile-time 기능이 빠진 경우 앱 설정만으로 해결할 수 없으며 엔진 빌드가
필요하다.

## 3. Slack과 현대 웹 기능

Slack은 공개 페이지 생존과 로그인된 전체 workspace 생존을 구분해야 한다. 현재
남은 문제는 workspace를 만들기 전후 WebProcess가 사라지는 현상이다.

Service Worker, WebAssembly, WebGL, GPU Process는 각각 호환성과 메모리 비용을
검증해야 한다. 전부 ON으로 바꾼다고 자동으로 빨라지거나 Slack이 해결되는 것은
아니다. 필요한 기능만 하나씩 켜서 생존·RAM·속도·화면 손상을 확인한다.

WPE 버전 업그레이드는 Slack 해결이 확인된 경우에만 별도 작업으로 판단한다.
단순히 버전이 최신이라는 이유만으로 기존 최적화 엔진을 교체하지 않는다.

## 4. 60fps 목표

60fps는 새 API 하나를 켜는 기능이 아니라 frame당 약 16.7ms 안에 입력, layout,
paint, tile upload와 swap을 끝내는 성능 목표다.

Q20에서 모든 현대 사이트를 항상 60fps로 유지하는 것은 현실적인 완료 조건이
아니다. 다음 범위를 목표로 한다.

- 초기 hydration이 끝난 뒤 보이는 영역의 스크롤
- 키보드 입력과 caret 갱신
- 트랙패드 이동과 kinetic scroll
- 일반 UI 애니메이션과 이미 만들어진 tile 재사용

평균값만 보지 않고 p95 지연, 34/50/100ms 초과 frame과 화면 누락을 함께 본다.

## 5. 트랙패드 마우스

사용자 요청에 따라 마지막에 진행한다. 예상 기능은 다음과 같다.

- 화면 cursor 표시와 숨김
- 트랙패드 이동을 pointer movement로 변환
- click, double-click, drag
- scroll mode와 mouse mode 전환
- 필요 시 우클릭 또는 context-menu 동작

기존 트랙패드 스크롤 반응 개선과 PC식 마우스 cursor 기능은 별개의 작업이다.

## 6. 권장 진행순서

1. 현재 JS/DOM·입력 최적값과 Debug/Release 기준을 고정한다.
2. YouTube 영상·음성 재생 경로를 완성한다.
3. Slack과 필요한 현대 웹 기능을 호환성 중심으로 검증한다.
4. 로딩 후 스크롤·입력·tile frame pacing을 60fps에 가깝게 다듬는다.
5. 마지막으로 트랙패드 마우스 모드를 구현한다.

상세 성능 순서는 `WPE2444_NEXT_OPTIMIZATION_WORKPLAN_20260802.md`, 실제 단말
접근과 테스트 방법은 `WPE2444_APP_TEST_METHODS_20260802.md`를 따른다.
