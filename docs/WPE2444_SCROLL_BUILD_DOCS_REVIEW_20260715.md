# 스크롤 회귀 분석·빌드 워크플로 문서 검증과 보완

작성일: 2026-07-15
검토 대상:
- `WPE2444_P0_P5_SCROLL_REGRESSION_ANALYSIS_20260715.md` (이하 "회귀 문서")
- `WPE2444_APP_MODULE_BUILD_WORKFLOW_20260715.md` (이하 "빌드 문서")

검증 방식: read-only — 로컬 git/main.c, 기기 settings.conf(plink), 이전 라운드 실측 결과 대조. 변경 없음.

---

# Part A — 회귀 문서 판정

## A.1 검증 통과 (재확인함)

- 앱 HEAD `197d8eb`, progressive 커밋 `1011f19`/`197d8eb`, 새 파일(`config/settings.conf`,
  `tools/device/profiles/*` 10종, `docs/P0_P1_REMOTE_RESULTS_20260715.md`) 전부 실재
- 기기 현재 상태가 문서 주장과 일치: 진단 off 복원, `touch-tap-slop-px=2` +
  `touch-early-scroll-priority=on` 활성, `gpu-fence=0`, `upload-budget=0`, `loading-frame-ms=16`,
  `idle-prepaint-viewports=6`
- 코드 기본값 `g_touch_tap_slop_px = 8`(main.c:117) — "기기 전용 후보가 기본값과 다르다"는 서술 정확
- 병목 위치 진단(§6: smooth-first가 같은 프레임의 paint/updateScene을 분리 못함)은
  이전 라운드에서 검증한 엔진 구조와 부합
- P0/P2/P3/P5 면책 논리 타당 (P2 opt-in off, P3 override 없음 = 전후 동일 6/256, P5 미적용)
- §3.4의 "과거 6/17은 적용된 적 없는 값" — 이전 라운드 실측과 일치

## A.2 문제점

### A.2.1 (핵심) 비교 표본의 이중 교란 중 하나만 인정 — 로딩 중/후 층화(stratification) 부재

문서는 b35와의 설정 차이(fence 4→0, drain 16MB→0, probe on→off)는 §5.1에서 인정했다.
그러나 **더 큰 교란을 다루지 않았다**:

- b35 시절: 커버가 load-finished까지 유지 → **모든 스크롤 표본이 로드 완료 후**
- 현재 b50: progressive로 FCP(4.8s)에 노출 → loadEvent(14.7s)까지 **~9.9초의 하이드레이션
  구간에서 사용자가 스크롤** → 이 구간의 paint는 당연히 느림 (hydration paint + tile 생성과 경쟁)

즉 §5.2 표의 paint p95 30ms→68ms 악화는 "엔진이 느려졌다"가 아니라 **"측정 구간이
로딩 중으로 이동했다"만으로도 상당 부분 설명될 수 있다.** 이 층화 없이는 P4 회귀
가설의 신뢰도(§8 "강한 후보")가 과대평가된 것이다.

**수정: 비용 0.** 이미 있는 `early-scroll-diag-*-timing.log`에서 NAV_LOAD_FINISHED
타임스탬프 전/후로 제스처 표본을 나눠 §5.2 표를 두 벌로 다시 만들면 된다.
- 로드 후 표본끼리 비교해도 b35보다 나쁘면 → 엔진/설정 회귀 실재
- 로드 후 표본은 비슷하고 로딩 중 표본만 나쁘면 → progressive 노출이 주범, P4 혐의 대폭 하향

### A.2.2 (핵심) 0번째 A/B 누락 — B54 재설치가 progressive on/off 테스트다

progressive first-paint에는 **knob이 없다** (main.c에 `cover`/`progressive` 설정 키 없음 —
이번에 grep으로 확인). 설정으로 끌 수 없다. 그런데:

- **B54 BAR가 Windows에 이미 있다** — 같은 P234 엔진, progressive **이전** 앱(`d1d492e`)
- 터치 knob 지원 커밋(`81e00be`)은 `d1d492e`의 조상이므로 현재 settings.conf가 그대로 적용됨
- 같은 Release 패키지 ID라 재설치가 곧 교체

