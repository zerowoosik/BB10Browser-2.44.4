# WPE 2.44.4 작업 현황 및 커밋 인수인계

정리일: 2026-09-27. 대상: BB10Browser44 / BB10Browser_2444 / Q20.

이 문서는 8월 27일 작업 결과, 9월 7일 후속 실험 기록, 9월 27일 로컬 Git 상태를 대조한 결과다. 실기기 성능·설치·기능 수치는 당시 결과이며, 9월 27일에 기기를 다시 측정하거나 설치한 결과가 아니다.

## 1. 완료 범위

| 항목 | 완료한 작업 | 최종 상태 |
|---|---|---|
| 소스 정합성·정리 | 8월 Mac/Windows 소스 일치, 병합 완료 브랜치 정리, 임시 PS1/빌드 잔재 정리·보관 | 8월 정리 완료. 9월 후속 실험으로 앱·엔진에 각각 실험 브랜치가 추가돼 현재는 각 2개 브랜치 |
| 실제 사이트 측정 | 네이버·다음·YouTube·Telegram 로딩, 가능한 페이지의 1,440px 스크롤 검사 | 완료. Telegram 로그인 화면은 세로 스크롤 범위 없음 |
| 최적화 실험 | E34, B273, B274 font, B274 WebP, B275, B276/E35 등 6개 후보 비교 | 제품 기본값으로 채택한 후보 0개. B270/E33 유지 |
| YouTube·Telegram 검수 | 8월 B270 영상·Shorts·전체화면·스크롤 및 Telegram UI/Worker 검사 | 당시 사전 검사 6/6 통과 |
| 후속 호출 캐시 검사 | E35 엔진·Debug/Release BAR 빌드, 24회/29,065개 정확성 검사, Eden/Full GC 각 2회 | 정확성 검사 통과. 실페이지 전반의 속도 개선은 입증하지 못함 |
| 측정 도구 수정 | 이전 Debug 로그를 새 실행으로 오인하는 문제와 무효 Release 시간 집계 수정 | 커밋 완료. 앱 실험 브랜치에 보존, main에는 아직 미반영 |
| 설치·복구 | 성능 후보 비교 후 B270로 복구 | 마지막 실기기 기록(9월 7일)은 Debug/Release 모두 1.0.0.270, 원래 설정 복구 |
| GitHub 공개 | 로컬 커밋·Windows 동기화 이력 확인 | 이번 작업에서도 push하지 않음 |

진행한 분석·실험·복구는 완료됐지만, 사용자가 원한 실제 로딩 속도 향상은 아직 달성하지 못했다. 채택된 추가 최적화가 없으므로 제품 개선율을 새로 주장하지 않는다.

## 2. 후보별 측정 결과와 채택 여부

아래 퍼센트는 각 실험에서 기록된 기준 버전 대비 시간 변화다. 양수는 느려짐이다. 서로 다른 실험의 수치를 합산하지 않는다.

| 후보 | 전체 시간 변화 | 주요 결과 | 판정 |
|---|---:|---|---|
| B271/E34 clean O2 + section GC | +12.6% | 네이버 +25.1%, 다음 +31.9%, YouTube +2.3%, Telegram -5.0% | 폐기·B270 복구 |
| B273 로딩 중 BPS 대기 16→4 | +1.589% | YouTube +16.014%, Telegram +1.579% | 폐기·revert |
| B274 font observer 범위 축소 | +6.465% | YouTube +30.497%, Telegram +27.606% | 폐기·revert |
| B274 WebP subsampling | +5.478% | 네이버 +12.859%, 다음 +13.227% | 설정 복구 |
| B275 strong filter 비동기 상태 보정 | +3.645% | YouTube +9.639%, Telegram -2.142% | 폐기·revert |
| B276/E35 단일 대상 호출 캐시 | 전반적 개선 미입증 | 네이버 표본 편차 큼, 다음 후보가 기준 표본보다 느림 | 실험 브랜치 보존·기기 B270 복구 |

B275 ABBA의 기록된 사이트별 중앙값:

