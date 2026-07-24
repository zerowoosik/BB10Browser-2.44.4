# WPE 2.44.4 B130 로딩 최적화 및 YouTube 정적 검증 결과

최종 갱신: 2026-07-25  
대상: BB10Browser44 / BlackBerry Q20 / WPE WebKit 2.44.4  
범위: 네이버·Telegram 로딩, JSC 격리 후보, YouTube 정적 호환성  
제외: PGO, 로그인 조작, YouTube 원격 영상 재생

## 1. 최종 배포 상태

- Debug와 Release 모두 Build ID 130이다.
- 두 설치 패키지 모두 QNX flat shared-memory HTTP cache V1을 포함한다.
- 거부한 JSC O3 후보는 두 설치 패키지에 포함하지 않았다.
- 제품 설정은 시험 전 값으로 복구했다.
  - 콘텐츠 필터 ON
  - 웹폰트 차단 ON
  - RegExp JIT OFF
  - Telegram Worker `dedicated`
- 자동 시험 후 Debug와 Release 프로세스를 모두 정상 SIGTERM 종료했다.

설치된 BAR:

- `BB10Browser44-WPE2444-B130-FlatShm-Debug-Rooted.bar`
- `BB10Browser44-WPE2444-B130-FlatShm-Release-Rooted.bar`

## 2. 채택한 개선

### 2.1 QNX flat shared-memory HTTP cache

기존 파일 시스템 cache API 대신 `/dev/shmem`의 제한된 flat record
저장소를 사용한다. 기본 상한은 192MB이며 일반 파일 시스템 cache 경로는
변경하지 않는다.

네이버 선행 A/B에서 확인한 효과:

| 조건 | navigation commit |
|---|---:|
| cold | 931ms |
| warm | 320ms |

warm 실행의 navigation commit은 약 66% 단축됐다. 최종 load는 페이지의
JavaScript·DOM 작업에 계속 지배되므로 같은 비율로 줄지 않았다.

## 3. 채택하지 않은 후보

### 3.1 JSC/LLInt 전용 O3

격리 내용:

- JavaScriptCore와 LowLevelInterpreterLib만 `-O3`
- WebCore와 나머지 엔진은 기존 `-O2`
- ARM vectorization과 SLP는 계속 비활성
- 부모 엔진과 공개 ABI 및 NEEDED 목록 일치

후보 unstripped engine:

- SHA-256:
  `93b052cae29fbb3ff4aff393f636226e313fcb82e317a24c9e9d5a086d2c3df2`
- 부모 대비 크기: +284,312 bytes, 약 +0.46%

두 네이버 45초 실행 모두 commit에는 성공하고 프로세스도 생존했지만
load-finished를 기록하지 못했다. 같은 시기의 원본 엔진도 사이트 변동을
보였으므로 O3가 명백히 느리다고 단정하지는 않지만, 더 빠르다는 증거가
없어 제품에서는 제외했다.

재현 가능한 overlay 빌드 및 provenance 검증 도구는 남겼고, 거부한 대형
Docker 후보 볼륨은 삭제했다.

### 3.2 RegExp JIT

네이버 단독 시험:

- load-finished: 51.146초
- DOMContent: 41.346초

현재 OFF 기준보다 악화되어 제외했다.

### 3.3 Concurrent GC + marker 2

두 번의 네이버 시험 결과:

| 회차 | load-finished | DOMContent |
|---|---:|---:|
| 1 | 40.337초 | 27.884초 |
| 2 | 52.070초 | 40.815초 |

OFF 기준은 45.760초와 46.876초였다. 첫 회의 개선이 두 번째 회에서
재현되지 않았으므로 기본값을 변경하지 않았다.

## 4. Telegram

원본 B130 flat-shm 엔진의 자동 시험에서 navigation과 load-finished,
프로세스 생존은 확인됐다. 다만 해당 Debug 저장소에서는 채팅 UI가
표시되지 않았고 generic Worker capability probe가 timeout이어서 JSC O3의
상호작용 속도 비교 자료로 사용할 수 없었다.

사용자 로그인 데이터나 IndexedDB를 삭제·이동하지 않았으며, 검증된
`telegram-worker-mode=dedicated`를 유지했다.

## 5. YouTube 정적 검증

현재 제품에는 다음 list-only 호환이 이미 적용되어 있다.

- `m.youtube.com` 강제 및 `persist_app=1`, `app=m`
- 저장된 desktop shell 선택 억제
- 빠진 `HTMLVideoElement`, `HTMLMediaElement`, `Audio` 표면 보완
- 실제 지원하지 않는 codec은 `canPlayType()` 빈 문자열로 보고

과거 실기기 자동 검증에서는 공개 모바일 검색 DOM, `/watch?v=` 링크
33개와 video renderer 표식 75개가 생성됐다. 따라서 홈·검색 목록 호환은
현재 no-video 엔진에서 가능한 범위까지 적용돼 있다.

실제 영상 재생은 현재 불가능하다.

- WPE build: `ENABLE_VIDEO=OFF`
- Media Source Extensions 없음
- GStreamer 미디어 runtime 없음
- YouTube DASH audio/video 결합 경로 없음

Windows stock BB10 NDK의 `mm/renderer.h`, `libmmrndclient.so`,
`libscreen.so`를 사용한 최소 ARM compile/link smoke는 성공했다.
기기에도 Qualcomm H.264 decoder와 mm-renderer/Screen 구성요소가 있다.
이는 네이티브 H.264 플레이어를 만들 수 있다는 근거이지, 현재 YouTube
watch page가 재생된다는 증거는 아니다.

다음 단계는 로그인이나 YouTube 추출 로직과 분리한, 통제된 H.264/AAC
480p30·720p30·720p60 파일의 네이티브 mm-renderer 실기기 시험이다.
이 시험 전에는 가짜 codec 지원이나 미검증 native bridge를 제품에 넣지
않는다.

## 6. 관련 커밋

엔진:

- `914a705` — QNX flat shared-memory network cache
- `56306fe` — isolated JSC O3 experiment

앱/패키징:

- `202e8aa` — B130 RAM HTTP cache integration
- `94f7abd` — JSC O3 runtime overlay provenance validation