**즉 빌드 0회, 재설치 1회로 "엔진 동일 + progressive 유무" A/B가 된다.** 문서의
Plan A(최신 앱으로 새 BAR 2개 조립)보다 싸고, 논리적으로 먼저다: A.2.1의 층화 결과와
합치면 progressive 요인을 완전히 분리할 수 있다. 문서는 이 경로를 놓쳤다.

(한계: B54 앱에는 trace 커밋 2개와 progressive 커밋 2개가 없다 — 스크롤 경로 자체는 동일)

### A.2.3 실행 순서가 비용 역순

§10 순서는 엔진 A/B(BAR 2개 조립+설치+사용자 조작)를 upload-budget A/B(설정 1줄)보다
앞에 둔다. 그러나:

- 현재 swap max 63ms는 **fence/drain 완전 해제(0/0)의 예상 증상과 정확히 일치** (무제한 GPU 큐)
- upload-budget=16MB 복원은 설정 파일 1줄 + 재시작
- 그 결과는 엔진 A/B의 swap 수치 해석에도 선행 조건이 됨

**권장 순서 재조정:**

```
0. 기존 로그 층화 재분석 (비용 0, 오늘)
1. B54 재설치 → 동일 제스처 (빌드 0회) — progressive 요인 분리
2. upload-budget=16777216 A/B (설정 1줄) — swap tail 분리
3. (1·2 결과가 가리킬 때만) B51 vs B54 엔진 A/B — P4 판정
4. 터치 축 판정 보정 (앱-only)
5. layer-only compositor 분리 (엔진 빌드)
```

### A.2.4 P4 "강한 후보" 판정이 과대

tune-cpu(스케줄링)와 gc-sections(코드 배치)가 만들 수 있는 회귀는 통상 수 % 수준이다.
paint p95가 **2.3배**(30→68ms) 나빠지는 것을 코드 배치로 설명하려면 icache 미스가
극적으로 늘었어야 하는데, 같은 빌드에서 prefault는 오히려 9.6% 빨라졌고 FCP/load는
비열화였다. A.2.1의 층화 교란이 해소되기 전까지 P4는 "강한 후보"가 아니라
**"후순위 확인 대상"**이 맞다. (P4 A/B 자체는 유지 — 판정만 재조정)

### A.2.5 사소

- B51 vs B54는 P4 단독이 아니라 **P3+P4 묶음** 격리다. P3가 비활성(override 없음)이라
  실질 P4이지만 문서에 명시가 없다.
- §7에서 "검증 지표가 load 중심"이라는 교훈을 뽑고도, 그 교훈을 빌드 문서의 설치 후
  체크리스트에 반영하라는 요구가 없다 (Part B.2.3과 연결).
- swap tail의 조건부 후보(§8)로 fence/drain을 들면서 §9.B에서 fence보다 drain을 먼저
  시험하는 이유(fence는 프레임당 개입이라 부작용이 큼)를 설명하지 않는다 — 순서 자체는 옳음.

## A.3 회귀 문서에 추가할 항목

| 추가 | 비용 | 근거 |
|---|---|---|
| 로그 층화 재분석 (NAV_LOAD_FINISHED 전/후) | 0 | A.2.1 — 다른 모든 판정의 전제 |
| B54 재설치 A/B | 설치 1회 | A.2.2 — progressive 분리 |
| `upload-band-kb` 512→128 A/B (drain 복원과 별도로) | 설정 | b34 시절 512↑ 밴드가 위험 요인이었던 이력. 로딩 중 스크롤에서 대형 밴드 업로드가 swap을 막을 수 있음 |
| `loading-frame-ms` 16→33 A/B | 설정 | 로딩 중 컴포지터 페이스 절반 → 프레임당 paint 예산 2배. 반대로 스크롤 fps 상한도 30이 됨 — **양방향 가설을 명시하고 체감으로 판정** |
| `idle-prepaint-viewports` 6→2 A/B | 설정 | 로딩 중 6뷰포트 prepaint가 hydration paint와 CPU 경쟁. progressive 도입으로 전제가 바뀐 knob |
| input→first-presented-frame p95 계측 | 앱-only | 터치 반응 체감의 직접 지표. 현재는 축 잠금 시간(2~20ms)까지만 측정 |
| 측정 시 온도/배터리 기록 | 0 | Krait 스로틀링 교란 배제 |

