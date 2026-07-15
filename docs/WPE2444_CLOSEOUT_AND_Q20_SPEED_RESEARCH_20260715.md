# 교차검증 종결 판정 + Q20 쾌적 브라우징 연구

작성일: 2026-07-15
검토 대상: `~/Documents/Codex/2026-07-12/new-chat/outputs/WPE2444_CLAUDE_FINAL_VERDICT_CODEX_ANALYSIS_20260715.md`
앱 HEAD: `73a9c82` / 엔진 artifact: `bb10browser-2444-artifacts-retention-v7-r1`
이번 작업의 변경: **없음** — 전부 read-only 검증 (소스 수정·빌드·설치·기기 설정 변경 없음)

이 문서는 두 부분이다.
- **Part A**: Codex 최종 분석에 대한 독립 검증 판정 (교차검증 종결)
- **Part B**: Q20에서 "느린 부분"을 실제로 해결하는 연구 — 검증된 사실 위에서만

---

# Part A — Codex 최종 분석 판정

## A.1 판정 요약: Codex의 신규 주장 3건 전부 확인, 내 오류 3건 인정

| Codex 주장 | 판정 | 내 독립 검증 |
|---|---|---|
| §3.1 b43은 미해결 선행조건이 아님 — b42/b43/b45 runtime이 동일 엔진 | **확인** | 세 볼륨의 `libWPEWebKit-2.0.so.1` SHA 전부 `240a423b…e6a7ae`로 동일. 직접 재계산함 |
| §3.4 800MB cache-clear는 dead branch | **확인 (더 강한 근거로)** | 아래 A.2 |
| §3.2 `USE_SYSTEM_MALLOC` 단독 원인 아님 | **확인** | `MemoryFootprintGeneric.cpp:30` guard가 `!USE(SYSTEM_MALLOC) && (OS(LINUX)\|\|OS(FREEBSD))` — **QNX는 malloc과 무관하게 OS 조건에서 탈락.** allocator만 바꿔도 footprint는 계속 0 |
| §3.3 "압박 전략 전체 사망"은 과장 | **수용** | 죽은 것: periodic footprint policy. 살아있는 것: JSC 자체 GC/힙 휴리스틱, 일반 cache eviction, 명시적 `releaseMemory()`. 교정: "footprint 기준 **자동 backstop**이 없다" |
| §3.7 Stage -1 전 A/B는 smoke로만 | **수용** | 진단 OFF면 loadEvent조차 기록 안 됨(`app_log` 즉시 return). winner 판정 불가 |
| §4.4 `kill_disabled=1` 로그 문구 | **수용** | 실제 의미와 반대. `kill_threshold_zero=1`로 교정 대상 |
| §4.5 부록 A.2 `$L` 미정의 | **수용** | 사실. 기술 결론엔 영향 없음 |
| §3.5 `max-conn 32` 삭제→조건부 보류 | **수용** | "축소가 유리할 수도"는 타당. 단 consumer 구현 후, 기본값 6/256 보존 하에 |
| §3.6 idiv cold-path 근거 부족 | **부분 수용** | 이전 라운드와 동일: 64비트 41개는 실행 빈도와 무관하게 대상 외(SDIV 32비트 전용). 32비트 73개의 hotness는 미확정 — 실무 결론(후순위)은 양쪽 동일 |

**내가 틀렸던 것 (V2 판정 문서에서 교정):**
1. **b43 모순을 "미해결 선행조건"으로 둔 것** — Codex의 SHA 비교가 해소했다. b42/b43/b45가 같은 엔진(footprint=0)이므로 b43 주석의 "256이 트림을 살렸다"는 인과는 성립 불가. 당시 개선은 다른 변경 또는 자연 변동이었다. **역사 조사 불필요, 주석만 stale로 교정하면 됨.**
2. **"`USE_SYSTEM_MALLOC=ON`의 세 번째 대가 = footprint 사망" 프레이밍** — 부정확. footprint 사망의 직접 원인은 QNX 구현 부재(OS guard)이고, system malloc은 bmalloc 경로를 추가로 막을 뿐이다. USE_SYSTEM_MALLOC의 대가는 ①성능 ②SLP 두 개로 되돌리고, footprint는 별도 항목.
3. **"kill threshold 비활성(kill_disabled=1)"** — 이미 V2 판정에서 교정했으나 로그 문구 자체도 고쳐야 함을 추가 수용.