| 사이트 | B270 | B275 |
|---|---:|---:|
| 네이버 | 9,543 ms | 10,301.5 ms |
| 다음 | 14,794 ms | 14,740.5 ms |
| YouTube | 10,183 ms | 11,164.5 ms |
| Telegram | 7,538.5 ms | 7,377 ms |

ABBA는 버전·사이트당 2개 표본의 작은 비교다. B1 다음은 scroll probe 0, B1 YouTube는 memory attribution 누락이 있어 모든 검사에 통과한 표본 묶음으로 볼 수 없다. 위 수치는 기록된 시간의 요약이며 통계적으로 확정된 회귀율이나 실제 패널 표시 시간으로 해석하지 않는다. 후보를 승격할 근거가 부족해 B270을 유지했다.

E35의 네이버 유효 표본은 B270 3회/B276 2회, 다음은 B270 2회/B276 1회다. FCP와 native load를 수집했지만 실제 화면 표시 시각과 cover 제거 시각을 직접 측정한 값은 아니다. 상세 표와 제외 사유는 [9월 7일 결과](WPE2444_B276_E35_CALL_IC_RESULT_20260907.md)에 있다.

임의 스켈레톤을 표시하는 변경은 채택하지 않았다. 현재 보존된 B270의 커버는 실제 renderer ACK를 기다리는 경로다.

## 3. 실제로 남긴 측정 도구 개선

- `907c04171`: SiteTest를 Debug로 제한하고 실행 직전·수집 후 SESSION_START를 대조한다. 이전 세션 또는 여러 세션의 혼합 로그는 성공으로 인정하지 않는다.
- `fe1427555`: 무효 Release 결과의 시간·세대 값을 집계에서 비우고 제외 사유를 남긴다.
- `826be437b`: E35 실험의 측정 조건·유효성·도구 정보를 수집하는 집계 도구를 추가했다.

9월 기록상 정상/오염 로그 재현 5건, Release 사전 거부, privacy 9건, attribution 자체 검사 및 복구 후 Debug 실행 3회가 통과했다. 이 성과는 측정 신뢰성 개선이며 페이지 속도 개선과 구분한다. E35의 YouTube·Telegram 장기 회귀 검사는 수행되지 않았으므로 E35를 안정화 완료 엔진으로 분류하지 않는다.

## 4. 아직 남은 항목

1. 실제 로딩 속도 개선: 입증된 채택 후보가 없다. 첫 표시 전 render-tree/layout 비용을 원인별로 분리하는 계측이 다음 우선순위다.
2. TLS 인증서 오류 허용: 기존 보안 위험이 남아 있다. BB10 CA 호환성 영향 때문에 이번 실험에서 변경하지 않았다.
3. strong content filter 실패 후 재시도: 비동기 완료 전에 active 상태를 기록하는 문제가 남아 있다. B275는 측정상 악화와 검증 한계로 원복했다.
4. 실제 화면 노출: renderer ACK·cover hide·실제 패널 표시를 연결한 충분한 계측이 남아 있다. FCP/loadEvent만으로 해결됐다고 판단하지 않는다.
5. 측정 도구 수정의 main 반영: 현재 실험 브랜치에 커밋돼 있으며, 이번 문서 정리에서는 main 병합을 수행하지 않았다.

## 5. 9월 27일 Git 확인

새 문서 커밋 직전의 상태:

| 저장소 | 브랜치 | 커밋 | main 대비 | 상태 |
|---|---|---|---:|---|
| 앱 | main | `390f74f5e1c6883ebf406a942c4d9a40509cb679` | 기준 | B270 유지 |
| 앱 | codex/b276-call-ic | `51931eb2735b10887b8d215f1dbb1a9324d5649b` | 8개 추가 | 작업 트리 clean |
| 엔진 | main | `dd4bc713fbb1425f48857d9c37c10ede40cafd37` | 기준 | 기존 엔진 도구 |
| 엔진 | codex/e35-monomorphic-call-ic | `173512c38f0de92091c0438635878cf217881092` | 8개 추가 | 작업 트리 clean |