터치 축 판정 개선안(§9.C: 2px 우선권 예약 + 축 확정 보류 + 누적 재생)은 **그대로 타당**.
이의 없음.

---

# Part B — 빌드 문서 판정

## B.1 좋은 점 (유지)

실전 함정 문서화가 우수하다: `git archive HEAD`라 untracked가 BAR에 안 들어감(§7),
`Build-WPE2444Bar.ps1` 기본값이 구식 P3 볼륨(§9.6), deps 스크립트의 "Already installed"
마커 함정(§11.4), export 헬퍼 하드코딩(§17), "CPU 사용률은 성공 증거가 아님"(§17).
JSC가 별도 DSO가 아니라 앱-only로 처리 불가하다는 명시(§2)도 중요하다.

## B.2 문제점

### B.2.1 (운영 차단급) win remote가 Tailscale 주소로 하드코딩 — 현재 죽은 주소

문서 §3.2/§7의 `WOOSIK@100.120.185.56`은 **이번 세션 검증에서 timeout**이었고
(Codex 리뷰도 동일 관측), 실제 동작 주소는 LAN `192.168.0.9`다. 그리고 로컬 git remote가
실제로 그 주소다:

```
win  WOOSIK@100.120.185.56:C:/bb10dev/BB10Browser44   ← 확인됨
```

**즉 문서 §7의 `git push win main`은 Tailscale이 죽어 있는 동안 실패한다.**
빌드 문서 최상단 절차가 현재 환경에서 작동하지 않는 상태다.

수정: ① `winlan` remote(192.168.0.9) 추가 또는 remote URL 교체, ② 문서에서 주소를
`$WINDOWS_HOST` 변수로 통일하고 "Tailscale timeout 시 LAN 사용" 각주. (Term49는 이미
LAN으로 전환한 전례가 있음)

### B.2.2 기본값 함정을 문서 경고로만 방어

§9.6이 "기본값을 사용하지 않는다"고 쓰는 것으론 부족하다. 사람이 잊는 순간이 정확히
사고 지점이다(과거 엔진 재포장). **스크립트에서 기본값을 제거하고 필수 인자화**하는
것이 맞는 수정이며, `Export-WPE2444Artifacts.ps1` 하드코딩(§17)도 같은 클래스다.
1줄 수정 × 2개 스크립트.

### B.2.3 설치 후 검증(§15)에 정량 스크롤 gate가 없음 — 회귀 문서 §7 교훈 미반영

이번 회귀가 존재를 증명했다: load 지표만 보는 릴리스 검증은 스크롤 tail 회귀를
통과시킨다. §15의 "터치/스크롤 확인"은 정성 항목이라 같은 구멍이 반복된다.

추가할 gate: `startup-timing=on` + 표준 제스처(동일 페이지, 동일 방향 세로 드래그 3회)
→ gesture FPS 중앙값 / paint p95 / swap p95를 **last-good 표와 비교** 기록.
last-good 표의 초기값은 이번 층화 재분석(A.3)의 "로드 후" 수치로 잡는다.

### B.2.4 rollback 절차 부재

§9.1에 검증된 BAR 목록은 있으나 "문제 시 무엇을 재설치하는가"가 없다. 현재
last-good rollback은 **B54**(progressive 이전, P234 엔진)다. §15에 rollback 명령
1블록 추가:

```powershell
.\tools\windows\Install-Rooted.ps1 -BarRel BB10Browser44-WPE2444-B54-P234-Final-Release-Rooted.bar -DeviceHost 169.254.0.1
```

### B.2.5 사소