## A.2 800MB cache-clear dead branch — 바이너리로 확정 + 수리 경로 발견

Codex는 기기 로그(`optional symbol missing`)를 근거로 들었다. 나는 현재 `debug.log`에서 그 라인을 찾지 못했으나(로그 회전 추정), **더 강한 근거인 dynsym으로 확정했다**:

```
엔진 export에 없음:  webkit_web_context_clear_cache            (2.44 API 2.0에서 제거)
엔진 export에 없음:  webkit_web_context_get_website_data_manager  (network session으로 이동)
엔진 export에 있음:  webkit_website_data_manager_clear          (심볼 1716)
엔진 export에 있음:  webkit_network_session_get_website_data_manager (심볼 332)
```

앱의 governor 경로(`main.c:6380-6403`):
```c
if (g_webkit_web_context_clear_cache_fn) {            // NULL — 심볼 없음
    ...
} else if (g_webkit_web_context_get_website_data_manager_fn &&  // NULL — 심볼 없음
        g_webkit_website_data_manager_clear_fn) {      // 이건 resolve됨
    ...
}
// → 두 분기 모두 도달 불가. 800MB cache-clear는 사문.
```

**수리 경로 (Codex가 "hook 추가 필요"라 한 것보다 훨씬 싸다):**
- 앱은 이미 `g_webkit_network_session`을 보유한다 (`main.c:694`, `:2132`에서 `webkit_network_session_get_default()`로 획득, DNS prefetch에 사용 중).
- 필요한 작업: `webkit_network_session_get_website_data_manager`를 `LOAD_OPTIONAL_WEBKIT_SYMBOL`로 추가하고, governor fallback에 세 번째 분기 추가. **앱-only, ~15줄.**
- 효과: 800MB 안전망 복원 → `jsc-ram` 상향 실험의 backstop 하나가 살아남.

## A.3 이번 라운드에서 발견한 측정 함정 (기록)

**`readelf --dyn-syms`를 `-W` 없이 쓰면 심볼명이 잘려서 grep이 전부 false negative가 된다.** 첫 시도에서 `set_cache_model`(앱이 실제 resolve하는 심볼)조차 0건으로 나왔다. `-W` 추가 후 정상. 이 함정으로 "cache-clear 심볼이 아예 없다"는 잘못된 중간 결론을 낼 뻔했다.

## A.4 교차검증 최종 상태

3 라운드(V1→V2→판정문서→Codex 최종)의 순 결과:

- **채택**: P0 4건, Stage -1 선행, build truth gate, 완전 volume 격리, SHA provenance, 실패 gate, 진단/측정 프로필 분리
- **폐기**: idiv, Bsymbolic, relocation, plain `-mtune`, LTO, `cache-model=1`, GPU 추가 해제, ICU trim(시작속도 목적), `jsc-ram`↔`mem-limit` 쌍 실험(현 artifact), `max-conn=32`(속도 후보로서), b43 역사 조사
- **보류**: PGO, mimalloc, bmalloc, VFPv4, SLP, JSC 1024
- **실행 대기**: Part B 참조

**교차검증은 이 문서로 종결한다.** 남은 것은 판정이 아니라 실행이다.

---

# Part B — Q20 쾌적 브라우징 연구: "느린 부분"의 해부와 해법

## B.0 느림의 실체 — 검증된 사실로만 구성한 지도

