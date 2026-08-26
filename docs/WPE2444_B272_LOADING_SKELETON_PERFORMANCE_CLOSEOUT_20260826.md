# WPE 2.44.4 B272 로딩 스켈레톤 성능·안전성 Closeout

날짜: 2026-08-26
대상: BB10Browser44 / Q20 / WPE 2.44.4 / E33
최종 판정: **채택 — 체감 로딩 피드백 개선, 실제 페이지 로드 속도는 중립(개선 입증 안 됨)**

## 1. 결론

B272는 B270의 YouTube, Telegram, WPE E33 엔진과 페이지 공개 계약을
그대로 유지하면서 로딩 커버 안에 정적인 네이티브 스켈레톤을 한 프레임
표시한다. 실제 페이지는 기존과 동일하게 generation이 일치하는
document-visual-ready + surface ACK 뒤에만 공개된다.

최종 10회 Debug 계측에서 실제 네비게이션 시작 뒤 스켈레톤 표시 지연은
11~22ms, 중앙값 13.5ms, 평균 14.3ms였다. B270에는 이 중간 피드백이
없었으므로 퍼센트 개선으로 표현할 수는 없지만, 수 초 동안 보이던 빈 흰
커버 대신 한 프레임 수준에서 구조화된 로딩 상태가 나타난다.

반대로 live Telegram/Naver/Daum의 load-finished 시간은 회차별 외부 편차가
매우 컸고 B270 대비 일관된 단축을 보이지 않았다. 따라서 **네트워크 또는
실제 페이지 로드 시간이 빨라졌다고 주장하지 않는다.**

YouTube 핵심 네 경로와 Telegram 로그인/Worker/저장소 게이트는 최종 Debug
빌드에서 통과했다. Release는 같은 고정 소스로 감사·빌드되어 데이터 삭제
없이 update-in-place 설치됐고 35초 생존 스모크를 통과했다.

## 2. 최종 변경

### 2.1 정적 네이티브 로딩 스켈레톤

마커: `BB10_NATIVE_LOADING_SKELETON_B272_R1`

- 기존 불투명 native loading cover 내부에서만 그린다.
- 프로필 원, 텍스트 막대, 본문 카드 형태의 단색 사각형만 사용한다.
- 애니메이션, 타이머, 별도 WebKit 작업 또는 반복 invalidation이 없다.
- 실패 화면과 engine parked 화면에는 표시하지 않는다.
- 한 generation에서 첫 swap 뒤 한 번만 표시 시간을 기록한다.
- 실제 WebView 공개 시점과 surface ACK 계약은 변경하지 않는다.

### 2.2 폰트 preload observer 범위 축소

마커: `BB10_FONT_PRELOAD_HEAD_OBSERVER_B272_R1`

- B270: document 전체 subtree를 최대 3초 감시하고 DOMContentLoaded 뒤
  500ms에 종료.
- B272: `<head>`만 감시하고 DOMContentLoaded 뒤 100ms에 종료하며,
  hard stop은 1000ms.
- `<head>`가 아직 없을 때만 임시로 documentElement를 감시한다.
- YouTube/Telegram 전용 스크립트와 엔진 코드는 변경하지 않는다.

### 2.3 유지한 안전 계약

- B270의 16ms BPS/main-loop 정책 유지.
- generation + token + frame ACK 기반 loading cover retire 유지.
- renderer를 조기에 투명화하거나 페이지를 ACK 전에 노출하지 않음.
- B270 E33 엔진, common/site/integration, YouTube-only, 설정을 byte-frozen.
- Release에는 Debug-only YouTube acceptance driver가 포함되지 않음.

## 3. 기각한 후보

### 3.1 조기 renderer/alpha 공개 계열

same-frame, alpha-only, alpha-body, document-start paint 후보는 커버를 실제로
단축하지 못했다. Telegram의 두 번째 유효 프레임이 load-finished 시점에
도착하는 조건에서는 조기 공개가 빈/불완전 renderer를 노출할 가능성만
늘렸다. 해당 BAR들은 `.rejected-*` suffix로 보존했고 Release 설치에는
사용하지 않았다.

### 3.2 로딩 중 4ms BPS polling

마커 `BB10_LOADING_BPS_WAIT_B272_R1` 후보는 명시적으로 제거했다.

동일 30초 A/B에서 UI CPU가 다음처럼 증가했다.

| 사이트 | B270 16ms | B272 4ms 후보 | 변화 |
|---|---:|---:|---:|
| Naver | 1.677s | 2.557s | +52.5% |
| Daum | 2.014s | 2.802s | +39.1% |

로드 시간도 안정적으로 줄지 않았으므로 commit
`a25f096c24554f765d161007a9e8dfd898dc3acd`에서 제거하고 B270의 16ms
정책을 복원했다. 최종 감사 스크립트는 4ms 마커와 조건식을 금지한다.

## 4. 최종 identity

