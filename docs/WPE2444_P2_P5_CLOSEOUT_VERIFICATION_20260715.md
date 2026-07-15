# P2-P5 자동 작업 종료 보고서 검증 판정

작성일: 2026-07-15
검토 대상: `WPE2444_P2_P5_AUTOMATED_CLOSEOUT_20260715.md`
검증 방식: read-only — 로컬 git/소스, Windows named volume(docker ro mount), BAR 파일(certutil), 실기기(plink). 변경 없음.

---

## 1. 총평

**이전 라운드들과 질이 다르다. 핵심 주장을 전부 재현 검증했고 전부 사실이었다.**
SHA·크기·ABI·빌드 방식·기기 상태가 보고서와 일치한다. 방법론도 개선됐다 —
build truth를 cc1 probe로 게이트했고, ABBA 재현 실패를 정직하게 기본값에서 제외했고,
PGO를 가장하지 않았다.

발견된 문제는 **문구 오류 2건, 미설명 수치 1건, provenance 정리 1건**이고,
가장 중요한 부족한 점은 **합의된 실행 순서의 2·3번(cover-fcp, cache-clear 수리)이
이번 스코프에서 빠진 채 종료 선언이 된 것**이다.

## 2. 재현 검증 통과 항목

| 보고서 주장 | 검증 결과 |
|---|---|
| 앱 HEAD `d1d492e`, 엔진 HEAD `47dd414` | 일치 (앱은 보고서 커밋 `6e1eff1` 포함 +1) |
| 통합 unstripped DSO `6d353510…` / 60,295,852 bytes (-9.2%) | **일치** — `/artifacts/bootstrap/install/lib/` 사본 |
| P2 footprint 경로 정상 | **확인** — `_ZN3WTF15memoryFootprintEv`가 4바이트 stub → **172바이트 함수**(getenv opt-in 가드) 로 교체됨. P2 baseline·통합 양쪽 |
| cc1 `tune-cpu=cortex-a15` | **확인, 메커니즘 포함** — driver가 `BB10_WPE2444_TUNE_CPU` env를 `-Xclang -tune-cpu -Xclang cortex-a15`로 번역(driver:40-44). 검증 게이트가 cc1 probe 출력을 grep(bootstrap.sh:1879). **우리가 no-op을 증명한 뒤 요구한 정확히 그 방식** |
| gc-sections + ABI 불변 | **확인** — `-ffunction-sections` 1,636개 컴파일 라인 전부, link에 `--gc-sections`, `webkit_` export 786개 불변 |
| Release/Debug BAR SHA-256 | **둘 다 정확히 일치** (certutil) |
| 기기: settings.conf 존재, legacy `*.txt` 0개 | **확인** |
| 기기: 두 패키지 설치, Release 엔진 cksum `3486890688`/34,053,212 | **확인** |
| P5 PGO 불가 판정 | 우리의 선행 분석과 일치 (QNX profile runtime 부재) |
| Stage -1 계측 구현 | **확인** — `startup-timing` 노브, 파일별 prefault HIT/MISS+errno, `PAGE_TIMING` observer(진단 OFF에서 FCP/loadEvent 측정 가능), `/dev/shmem` 로그. **이전 라운드 P0-1/P0-3 요구를 실제로 해소** |

초기 tune probe가 플래그 없이 QNX 기본 `target-cpu=arm1022e`를 봤다는 결함 공개도
정직하다 — 검증식을 실제 빌드 플래그로 고친 뒤 재개한 절차가 올바르다.

## 3. 잘못된 점 (보고서 문구/수치)

### 3.1 "P2-P5 실험 키: 없음"은 문자 그대로는 거짓

settings.conf에 다음 키가 **존재한다** (값은 off):

```
memory-kill=off
memory-pressure-monitor=off
memory-pressure-trace=off
```

conf 헤더 주석("P2-P5 keys remain absent")도 같은 모순. 기능상 off와 동등하지만
진술은 부정확하다. "P2 키는 명시적 off로 고정"으로 교정할 것.

### 3.2 §5와 §6의 loadEvent 규모가 2.3~2.9배 차이 — 설명 없음

- §5 P3 매트릭스: loadEvent 32.5~41.5초
- §6 P4 비교: loadEvent 14.4~14.6초

둘 다 "P1 설정" 기준이라 명시돼 있는데 규모가 다르다. readback/트레이스 오버헤드,
측정 시간대, 사이트 상태 등 원인 각주가 없으면 §5 수치의 신뢰도를 평가할 수 없다.
(P3 제외 판정 자체는 ABBA 비재현+작업량 불일치가 근거라 영향 없음)

### 3.3 provenance 모호: 같은 크기, 다른 내용의 DSO 사본 2개

artifacts 볼륨 안:

```
60,295,852  8096c44f…  /artifacts/bootstrap/libWPEWebKit-2.0.so.1.3.5        ← 정체 불명
60,295,852  6d353510…  /artifacts/bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5  ← 보고서가 인용한 사본
66,408,484  d523de8e…  /artifacts/bootstrap/p4-baseline/…                     ← 비교용 baseline (정상)
```