| # | 사용자가 느끼는 느림 | 실측/검증된 원인 | 상태 |
|---|---|---|---|
| 1 | **탭하고 나서 한참 흰 화면(커버)** | 커버가 load-finished(~11.6s)까지 유지. **FCP(~4.1s) 해제 코드는 존재하나 진단 마스터 노브 뒤에 갇힘** | 아래 B.1 — **최대 체감 레버** |
| 2 | **네이버 스켈레톤 → 실제 내용이 매우 느림** | JS 하이드레이션 = 순수 CPU (2×1.5GHz Krait). b11이 래스터/디코딩은 병목 아님을 증명. GC 조건 미측정 | B.2 |
| 3 | **앱 시작이 느림** | prefault 39MB 순차 read → 그 다음에야 내비게이션 (직렬 확정). 정확한 소요는 Stage -1 전까지 미상(구 측정 922ms) | B.3 |
| 4 | **스크롤 중 버벅임/타일 늦음** | painting thread 1개(듀얼코어), 업로드 밴드 512KB, 계측 부재 | B.4 |
| 5 | **오래 쓰면 느려지거나 리셋** | WebKit footprint backstop 사망 + 800MB cache-clear 사문 → 실효 안전망은 suspend(680)/emergency(300)뿐 | B.5 |
| 6 | **재방문도 매번 느림** | disk cache OFF(document-viewer) — eMMC/vm_pageio 리셋 회피를 위한 **의도된 트레이드** | 현상 유지 |

## B.1 커버 조기 해제 — 코드가 이미 있고, 스위치만 갇혀 있다

**검증된 사실** (`main.c:4902-4911`, `:4946-4949`):

```c
// FCP 폴링 콜백 — 이미 완성되어 있음
if (generation == g_loading_cover_generation && fcp_ms > 0 && g_loading_cover_visible) {
    g_loading_cover_visible = false;
    g_loading_cover_retired = true;
    app_log("GATE0_LOADING_COVER_HIDE reason=fcp fcp_ms=%ld cover_ms=%lld", ...);
}
...
// 그러나 프로덕션에서는 폴링 자체가 주입되지 않음
if (!g_app_diagnostics_enabled) {
    return;      // ← 커버는 load-finished 또는 20s timeout까지 유지
}
```

즉 **프로덕션 사용자는 페이지가 4초에 그려져 있어도 11.6초까지 커버를 본다.**
(구 기준 FCP 4.1s / load 11.6s 기준 약 **7.5초의 체감 차이** — 새 기준선으로 재확인 필요)

**제안: `cover-fcp.txt` 독립 노브 (앱-only, 소규모)**
- FCP 폴링(500ms, paint entry 쿼리 한 줄)만 진단 마스터에서 분리해 독립 활성화
- 폴링은 첫 히트에서 멈추므로 비용이 유계. 그래도 A/B로 로드 교란 여부 확인
- 리스크: 커버의 존재 이유가 "하이드레이션 중간 상태 노출 방지"라면 FCP 해제 시 스켈레톤이 보임 — **그게 정상 브라우저 동작이고, 사용자가 원하는 "빨라 보임"이다.** 단 흰 전환 유지 커밋(93913a4)의 의도와 충돌하는지 확인 후 결정
- 판정 지표: 커버 해제 시각(체감 FCP), 로드 교란(±), 실패 gate

**이것이 이 문서 전체에서 비용 대비 체감 개선이 가장 큰 단일 항목이다.** 엔진 빌드 없음, 새 코드 거의 없음, 원리 검증 완료.

## B.2 하이드레이션(스켈레톤) — 구조가 한계를 정한다

CPU 절대 성능은 바꿀 수 없으므로 레버는 "실행할 JS를 줄인다"와 "같은 JS를 덜 아프게 돌린다" 둘뿐이다.

**B.2.1 실행할 JS를 줄인다 (효과 입증된 방향)**
- **선별 콘텐츠 필터 확대** — b10에서 요청 감소가 유일하게 입증된 큰 레버. waterfall(Stage -1 이후)에서 느린 서드파티 host를 추출해 소규모 추가. `CONTENT_FILTER_IDENTIFIER` 갱신 필수
- **host-scoped preconnect** — 현재 기기 `preconnect.txt=off`, 스크립트는 전 사이트 주입형. naver 계열 hostname 조건 추가 후 활성화
- **구조적 해법: per-site 경량화** — 이 프로젝트에는 이미 성공 사례가 있다: **BB10-DCInside가 XHR 브리지 + 네이티브 렌더링으로 무거운 프론트엔드를 통째로 우회**했다. 같은 모델을 자주 가는 사이트에 확장하는 것이 Krait 듀얼코어에서 하이드레이션을 이기는 유일한 구조적 방법이다. (전면 재작성이 아니라 "자주 가는 상위 2~3개 사이트"로 한정)