- 앱 후속 변경: 7개 파일, 470줄 추가/5줄 삭제. 패키징·측정 도구·문서 변경이며 `main.c`, `assets`, `config`, `Makefile`, `bar-descriptor.xml`은 main과 차이가 없다.
- 엔진 후속 변경: 8개 파일, 1,117줄 추가. E35 opt-in 패치·빌드·검증 도구 및 기록이다. 기본 엔진으로 승격되지 않았다.
- 9월 27일 GitHub 읽기 전용 조회 결과, `origin/main`은 `ba124e34008ce3c0c5fe1fc4e6a5305bd4d5d387`이고 GitHub에 `codex/b276-call-ic`는 없다.
- 새 문서 커밋 전 앱 main은 origin/main보다 164개, 앱 실험 브랜치는 172개 커밋 앞서며 원격에만 있는 커밋은 0개다.
- 두 저장소의 main 이후 변경은 `git diff --check`를 통과했다. 앱의 미공개 커밋 범위에 10 MiB 이상인 Git blob은 없다.
- 현재 로컬 `win/*` 추적 참조는 기존 앱/엔진 HEAD와 일치한다. Windows와 기기의 현재 상태를 이번 문서 작업에서 새로 조회한 것은 아니다.

이번 문서 정리 커밋은 앱의 현재 `codex/b276-call-ic`에 추가한다. 런타임 소스, 브랜치 병합·삭제, Windows 동기화, 빌드·설치 및 GitHub push는 수행하지 않는다. 엔진의 기존 변경은 모두 커밋돼 있으므로 추가 빈 커밋을 만들지 않는다.

## 6. Push 대상 구분

GitHub 앱 저장소: `https://github.com/zerowoosik/BB10Browser-2.44.4.git`.

기존 B270 main 이력을 공개할 때:

```bash
git -C /Users/zerowoo6/blackberry/dev/BB10Browser44 push origin main
```

후속 측정 도구·실험 기록과 이번 현황 문서를 별도 브랜치로 공개할 때:

```bash
git -C /Users/zerowoo6/blackberry/dev/BB10Browser44 push -u origin codex/b276-call-ic
```

두 명령은 대상이 다르다. `main`만 push하면 실험 브랜치의 측정 도구 수정과 이 문서는 포함되지 않는다. 위 명령은 안내이며 이번 작업에서는 실행하지 않았다.

엔진 저장소에는 Windows `win` remote만 설정돼 있다. GitHub remote는 없으며 이 앱 저장소 push로 별도 엔진 저장소의 커밋이 함께 올라가지는 않는다.

## 7. 근거와 로컬 산출물

- [B270/E33 원래 분석 및 E34 종료 기록](WPE2444_B270_E33_PERFORMANCE_HANDOFF_20260826.md)
- [B276/E35 후속 실험 및 측정 도구 결과](WPE2444_B276_E35_CALL_IC_RESULT_20260907.md)
- 엔진 기록: `BB10Browser_2444/docs/E35_MONOMORPHIC_CALL_IC_EXPERIMENT_20260907.md`
- 8월 상세 보고서·원시 ZIP·BAR의 로컬 보관 위치: `/Users/zerowoo6/Documents/Codex/2026-08-26/bb10-windows-build-users-zerowoo6-codex/artifacts/`

| 로컬 산출물 | SHA-256 |
|---|---|
| `causal-b270-b275-abba-valid-20260827.zip` | `84234bd9a91837ff4bd7b0cef943bc6f32836a8f8579b832c934c468726d42ab` |
| `b270-final-preflight-20260827.bundle.zip` | `cb5f88e844971db89a0a2ecdfd4f0e49421e7442c958651ef50b8f223f5898ce` |
| B270 E33 Release BAR | `542e16eb34c138cb8824adce354f1e101e77d02cb2c20891bf91442102fc6506` |

원시 로그·BAR는 로컬 보관물이며 이 문서 커밋에 포함되지 않는다. GitHub에 문서를 올려도 위 로컬 경로의 파일이 자동 공개되지는 않는다.