최상위 사본(8096c44f)은 크기가 같은데 내용이 다르다. BAR 스테이징이 어느 사본을
집는지 명시하고, 스테일 사본은 삭제하거나 라벨할 것. (기기 cksum이 스테이징과 일치하므로
실제 배포물은 일관 — 위생 문제이지 사고는 아님)

### 3.4 사소

- "exports: 921"은 defined dynamic export 전체 수로 보임 — `webkit_` 접두사만은 786.
  표현 모호(오류 아님).
- 기기 프로세스 감사 "0개"는 보고 시점 기준 — 현재는 브라우저 실행 중(pidin 25줄).
  모순 아님, 시점 명시가 없을 뿐.

## 4. 부족한 점

### 4.1 cover-fcp 미구현 — 합의 순서 2번, 최대 체감 레버가 그대로 남음

- 페인트 폴링은 여전히 `!g_app_diagnostics_enabled`에서 return.
- 프로덕션 커버는 여전히 load-finished까지 유지: **새 수치로 FCP ~5.4s vs loadEvent ~14.4s,
  체감 갭 ~9초**(구 추정 7.5초보다 커짐).
- 아이러니: 이번에 생긴 `PAGE_TIMING` observer가 FCP 신호를 이미 앱에 전달하므로,
  커버 해제를 여기 연결하는 것이 이전 제안(폴링 분리)보다도 싸졌다.

### 4.2 cache-clear network-session fallback 미구현 — 그리고 더 중요해짐

- governor는 여전히 죽은 두 분기(`web_context_clear_cache` / `web_context_get_website_data_manager`)만 시도. ~15줄 수리 경로(엔진에 심볼 존재 + 앱이 `g_webkit_network_session` 보유)는 그대로 방치.
- **더 중요해진 이유**: P1 승자가 `jsc-ram=768`을 프로덕션 기본으로 채택했는데,
  memory-pressure-monitor/kill 모두 off → **WebKit측 backstop 전무 상태의 힙 상향이 기본값이 됐다.**
  실효 안전망은 free-RAM governor(suspend 680 / emergency 300)뿐이고 800MB cache-clear는 사문.

### 4.3 768 채택 + 관측 전부 off = 장기 거동을 볼 수단이 없음

P2를 opt-in으로 넣은 것 자체는 옳은 안전 판단. 다만 startup-timing=off,
memory-pressure-monitor=off인 프로덕션에서는 governor 발동 빈도·footprint 추이를
볼 수단이 없다. 권장: 실사용 중 1~2세션만 `memory-pressure-monitor=on`(+trace)으로
관측하고 끄는 주기적 점검.

### 4.4 P4 성능 비교는 2회 — smoke 수준

보고서도 인정함. 채택의 실질 근거는 크기 -9.2% + ABI 불변 + 비열화이고 이는 타당.
새 기준선에서 5회+ ABBA가 남은 숙제(FCP +1.2%가 오차인지 확정).

### 4.5 스코프 밖으로 남은 것 (보고서에 명시 없음)

- 터치 후보 4종: 물리 조작 필요 — 올바르게 보류됨 (사용자 A/B 몫)
- per-site 경량화(DCInside 모델), 스크롤 계측(tile miss/input latency): 미착수
- `jsc-regexp-jit=off`, `preconnect=off`가 P1 승자에 반영 — 그 근거(P0/P1 보고서)는
  이 문서 범위 밖이라 검증하지 않음

## 5. 다음 작업 제안 (우선순위)

1. **cover-fcp**: `PAGE_TIMING` FCP 신호를 커버 해제에 연결 (앱-only, 이제 폴링 분리도 불필요) — 체감 ~9초
2. **cache-clear 수리**: network-session getter 경유 fallback 추가 (~15줄) — 768 기본값의 안전망
3. 보고서 문구 교정 3건 (§3.1~3.3) + 스테일 DSO 사본 정리
4. 새 기준선 5회+ ABBA (B54 엔진, 진단 off, startup-timing on/off 분리)
5. 사용자 물리 A/B: 터치 4종 + 스크롤 체감
6. 주기 점검 프로필: memory-pressure-monitor 1세션 관측

## 6. 재현 명령 (이번 검증에서 새로 확인된 함정 포함)

```bash
# tune-cpu는 build.ninja에 안 보인다 — driver env 주입이므로.
# 감사는 ninja가 아니라 cc1 probe 산출물로:
grep -F '"-tune-cpu" "cortex-a15"' <artifact>/p4-tune-cc1.txt

# 같은 볼륨에 같은 크기·다른 SHA 사본이 있을 수 있다 — find -quit 금지, 전수 나열:
find /artifacts -name 'libWPEWebKit-2.0.so*' -type f -exec sh -c \
  'echo "$(stat -c %s "$1")  $(sha256sum "$1")"' _ {} \;

# footprint stub 여부는 심볼 크기로 즉판: 4바이트=stub, 172바이트=QNX 구현
readelf -Ws libWPEWebKit… | grep _ZN3WTF15memoryFootprintEv
```
