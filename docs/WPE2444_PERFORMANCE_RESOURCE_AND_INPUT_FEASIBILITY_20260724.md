# WPE 2.44.4 추가 성능·자원·키 입력 개선 가능성

최종 갱신: 2026-07-24  
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20

## 1. 결론

현재 브라우저를 더 빠르게 만들 여지는 남아 있다. 다만 RAM·CPU·GPU를
무조건 최대치로 사용하는 것만으로 Naver, Telegram, Slack의 콜드 로딩과
상호작용이 모두 두 배 빨라지지는 않는다.

현재 상태에서 현실적인 추가 목표는 다음과 같다.

| 대상 | 현실적인 추가 개선 범위 |
|---|---:|
| 원격 사이트 첫 방문·콜드 로딩 | 약 10~30% |
| 같은 사이트 재방문·재실행 | 약 30~100% |
| Telegram·Slack 장시간 상호작용 | 약 15~40% |
| 로딩 중 심한 키 입력 지연 | 지연 원인이 작업 대기열이면 2~4배 단축 가능 |
| 사이트별 경량화 화면 | 2배 이상 가능 |

전체 사이트의 콜드 로딩을 일괄적으로 두 배 줄이는 것은 현재 ARM32
하드웨어와 단일 WebProcess main-thread 구조에서 가능성이 낮다. 반면
RAM HTTP 캐시, 입력 전용 스케줄링, 사이트별 불필요 작업 억제를 묶으면
재방문과 체감 반응에서는 두 배에 가까운 개선을 노릴 수 있다.

## 2. 현재 이미 적용된 성능 기반

현재 제품은 기본 WPE 2.44.4 빌드가 아니다.

- Clang/LLVM 17, `-O2`
- ARMv7-A, Thumb-2, NEON, softfp
- Cortex-A15 backend tune
- Baseline JIT, DFG JIT, Concurrent JIT
- CLoop 비활성화
- FTL JIT 비활성화
- JSC 메모리 상한 768MB
- WebCore RAM resource cache 128MB
- Page Cache 활성화
- Soup3, HTTP/2, Brotli
- Nicosia painting thread 2개, outstanding cap 2
- GPU texture budget 160MB
- texture upload band 512KB
- upload drain 16MB
- GPU fence 비활성화
- active/loading 16ms pacing
- QNX input/scroll/compositor priority 11/FIFO
- 직접 입력 중 CPU raster 및 GPU upload 억제

따라서 단순히 캐시 크기, painting thread, texture budget 또는 GPU
동기화를 더 공격적으로 바꾸는 저비용 노브는 대부분 사용했거나
부작용을 확인한 상태다.

## 3. RAM을 더 사용하는 경우

### 3.1 효과가 제한적인 항목

- JSC 상한을 768MB보다 크게 올리는 것
- WebCore resource cache를 무제한으로 올리는 것
- GPU texture budget을 계속 올리는 것

기존 A/B에서 JSC RAM 512MB에서 768MB 상향은 FCP 약 3.1%, loadEvent
약 0.3% 개선이었다. 현재 일반 실행에서도 상당한 여유 RAM이 남으므로
실행 메모리 상한만 올려서는 JS 계산 시간이 크게 줄지 않는다.

### 3.2 효과 가능성이 큰 항목

현재 `cache-model=document-viewer`는 플래시 쓰기 위험 때문에 일반
HTTP 디스크 캐시를 사용하지 않는다. 실행 중 WebCore resource cache와
별개로, 전용 `WebKitNetworkSession`의 HTTP cache directory를
`/dev/shmem`에 배치하고 128~256MB로 제한하면 다음 재방문 리소스를
RAM에서 재사용할 수 있다.

- Slack·Telegram의 대형 JavaScript bundle
- Naver CSS, JavaScript, 이미지
- reCAPTCHA provider script