**B.2.2 같은 JS를 덜 아프게 (무빌드 A/B — Stage -1 전에는 smoke로만)**
| 노브 | 시도 | 근거 상태 |
|---|---|---|
| `jsc-regexp-jit.txt=on` | 단독 | 2.40.5 관성으로 꺼져 있음. 미측정 |
| `jsc-ram.txt=768` | 단독, governor 발동 기록 | b70이 상향 방향 지지. **backstop 부재 유의**(B.5 전에는 단기 시험만) |
| `jsc-dfg-threshold` 상향 | 단독 | 로드 JS는 대부분 1회 실행 — 낭비 컴파일 감소 가설. 부호 미확정 |

## B.3 시작 — 측정부터, 그 다음 판단

- prefault 실제 대상은 39MB(9/13 성공)이고 내비게이션과 직렬. **Stage -1의 파일별 계측이 선행** — 어느 파일이 몇 ms인지 나오면:
  - 37MB(libWPEWebKit)가 지배적이면: prefault 축소는 의미 없음(어차피 그 파일이 필요). 중첩은 vm_pageio 리스크로 기각 유지
  - 소파일들이 비싸면: 목록 축소
- **ICU/cairo 파일명은 고치지 않는다** (30MB eager read 신규 추가 = 정책 변경). 리셋이 재발하지 않는 한 현상 유지
- 20s timeout 커버와 별개로, B.1이 시작 체감도 같이 개선한다(커버가 빨리 걷히므로)

## B.4 스크롤/타일 — 계측 없이는 아무 판정도 하지 않는다

- 현 상태: painting threads 1, upload-band 512, coalesce on, idle-prepaint 6, gpu-fence 0, upload-budget 0 (동기화는 이미 전부 해제 — 더 풀 것 없음, 확정)
- **Codex §4.3 계측 채택**: visible tile miss, upload backlog/최대 대기, input→first-presented-frame, 검정/흰 프레임 지속시간, p50/p95/p99 frame interval
- 계측 후: `nicosia-painting-threads=2` A/B (scroll jank 지표로만, load 아님)
- 타일 손상/검은 화면이 기준선에서 재현되면 **속도 실험 전면 중단, compositor 안정화 우선** (Codex 순서 수용)

## B.5 오래 쓰기 — 안전망 복원 (쾌적함의 지속성)

현재 실효 안전망 인벤토리 (검증됨):
```
[사문]  800MB cache-clear    — 심볼 부재로 도달 불가 (A.2, 수리 ~15줄)
[사문]  WebKit periodic trim — footprint=0 (엔진 수정 필요)
[활성]  680MB suspend / 720MB resume (단 b96 주석: 정상 작동셋이 700-740MB라 경계선)
[활성]  300MB emergency 종료 (mem-guard.txt=300)
[활성]  JSC 자체 GC 휴리스틱 (forceRAMSize=512 기준)
```

**순서:**
1. **cache-clear fallback 수리** (앱-only, ~15줄, A.2) — 즉시 가능한 유일한 안전망 복원
2. **QNX `WTF::memoryFootprint()` 구현** (P2, 엔진 1회) — 구현 노트: **필요한 devctl 코드가 이미 저장소에 있다.** `BB10_WPE2444_QNX_PROCFS_PRIVATE_MEMORY` 패치가 `MemoryPressureHandlerUnix.cpp`의 `processMemoryUsage()`에 넣은 `/proc/self/as` + `DCMD_PROC_INFO` + `private_mem` 그대로를 `MemoryFootprintGeneric.cpp`(또는 QNX 전용 TU)에 복제하면 된다. 동시에 kill semantics 확정(§A.1 kill 문구 교정 포함) + policy telemetry
3. 그 후에야 `mem-limit` 튜닝이 의미를 갖는다 (2×2 factorial, Codex §4.5 수용)