| 항목 | 값 |
|---|---|
| B270 기준 app commit | `419dbee6a206b00be367cbc2c78c8ee36575d04e` |
| B272 기능 pin | `a25f096c24554f765d161007a9e8dfd898dc3acd` |
| 최종 wrapper/main HEAD | `ea409610f543f14c4f8fc846bc713fe00188fcd2` |
| `main.c` | 1,335,019 bytes / `a350fade737c26d1c6443af2ddb68d4ab81e26b0ef777a6fef10cc4a93b71b73` |
| common asset | 7,722 bytes / `47c54bb72a32026b31e5dd476d3a7bff9f9d6093357a2e41ac8ae0d2985dcdc6` |
| site compat | `a260241b0fb2b0b99ec40dcd0ed1b979d4238163ebd88b0c684312bac1c36b49` |
| integration | `7a43c079d061459e3025883d67f978803d872f5a9fd8e4833ad225413d53b210` |
| YouTube-only | `a337a4c0a51d32f2c4aeeb4de0c21b9830f55cf7622e5e1f73d243053dcc549c` |
| settings | `c5a4ba730f7db71184eb5a072555153139fa1ffe56982d6ecf5b3584cd086886` |
| packaged backend | `9c3bd5d8bd8d18194c12b0880bdace2a37aa7349e37169acfa5af4baded1e6df` |
| E33 engine | `56f0cd1821d6a3738ad5bfc136caef736b8bf208564e2cbc2ac141d311a9440a` |

최종 BAR:

| Flavor | 크기 | SHA-256 |
|---|---:|---|
| Debug | 48,511,031 bytes | `6dd253a10cb90961ff537b3e56a14578857576fc11c0ad268424856a2b396342` |
| Release | 48,049,670 bytes | `ddb69898ee5c317199f420721affdf2e89b2d0afe28466823708706609bcdc2c` |

Release audit에서 최종 app source와 YouTube-only asset, 설정, E33 engine
identity가 위 값으로 다시 확인됐다.

## 5. 성능 결과

### 5.1 스켈레톤 표시 지연

최종 Debug 10회에서 실제 네비게이션 generation의 지연:

`11, 11, 12, 13, 15, 17, 16, 22, 12, 14ms`

| 지표 | 값 |
|---|---:|
| 최소 | 11ms |
| 중앙값 | 13.5ms |
| 평균 | 14.3ms |
| 최대 | 22ms |

앱 초기화가 포함된 load-url generation은 76~510ms, 중앙값 101ms였다.
이 값은 WebKit/프로세스 초기화 전 구간을 포함하므로 실제 페이지
네비게이션 반응 지표와 분리한다.

16:09의 외부 장애성 Telegram 회차에서는 실제 네비게이션 스켈레톤이
61ms에 표시됐다. 이때 B270/B272 모두 Telegram UI 준비에 실패했고 페이지
로드도 20초를 넘었으므로 정상 회차 분포에는 포함하지 않았다.

### 5.2 Telegram load/cover

| 빌드/회차 | load-finished | cover hide | 기능 |
|---|---:|---:|---|
| B270 control | 6.719s | 6.857s | 성공 |
| B272 final r1 | 3.996s | 4.074s | 일시적 Telegram script SyntaxError |
| B272 final r2 | 11.333s | 11.496s | 성공 |
| B272 final r3 | 6.865s | 6.916s | 성공 |
| B272 3회 중앙값 | 6.865s | 6.916s | - |

B272 중앙값은 단일 B270 control 대비 load +146ms(+2.2%), cover
+59ms(+0.9%)다. B272 자체 범위가 3.996~11.333s이므로 이 차이는
통계적으로 의미가 없고 실제 로드 개선 또는 회귀로 판정하지 않는다.

### 5.3 Naver/Daum과 괄호형 재측정

정상적으로 load-finished가 온 최종 B272 회차:

| 사이트 | load-finished | cover hide | 프로세스 |
|---|---:|---:|---|
| Naver | 10.734s | 6.293s | UI/Web/Network 생존 |
| Daum | 13.887s | 5.701s | UI/Web/Network 생존 |

이전 B270 회차는 각각 8.470s/5.065s, 10.890s/4.673s였지만 live site
상태가 달라 직접 개선률로 사용하지 않았다.

이를 확인하기 위해 같은 시간대에 Debug만 B272 → B270 → B272로
update-in-place 전환했다. uninstall이나 캐시/데이터 삭제는 하지 않았다.
16:00 이후 외부 상태에서는 두 빌드 모두 Naver와 Daum이 30초 안에
load-finished를 내지 못했다.

동일 단계 CPU:

| 사이트 | B270 UI / browser | B272 UI / browser | 판정 |
|---|---:|---:|---|
| Naver | 1.551s / 9.488s | 1.511s / 9.474s | 사실상 동일 |
| Daum | 1.981s / 8.656s | 1.486s / 9.965s | UI 감소, Web 처리량 상이 |

따라서 앞선 완료 회차의 높은 총 CPU는 더 많은 페이지 작업량과 함께
증가한 값이며, 정적 스켈레톤이 지속 UI 부하를 만든 증거는 없다.