첫 방문에는 영향이 작지만 재방문·재실행은 1.5~2배 가까운 개선 가능성이
있다. 초기 prototype은 앱-only로 시작할 수 있고, 정확한 cache cap과
eviction 보장은 WPE 수정이 필요할 수 있다.

## 4. CPU를 더 사용하는 경우

MSM8960은 두 코어다. WebProcess의 DOM, JavaScript, style, layout은
대부분 main thread 한 코어에서 순차 실행된다. 두 번째 코어는 painting,
NetworkProcess, Worker 등이 사용한다.

따라서 다음 방식은 효과적이지 않거나 역효과가 날 수 있다.

- painting thread를 3개 이상으로 증가
- 모든 WebKit thread를 FIFO/high priority로 고정
- loading, prepaint, Worker, JavaScript를 동시에 최대 실행

이 경우 두 코어와 메모리 대역폭을 서로 빼앗고, 발열·thermal throttling으로
장기 성능이 떨어질 수 있다.

효과적인 방향은 CPU 사용량 자체보다 우선순위를 짧게 이동하는 것이다.

- 입력 순간 input/DOM event 처리 우선
- visible 영역 paint만 허용
- 화면 밖 raster, prepaint, image decode 지연
- background timer, analytics, 비핵심 Worker 작업 지연
- 입력 처리가 끝나면 즉시 정상 loading 처리량 복구

## 5. GPU를 더 사용하는 경우

GPU는 이미 만들어진 타일을 업로드·합성·표시한다. Slack의 React 실행,
DOM event handler, validation, layout 또는 reCAPTCHA JavaScript를 GPU가
대신 실행하지는 않는다.

GPU 자원 확대는 다음에는 도움이 될 수 있다.

- scroll compositor
- tile upload
- alpha blending
- 마지막 글자·커서 frame 표시

그러나 upload와 draw를 과도하게 늘리면 CPU와 같은 메모리 대역폭을
사용해 오히려 키 입력과 JavaScript를 방해할 수 있다. 현재
`texture-budget=160MB`, `upload-band=512KB`, `gpu-fence=0`은 이미
공격적인 실사용값이다.

## 6. Slack 키 입력이 느린 이유

키 입력은 다음 경로를 지난다.

```text
Q20 물리 키
  -> Screen/BPS event
  -> BB10Browser44 main loop
  -> wpe_view_backend_dispatch_keyboard_event()
  -> WebProcess main thread
  -> keydown/beforeinput/input 및 Slack handler
  -> DOM/style/layout/paint
  -> compositor/swap
```

현재 앱은 BPS 입력 batch를 제한하고 WPE dispatch까지는 빠르게 처리한다.
기존 scroll 계측에서도 app dispatch는 대체로 1~21ms였지만 화면 반영은
중앙값 약 127~144ms, 일부 tail은 300~700ms 이상이었다. 병목은 물리
입력 수신보다 WPE dispatch 이후 WebCore가 offset/DOM 변화를 적용하고
화면을 내보내는 구간이다.

Slack 입력창은 문자마다 React 상태 갱신, validation, analytics,
layout/paint를 실행할 수 있다. 로그인 페이지 hydration 또는
reCAPTCHA/Worker 기동과 겹치면 key event가 WebProcess main-thread
작업열 뒤에서 기다린다.

## 7. 현재 키보드 경로에서 확인된 최적화 빈틈

현재 `browser_interaction_priority_active()`는 다음만 직접 입력으로
판정한다.

- touch
- trackpad scroll
- native kinetic
- scroll settle

키보드는 `browser_handle_keyboard()`에서 governor grace를 갱신하고 WPE로
전달하지만, touch/trackpad와 같은 interaction-priority window를 만들지
않는다. 따라서 타이핑 중에도 진단 callback, page timer, offscreen
raster 및 WebCore background 작업이 계속 경쟁할 수 있다.

이것은 페이지 전체 로딩보다 키 입력 반응을 더 크게 개선할 수 있는
구체적인 후보이다.

## 8. 권장 키 입력 우선 처리

### 8.1 앱-only