## B.6 실행 순서 (비용 오름차순, 승인 게이트 포함)

| 순서 | 작업 | 범위 | 상태 |
|---|---|---|---|
| 1 | **Stage -1**: 경량 timing(FCP/loadEvent/파일별 prefault 1회 기록, `/dev/shmem`), effective config+SHA 기록, `kill_disabled` 문구 교정, b43 주석 stale 표기 | 앱-only | 설계 확정, 착수 대기 |
| 2 | **`cover-fcp.txt`**: FCP 커버 해제를 진단에서 분리 | 앱-only | **최대 체감 후보** |
| 3 | **cache-clear fallback 수리** (network session 경유) | 앱-only ~15줄 | 경로 검증 완료 |
| 4 | 새 기준선 5회+ (cold/warm, ABBA, 실패 gate) | 기기 시험 | 1 이후 |
| 5 | 무빌드 A/B: regexp-jit → jsc-ram 768(단기) → preconnect → filter 단독 | 설정 | 4 이후, 한 변수씩 |
| 6 | host-scoped preconnect 코드화 + 선별 필터 확대 | 앱-only | 5 결과 따라 |
| 7 | QNX footprint + backstop (B.5.2) | WPE 1회 | 승인 후 |
| 8 | 스크롤 계측 → painting-threads A/B | 앱-only → 설정 | 병렬 가능 |
| 9 | per-site 경량화 연구 (DCInside 모델 확장) | 별도 트랙 | 방향 논의 |

1~3이 한 묶음의 앱-only 빌드로 가능하다. **빌드·설치는 사용자 규칙에 따라 진행 전 확인.**

## B.7 하지 않는 것 (재론 방지)

- GPU를 "더 공격적으로": 동기화는 이미 전부 해제(기기 실측). 래스터는 2.44 구조상 CPU. 불가
- `cache-model=1`: eMMC/vm_pageio 트레이드로 기각 유지
- prefault/네트워크 중첩, ICU 파일명 수정, idiv/mtune/LTO/Bsymbolic: 전부 실측 기각 (A.4)
- PGO/allocator/SLP/VFPv4: 병목 실측 후에만 (P5)

---

## 부록 — 이번 검증 명령 (재현용)

```bash
# b42/b43/b45 runtime SHA 동일성
docker run --rm \
  --mount type=volume,src=bb10browser44-runtime-retention-v7-b42-r1,dst=/r42,readonly \
  --mount type=volume,src=bb10browser44-runtime-retention-v7-b43-r1,dst=/r43,readonly \
  --mount type=volume,src=bb10browser44-runtime-b45-release-r1,dst=/r45,readonly \
  bb10browser-clang17-qnx:2444-r1 bash -lc \
  'for v in /r42 /r43 /r45; do sha256sum $v/lib/libWPEWebKit-2.0.so.1; done'
# → 세 개 모두 240a423bb228e8f8927a7e456af277bf89fb0b3d00efdc7291d0607eebf6a7ae

# cache-clear 심볼 감사 — 반드시 -W (없으면 심볼명 잘려 전부 false negative)
readelf -W --dyn-syms libWPEWebKit-2.0.so.1.3.5 | grep -E 'clear_cache|data_manager'
# → webkit_website_data_manager_clear 있음 / webkit_web_context_clear_cache 없음 /
#   webkit_web_context_get_website_data_manager 없음 / network_session_get_website_data_manager 있음

# footprint OS guard
grep -n 'USE(SYSTEM_MALLOC)' Source/WTF/wtf/generic/MemoryFootprintGeneric.cpp
# → #if !USE(SYSTEM_MALLOC) && (OS(LINUX) || OS(FREEBSD))  — QNX는 malloc 무관 탈락
```