### 5.4 성능 최종 판정

- **입증된 개선:** 빈 커버를 대신하는 구조화된 로딩 피드백이 실제
  네비게이션 뒤 중앙값 13.5ms에 표시됨.
- **중립:** 실제 live page load-finished와 cover hide 시간.
- **기각:** 4ms polling을 통한 공격적 실제 로드 단축.
- **추가 가속 한계:** 13.5ms는 한 60Hz 프레임에 가까우며, 더 줄이려면
  즉시 renderer/loop 경로를 바꿔야 한다. 현재 YouTube/Telegram 안전성
  요구에는 그 위험이 이득보다 크다.

## 6. YouTube 회귀 게이트

모든 시험은 최종 B272 Debug, 실제 Q20, WPE touch/axis 경로로 실행했다.
SiteTest의 일부 종합 `success=false`는 YouTube 보조 WebProcess PID
귀속이 완전하지 않아 나온 값이며 기능 판정은 exact-query acceptance
DOM/네이티브 evidence로 했다.

| 경로 | 최종 evidence | 판정 |
|---|---|---|
| Watch touch | `touch-final`, `playAdvanced=true`, 480x270 | 통과 |
| Scroll return | `scroll-return-final`, native axis 16회, 128→0, 재생 지속 | 통과 |
| Fullscreen exit | 720x720 promote, active 1→0, inline restore, `fullscreen-exit-final` | 통과 |
| Shorts swipe cycle | 원본→다음→원본, swipe 2회, `shortsReturned=true`, 재생 지속 | 통과 |

전체화면 첫 회차는 YouTube 재생 시계가 0에 머물러
`fullscreen-enter-timeout`이었고 통과로 계산하지 않았다. 즉시 재시도에서
재생, 전체화면 진입, native handoff, 인라인 복귀가 모두 확인됐다.

결과 디렉터리:

- `20260826-152644-32352415-b272-final-youtube-touch-r1`
- `20260826-152941-a49230e0-b272-final-youtube-scroll-return-r1`
- `20260826-153535-338ca5ad-b272-final-youtube-fullscreen-exit-r2`
- `20260826-153848-b778f6a1-b272-final-youtube-shorts-swipe-cycle-r1`

## 7. Telegram 회귀 게이트

최종 성공 회차 r2와 r3에서 다음을 확인했다.

- Telegram 로그인/auth 페이지 존재 및 가시성.
- IndexedDB open/cleanup 성공.
- Worker 내부 crypto, digest, IndexedDB, fetch, WebSocket 성공.
- WebCrypto secure context 성공.
- Service Worker 성공.
- UI/Web/Network 프로세스 정확한 귀속과 최종 생존.

결과:

- `20260826-151904-1e6d2bcb-b272-final-skeleton-telegram-r2`
- `20260826-154231-d578b7ff-b272-final-skeleton-telegram-r3`

r1의 `SyntaxError: Unexpected end of script`와 16:09의 외부 장애 회차는
별도로 보존했다. B270 control도 같은 외부 장애 구간에서 Telegram UI와
Worker fetch/DB/WebSocket 준비에 실패했으므로 B272 고유 회귀로 보지 않는다.

## 8. Release 설치·스모크

- BuildFlavor: Release
- BAR audit: 통과
- rooted USB: `169.254.0.1`
- 설치 방식: `Install-Rooted.ps1`의 update-in-place
- uninstall: 하지 않음
- 앱 데이터/캐시 삭제: 하지 않음
- installer: `progress::100`, `result::success`
- 설치 버전: `1.0.0.272`
- dname: `com.example.BB10Browser44.testRel_10Browser44d41af1d8`
- 35초 생존: 통과
- 종료: exact dname entry에 TERM, 정상 종료
- Release runtime 진단: startup/기능 로그 없음. 스모크 종료로 발생한
  `APP TERMINATION_SIGNAL signal=015` 한 줄만 기록됨.

Release 설치 뒤 Debug도 최종 `1.0.0.272`로 복원했다.

## 9. Git/원격 상태

- 로컬 branch는 `main` 하나만 남겼다.
- 작업 handoff가 있는
  `.codex-worktrees/e28-youtube`는 detached worktree이며 branch가 아니므로
  사용자 자료 보존을 위해 삭제하지 않았다.
- GitHub `origin`에는 push/branch 삭제를 하지 않았다.
- Windows 특수 원격 `win/main`만 동기화 대상으로 사용한다.
- `.codex-worktrees/`는 의도적으로 untracked 상태를 유지한다.

## 10. 권고

현재 B272를 안전한 최종안으로 유지한다. 추가 실제 로드 최적화는 live
Naver/Daum/Telegram 시간 대신 동일 응답을 제공하는 로컬 fixture나
네트워크 캡처 재생 환경에서만 평가해야 한다. YouTube/Telegram 기능을
보존해야 하는 현재 조건에서는 renderer 조기 공개나 4ms polling을 다시
도입하지 않는다.