- key-down마다 200~300ms의 keyboard interaction window 설정
- 해당 구간에서 BPS key event를 일반 진단·housekeeping보다 우선
- 키보드 event는 coalescing하거나 버리지 않음
- Debug 계측은 RAM-only로 제한하고 Release는 완전히 비활성화
- active 16ms pacing을 즉시 복구

### 8.2 WPE/WebCore 빌드

- keyboard/IME 입력 상태를 cross-process RAM state에 포함
- WebProcess scheduler에서 user-input task를 timer/background task보다 우선
- 입력 중 offscreen raster, idle prepaint, 비표시 image decode 억제
- 글자·caret가 포함된 visible damage와 최소 1개 visible tile은 즉시 paint
- WebProcess main event 처리 thread를 입력 순간에만 QNX interactive
  priority로 승격하고 제한 시간 뒤 원복
- 입력 중 긴 GC 또는 background JIT 시작을 가능하면 연기

모든 paint를 막으면 입력된 글자도 보이지 않으므로 visible text damage는
반드시 허용해야 한다.

## 9. JSC/WPE 추가 후보

| 후보 | 기대 범위 | 비용·위험 |
|---|---:|---|
| JSC-only `-O3` | 5~15% | code size/I-cache 회귀 A/B 필요 |
| JSC runtime ARM mode | 5~15% 가능 | Thumb/ARM interworking 및 크기 검증 |
| Baseline/DFG threshold 조정 | 5~20% | cold startup 회귀 가능 |
| Concurrent GC + marker 2 | pause 감소 가능 | 두 번째 코어 경쟁 가능 |
| 16-byte allocator + 선택적 SLP | 5~25% 불확실 | 높은 포팅·SIGBUS 위험 |
| 사이트별 비핵심 JS 지연 | 15~40% | 사이트 변경 추적 필요 |

이 수치는 서로 단순 합산되지 않는다.

## 10. 제외하거나 우선순위가 낮은 항목

- FTL JIT: ARM32 `JSVALUE32_64`에서 강제 비활성화
- 전역 SLP: QNX 8-byte allocation과 16-byte vector store 충돌로 SIGBUS 확인
- 전역 `-O3`: WebCore code size와 I-cache 회귀 위험
- painting thread 3개 이상: 두 코어에서 JS·입력과 경쟁
- 무제한 GPU upload/drain: GL·tile 손상 및 메모리 대역폭 경쟁
- 연결 수 8/32 재적용: 과거 Naver A/B에서 이득 없음
- 단순 JSC RAM 추가: 기존 실측상 loadEvent 영향이 매우 작음
- PGO: 사용자 요청에 따라 제외

## 11. 권장 실행 순서

1. Debug에 key arrival → WPE dispatch return → DOM input → first presented
   frame 타임스탬프를 RAM-only로 추가한다.
2. 앱-only keyboard interaction window를 A/B한다.
3. WPE/WebCore user-input task priority와 visible-only paint를 A/B한다.
4. RAM-backed bounded HTTP cache를 별도 A/B한다.
5. JSC-only `-O3`, threshold, concurrent GC를 한 항목씩 시험한다.
6. 일반 튜닝으로 부족한 사이트만 제한적인 site profile을 적용한다.

Release는 Debug와 기능 설정을 동일하게 유지하되 진단은 모두 끈다.
각 후보는 한 번에 묶지 않고 ABBA 또는 최소 3회 반복으로 판정한다.

## 12. 최종 판정

- RAM·CPU·GPU를 단순 최대 사용: 전체 두 배 개선 가능성 낮음
- RAM HTTP cache: 재방문 두 배 후보
- 입력 순간 CPU 우선 배분: Slack 키 입력 tail을 크게 줄일 가능성 높음
- WPE/JSC 재빌드: 일반적으로 추가 10~30%, 특정 hot path는 그 이상 가능
- 사이트별 경량화: 체감 두 배를 가장 확실하게 노릴 수 있는 방식