- **TLS 입력의 `libintl.so.1`** vs 런타임의 `libintl.so.8` — 서로 다른 SONAME 공존.
  아마 gio openssl 모듈 전용이겠으나 의도 여부를 provenance에 한 줄 기록할 것.
- Momentics `Makefile/common.mk`가 죽은 참조라는 설명(§4)은 좋으나, 파일 자체에
  "not used for production build" 주석 또는 README 표기가 없으면 다음 사람이 또 헤맨다.
- §11.3 appopt rebuild(Pixman NEON/JPEG SIMD)를 절차로 소개하면서 **b11 실측에서
  초기 로딩 이득 0이었다는 결과를 병기하지 않는다** — 미래에 같은 실험을 반복하게
  만드는 문서 구조. "이득이 입증된 적 없음, 스크롤/디코딩 특화 가설로만 재시도" 각주 필요.
- §12.4 기능 프로필에 `ENABLE_PERIODIC_MEMORY_MONITOR=ON`(P2가 추가)이 빠져 있음 —
  현재 엔진의 실제 상태와 문서 표가 불일치.

## B.3 빌드 문서에 추가할 항목

1. **스크롤 정량 gate** (B.2.3) — 릴리스 체크리스트 §18에 편입
2. **rollback 절차** (B.2.4)
3. **주소 변수화 + LAN 폴백** (B.2.1)
4. **Brotli 후보의 위치 재정의**: §11.6 절차는 정확하나 "언제 하는가"가 없다.
   naver/pstatic은 br을 서빙하므로 **네트워크가 병목으로 실측될 때** text asset
   전송량 ~15-20% 절감 후보. 단 Krait의 br 디코드 비용이 gzip보다 크므로 순효과는
   A/B로만 판정. (현재는 착수 근거 없음 — 후보 목록에만 등재)
4. **문서 간 상호 참조**: 빌드 문서에 "성능 회귀 시 → 회귀 문서의 층화·A/B 절차"
   링크, 회귀 문서에 "BAR 조립 절차 → 빌드 문서 §9" 링크. 두 문서가 서로를 모른다.

---

# Part C — 종합: 지금 실제로 할 일 순서

두 문서를 합쳐 재구성한 실행 순서 (비용 오름차순):

| # | 작업 | 비용 | 판정하는 것 |
|---|---|---|---|
| 0 | **기존 early-scroll 로그를 NAV_LOAD_FINISHED 전/후로 층화 재분석** | 0 | progressive 노출이 paint 악화의 주범인가 |
| 1 | **B54 재설치 + 동일 제스처** | 설치 1회 | 엔진 고정 상태에서 progressive 유무 효과 |
| 2 | **upload-budget=16MB** A/B | 설정 1줄 | swap tail (63ms max)의 원인 |
| 3 | upload-band-kb=128 / loading-frame-ms=33 / idle-prepaint=2 개별 A/B | 설정 | 로딩 중 스크롤 경쟁 완화 |
| 4 | 터치 축 판정 보정 (2px 우선권 + 축 확정 보류 + 누적 재생) | 앱-only | 가로 오분류 제거 |
| 5 | B51 vs B54 엔진 A/B (최신 앱, 새 BAR 2개) | BAR 2회 | P4 회귀 여부 — 0~2 결과가 남을 때만 |
| 6 | win remote LAN 수정 + 스크립트 기본값 제거 + 스크롤 gate 편입 | 소규모 | 재발 방지 |
| 7 | layer-only compositor 분리 | 엔진 빌드 | 최종 구조 해결 — 0~5가 전부 소진된 뒤 |

핵심 주장 요약: **회귀 문서는 병목 위치(같은 프레임의 paint)는 정확히 짚었지만,
"로딩 중 스크롤"이라는 측정 구간 이동을 층화하지 않아 P4를 과대 지목했고,
빌드 0회로 가능한 두 실험(로그 재분석, B54 재설치)을 놓쳤다. 빌드 문서는 실전 함정
문서화가 우수하나 첫 절차(push)가 현재 죽은 주소를 가리키고, 이번 회귀의 교훈(스크롤
gate)이 아직 릴리스 절차에 반영되지 않았다.**
