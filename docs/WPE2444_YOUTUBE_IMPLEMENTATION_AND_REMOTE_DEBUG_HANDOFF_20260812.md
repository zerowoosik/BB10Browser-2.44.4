# WPE 2.44.4 / Q20 YouTube·HTML5 영상 구현 및 원격 디버깅 인수인계

- 작성일: 2026-08-12 KST
- 대상 프로젝트: `BB10Browser44`
- 대상 단말: BlackBerry Q20 / BB10 10.3.3 rooted 환경
- 엔진: WPE WebKit 2.44.4, QNX ARM32
- 문서 성격: 지금까지의 구현·실험·실패 원인·원격 조작 방법을 다음 작업자가 그대로 이어갈 수 있게 고정한 인수인계
- 이 문서 작성 과정에서는 소스, BAR, 단말 설정을 변경하지 않았다.

## 1. 가장 짧은 결론

현재 상태를 “YouTube가 완성됐다”고 판정하면 안 된다.

확인된 사실은 다음과 같다.

1. `ENABLE_VIDEO`, `ENABLE_WEB_AUDIO`, MediaSource 지원은 엔진에 들어갔다.
2. 표준 `<video>`와 WebCore가 재생 생명주기와 DOM control을 소유한다.
3. 영구 JavaScript 재생 브릿지와 앱 위 별도 영상 overlay는 현재 경로에서 꺼져 있다.
4. Q20의 하드웨어 `mm-renderer`가 H.264/AAC를 디코드하고 QNX Screen 영상 창에 실제 frame을 게시한다.
5. B250 Debug의 로컬 `720x720@30` 반복 영상에서는 6초당 약 179회, 약 29.7~30.7 posts/s가 반복 관측됐다.
6. 그러나 사용자가 본 화면은 흰색이었다. 즉 “디코딩과 Screen frame 게시”는 통과했지만 “그 frame이 WPE 페이지 안에서 보이도록 합성”하는 단계는 실패했다.
7. 30fps 수치는 화면에 보인 video fps가 아니라 하부 Screen 창의 실제 post 수치다. 흰 화면인 상태에서는 30fps 영상 표시 성공으로 승격할 수 없다.
8. 60fps, YouTube 광고→본영상 전환, 장시간 YouTube 생존은 통과하지 못했다.

현재 단말은 실패 후보 B250이 아니라 안정 기준선인 B248 Debug/Release `1.0.0.248`이 설치돼 있고, B248 Release가 전면 실행 중이다. B248도 영상 표시 완성판은 아니며, 일반 브라우징과 미디어 생명주기 안정성을 보존하기 위한 복귀 기준선이다.

## 2. 상태 판정표

| 항목 | 판정 | 확인 내용 |
|---|---|---|
| YouTube 페이지 열기·검색 | 가능 | 모바일 YouTube 문서와 player DOM까지 진입 가능 |
| 표준 `<video>` API | 부분 완료 | WebCore 소유, play/pause/seek/EOS 경로 구현 |
| H.264/AAC 선택 | 완료 | VP9/AV1 대신 Q20에서 처리 가능한 H.264/AAC 정책 적용 |
| H.264 하드웨어 디코드 | 완료 | QNX `mm-renderer`와 Screen post 증가로 확인 |
| audio 출력 | 부분 완료 | 사용자가 YouTube에서 소리를 실제 확인했지만 모든 전환/장시간 gate는 미통과 |
| 720x720@30 frame 생산 | 완료 | B250 로컬 반복 fixture에서 약 30 Screen posts/s |
| 영상이 DOM 위치에서 보임 | 실패 | B250에서 소리·post는 진행됐지만 화면은 흰색 |
| 일반 DOM control과 영상 동시 표시 | 미검증 | 합성 실패 때문에 최종 시각 gate를 수행할 수 없음 |
| 스크롤·크기 변경·전체화면 | 부분 구현 | geometry 전달과 intrinsic/fullscreen 지원은 있으나 영상 표시 완료 전이라 최종 통과 아님 |
| YouTube 광고→본영상 | 실패/미완료 | 과거 멈춤·오류·engine stopped가 있었고 현재 구조의 완전 통과 증거 없음 |
| 30fps 체감 표시 | 미검증 | Screen post와 실제 visible frame을 동일시하지 않음 |
| 60fps 표시 | 미검증 | 성공 판정 가능한 실제 visible frame 증거 없음 |
| 20분 YouTube 안정성 | 미검증 | 로컬 fixture 생존과 실제 YouTube 생존을 분리해야 함 |
| JavaScript playback bridge | 꺼짐 | 현재 E26~E32 계약에서 `javascript_playback_bridge=off` |
| 앱 별도 영상 overlay | 꺼짐 | 현재 엔진 계약에서 `app_overlay=off` |

## 3. 현재 설치·산출물 기준선

### 3.1 단말 상태

2026-08-12 문서 작성 중 Windows→USB 경유 읽기 전용 확인 결과:

- 실행 package DName: `com.example.BB10Browser44.testRel_10Browser44d41af1d8`
- UI, `WPEWebProcess`, `WPENetworkProcess` 모두 생존
- 전면 앱: B248 Release
- 밝기: `CurrentBrightness:n:14.886`
- `keep-awake=on`
- 시작 페이지: `https://m.naver.com/`
- `test-auto-start-url=off`
- `app-diagnostics=off`
- 단말 여유 저장공간: 약 2.6GB

B248 Debug와 Release는 모두 설치돼 있다. Release와 Debug의 기능 설정은 같고, 진단 기능만 Debug에서 허용하는 정책이다.

### 3.2 B248 기준선

| 항목 | Debug | Release |
|---|---|---|
| 파일 | `BB10Browser44-WPE2444-B248-E31QnxMediaEOSLifetimeR1-Debug-Rooted.bar` | `BB10Browser44-WPE2444-B248-E31QnxMediaEOSLifetimeR1-Release-Rooted.bar` |
| BAR SHA-256 | `328892674332849fa86538967af9fc6b260d473e93cfdb6a89c251b62bd72239` | `f5f6d88d2530d0e6c03d33bd18fa97e8d559303c563b0052ac77f7095c365514` |
| packaged engine SHA-256 | `2cb4da4fd89748eda3ab54345d27b85eca7e9c0d243773cdb3482b01625d926b` | 동일 |
| entry SHA-256 | `7aab1daa0afd4a2a1d2b9fa5f2ad37efcc44c73fe89e4aee8ff0986ca5c1b754` | `1afc144be93352fac34eb8e426fb76dec5efad2308872ac7dc3f34f0bd2e97bf` |
| settings SHA-256 | `5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c` | 동일 |
| app commit | `8f0dd65a1955d86f5f093a4f9e66910ac3c203ac` | 동일 |
| hole composition | `source-over` | 동일 |

E31의 Docker 보존용 unstripped engine SHA-256은 `6418ec057a8099c378f0391089ef4dc4a68dd90cac5b74434727b54f4ba4b133`이다. BAR 안의 packaged engine은 strip 후 바이트이므로 위 값과 다르다.

### 3.3 B250/E32 실패 후보

B250 Debug는 설치·시험했으나 흰 화면으로 NO-GO 판정했다. B250 Release는 빌드만 했고 단말에는 설치하지 않았다. 단말로 전송했던 B250 BAR는 설치 시험 후 정확한 파일명으로 삭제했고, Windows의 BAR와 Docker source/build/artifact volume은 보존했다.

| 항목 | Debug | Release |
|---|---|---|
| 파일 | `BB10Browser44-WPE2444-B250-E32QnxNativeMediaAlphaClearR1-Debug-Rooted.bar` | `BB10Browser44-WPE2444-B250-E32QnxNativeMediaAlphaClearR1-Release-Rooted.bar` |
| BAR SHA-256 | `eacfd86c44845cf08ccea83445817e9738026f9910f12ee7d58ec1c3a9f28d20` | `d3a948dff2cc06fbe63816e25af11f4b970a8b157553f84e224acbbb5b99ae98` |
| packaged engine SHA-256 | `b1cd7b09c04c2d15bd9915c4ec1bcf96dd15c537cfcb167b93b563e4a05232c1` | 동일 |
| entry SHA-256 | `7aab1daa0afd4a2a1d2b9fa5f2ad37efcc44c73fe89e4aee8ff0986ca5c1b754` | `1afc144be93352fac34eb8e426fb76dec5efad2308872ac7dc3f34f0bd2e97bf` |
| settings SHA-256 | `5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c` | 동일 |
| app commit | `c99bcf9a3d1cba0c4f234ddea8c84752f1f68b4c` | 동일 |
| alpha knob | `BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR=1` | 동일 |

E32 unstripped engine SHA-256은 `304a2ae43560bd1cdcc62c0f0a7505e0767fe61a57abd6a4103cf1f220258422`이다.

E32는 전체 엔진을 다시 컴파일하지 않았다. 변경된 WebKit unified object 하나만 컴파일하고 최종 WebKit을 다시 링크했다.

- 변경 object: `UnifiedSource-50d0d8dd-12.cpp.o`
- 다른 object compile: 0
- 최종 link 소요: 63초
- PGO use 상태: E31에서 유지
- ABI/NEEDED/dynamic symbol delta: 없음

초기 E32 relink 때 Ninja build edge의 `|`/`||` 뒤 implicit·order-only dependency까지 linker response file에 넣어 JavaScriptCore/WebCore object가 중복 입력되고 multiple-definition 오류가 발생했다. response file을 explicit input까지만 자르고 중복 `.o` 검사까지 추가한 뒤 동일 object를 재사용해 정상 링크했다. 이는 미디어 런타임 실패와는 별개의 빌드 도구 오류다.

## 4. 현재 미디어 구조

현재 경로는 초기의 앱 JavaScript 브릿지가 아니라 다음 구조다.

```text
웹 페이지의 표준 <video> / YouTube player DOM
  → WebCore HTMLMediaElement
    → MediaPlayerPrivateHolePunch (QNX backend)
      → H.264/AAC progressive 입력
        → QNX mm-renderer 하드웨어 디코드·A/V 동기화
          → QNX Screen native child video window

동시에:
WebCore/TextureMapper가 video DOM 위치를 계산
  → /dev/shmem geometry record
    → BB10 앱이 native video window 위치·크기·가시성을 동기화

WPE 페이지 surface
  → video 사각형의 alpha를 0으로 만드는 hole-punch를 그림
    → 아래 native video window가 그 구멍을 통해 보여야 함
```

핵심은 `mm-renderer`가 영상을 별도 창으로 재생하더라도 재생 소유자는 표준 `HTMLMediaElement`이고, 앱이 URL을 가로채 별도 player를 조작하는 영구 JavaScript 브릿지는 없다는 점이다. 다만 실제 pixel은 TextureMapper texture로 upload되는 것이 아니라 QNX Screen child window에서 나오므로, 정상 동작하려면 WPE 위 surface의 alpha hole이 끝까지 보존돼야 한다.

현재 relevant runtime 값은 다음과 같다.

```text
media-playback=on
media-autoplay=on
media-source=auto
media-video-frame-pacing=on
media-video-frame-ms=16
media-video-frame-coalescing=off
media-video-max-lateness-ms=250
media-video-codec-policy=h264-only
youtube-mobile-mode=on
```

BAR descriptor의 핵심 환경은 다음 계열이다.

```text
BB10_WPE_GSTREAMER_DOM_MEDIA=0
BB10_WPE_E26_STANDARD_HTML_VIDEO=1
BB10_WPE_E26_NATIVE_UNDERLAY=1
BB10_WPE_QNX_HOLE_COMPOSITION=source-over
```

B250에만 다음 값이 추가됐다.

```text
BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR=1
```

주의할 점:

- `USE_QNX_OPENMAX_VIDEO`라는 compile option 이름이 일부 E26 소스에 남아 있지만 E26 backend의 실체는 OpenMAX가 아니라 QNX `mm-renderer`다. 증분 ABI 활성 bit를 재사용한 역사적 이름이다.
- `media-openmax-*` 설정 행도 이전 실험과 rollback을 위해 남아 있다. 현재 B248의 active video backend가 OpenMAX TextureMapper라는 뜻이 아니다.
- GStreamer runtime과 직렬화된 QNX audio plugin은 package에 포함되지만 `BB10_WPE_GSTREAMER_DOM_MEDIA=0`이므로 현재 standard video의 active 경로는 GStreamer CPU TextureMapper가 아니다.
- MediaSource는 compile돼 있고 사이트별 `auto` 정책을 사용한다. Q20이 처리할 수 없는 VP9/AV1 선택을 막기 위해 capability, regular media, MSE 응답을 H.264 정책에 맞췄다.

## 5. 구현·실험 연혁

### 5.1 E6 / B176~B189: 앱 QNX 하드웨어 미디어 브릿지

최초 실사용 후보는 앱에 `media_qnx.c`를 추가하고 `mm-renderer`를 직접 제어했다.

- 앱 JavaScript integration이 media URL을 관찰했다.
- YouTube URL을 bounded RAM download로 회수했다.
- 앱이 QNX Screen video plane 위치를 조절했다.
- `mm-renderer`가 디코드·audio·video output을 맡았다.

장점은 Q20 하드웨어 경로에서 영상과 소리를 빠르게 확인할 수 있었다는 점이다. 단점은 사이트의 표준 `<video>` 생명주기와 앱 player가 분리되고, 스크롤할 때 DOM과 native plane의 이동 시점이 달라 겹침과 지연이 눈에 띄었다는 점이다. 사용자가 “별도 브릿지 요령이 아니라 일반 브라우저처럼”을 요구했으므로 최종 구조로 채택하지 않았다.

### 5.2 E9 / B200~B202: WebCore native `mm-renderer`

재생 소유권을 WebCore의 `MediaPlayerPrivateHolePunch`로 옮겼다.

- standard `HTMLMediaElement`가 preload/play/pause/seek를 소유
- `mm-renderer`가 H.264/AAC 디코드
- TextureMapper geometry를 shared memory로 앱에 전달
- JavaScript playback bridge off

native video plane을 WPE opaque RGBX surface 위에 두면 영상은 보일 수 있지만 DOM control·텍스트·overlay보다 위에 떠 버린다. 아래에 두면 WPE surface가 불투명해서 흰 화면이 됐다. B202 source-color 실험도 안정적인 해법이 되지 못해 되돌렸다.

### 5.3 B203~B218 / E21: GStreamer DOM texture 경로

일반 브라우저와 가장 유사하게 decoder frame을 TextureMapper로 합성하는 GStreamer DOM 경로를 포팅했다.

- `webkitvideosink` 계열 frame을 TextureMapper로 전달
- QNX QSA용 `libgstqnxaudio.so` 추가
- 앱 overlay off, JavaScript playback bridge off
- H.264 우선 정책 추가
- frame callback coalescing과 compositor scheduling 실험
- E21에서 종료 중 raw player pointer를 잡고 있던 compositor callback을 `WeakPtr`와 shutdown guard로 보호

이 경로는 DOM 합성 구조는 맞지만 Q20에서 CPU upload, main/compositor loop, callback lifetime과 발열 부담이 컸다. 실제 재생에서는 낮은 frame rate, audio-only/white, 전환 crash가 반복돼 최종 경로로 채택하지 않았다.

### 5.4 E22: Q20 OpenMAX/EGL 하드웨어 능력 probe

엔진 외부의 작은 probe로 Q20의 OpenMAX decode, EGLImage, Screen/GL 연결 가능성을 조사했다. 이 단계는 “하드웨어 decoder가 있는가”와 “브라우저 DOM 합성이 완성됐는가”를 분리하기 위한 시험이었다.

하드웨어 H.264 decode 가능성은 확인했지만, 이것만으로 WPE TextureMapper의 실제 화면 표시와 안전한 buffer lifetime이 보장되지는 않았다.

### 5.5 E23~E25 / B224~B234: OpenMAX frame→TextureMapper

decoder frame을 TextureMapper에 직접 올리는 정석 DOM 합성 후보를 구현했다.

- direct MP4 routing과 untyped source 처리
- readiness와 frame metadata 수정
- EGL/texture upload
- frame sync A/B
- compositor pump
- PTS clock
- compositor priority
- heartbeat와 frame-arrival kick
- decoded/scheduled/uploaded/late-dropped/coalesced/posts/callback 통계

B233/E24와 E25/B234 로그 분석에서 실제 uploaded/display scheduling 경로가 대략 20~23fps 상한에 머물렀다. frame 복제나 로그 수치 조작 없이 29fps 이상을 요구했기 때문에 NO-GO였다. 메인 loop를 우회하는 별도 GL context/video compositor thread는 QNX fence와 buffer ownership 증거가 부족해 추가 엔진 빌드 전에 중단했다.

### 5.6 E26 / B235~B240: 표준 `<video>` + QNX native underlay

화질과 하드웨어 decode를 우선해 E9의 `mm-renderer` backend를 복원하되, 표준 WebCore 경로와 underlay 계약을 명확히 했다.

- `html-media-element=webcore-standard`
- `decoder=mm-renderer-hardware`
- `composition=screen-underlay-rgba-site`
- `geometry=texturemapper-shmem`
- JavaScript playback bridge off
- app overlay off
- H.264/AAC/MP3 allowlist
- 최대 목표 720x720, 30~60fps 후보
- 192MB bounded `/dev/shmem` progressive fallback
- intrinsic aspect ratio와 fullscreen 지원
- actual Screen post 진단 추가

B236~B238은 controls, underlay visibility, YouTube style 간섭을 정리했다. B239는 QNX audio teardown을 직렬화하고 autoplay를 켰다. B240은 YouTube MediaSource/progressive hybrid를 rollback 가능한 정책으로 만들었다.

### 5.7 E27~E31 / B241~B248: crash와 EOS 안정화

#### E27 / B241: GL resource delete

YouTube 광고→본영상 전환 때 compositor의 EGL context가 사라진 뒤 `BitmapTexture` destructor가 `glDelete*`를 호출하면 GL entry point resolution 중 abort할 수 있었다.

수정:

- 현재 GL context가 없으면 texture/FBO/renderbuffer ID를 queue에 보관
- 다음 valid compositor context에서 delete
- texture budget accounting도 실제 delete 시점까지 유지

#### E28 / B242: H.264 capability 일관성

단순 decoder rank만 조절하지 않고 다음 세 경로의 응답을 H.264-only 정책으로 맞췄다.

- 일반 media `supportsType`
- MSE `supportsType`
- MediaCapabilities decoding info

VP9/AV1을 선택했다가 Q20에서 재생 불가·software 부담으로 넘어가는 것을 막는 목적이다.

#### E29 / B243: EOS lifecycle

- HTML media `ended` 상태 반영
- loop 시 seek/resume
- 마지막 frame 유지
- source transition 시 renderer 재구성
- renderer error 로그

#### E30 / B244~B246: EOS 뒤 renderer 재생성·YouTube progressive

ended renderer에 seek만 호출하면 성공처럼 반환돼도 실제 재생이 재개되지 않는 사례를 처리했다.

- EOS 뒤 다음 timer tick에서 renderer context를 재생성
- local media input 유지
- replay/source 전환에 새 renderer 사용
- B245/B246에서 YouTube document-start MediaSource capability를 더 일찍 gate해 H.264 progressive 선택을 유도

#### E31 / B248: EOS reentrant lifetime

non-loop EOS 알림 중 상위 player callback이 backend를 파괴할 수 있는데, timer callback이 그 뒤의 member에 접근하는 use-after-free 위험이 있었다.

`pollRenderer()` callback 진입 동안 `Ref protectedThis { *this };`를 잡아 반환 전까지 backend lifetime을 보장했다. B248은 이 안정화까지 포함한 현재 복귀 기준선이다.

### 5.8 B247/B249: QNX source-color hole 실험

`source-over` 대신 Screen source-color transparency로 직접 hole을 만들 수 있는지 시험했다. B249의 RGBX/source-color 조합은 Q20에서 buffer 생성 단계부터 실패했다.

```text
screen_create_window_buffers failed errno=25 Inappropriate I/O control operation
GATE6_WINDOW_INIT_FAIL step=create-buffers
```

따라서 현재 Q20 driver에서 동일한 `SCREEN_TRANSPARENCY_SOURCE_COLOR` + RGBX 조합은 재시도할 가치가 없다.

### 5.9 E32 / B250: 최종 framebuffer alpha clear

E26의 hole이 중간 TextureMapper 단계에서 만들어져도 QNX `ThreadedCompositor`가 최종 framebuffer를 `glClearColor(1,1,1,1)`로 지우면 아래 video가 가려질 수 있다는 가설을 시험했다.

B250에서는 명시적 환경 값이 있을 때만 최종 clear를 transparent로 바꿨다.

```text
기본: glClearColor(1, 1, 1, 1)
B250: glClearColor(0, 0, 0, 0)
```

검증 결과:

- UI/Web/Network에 환경 값이 실제 전달됨
- QNX native media child window 생성됨
- 로컬 720x720@30 영상이 약 30 Screen posts/s로 반복 재생됨
- WebProcess/NetworkProcess/UI가 controlled fixture 동안 생존
- 사용자가 본 영상 위치는 계속 흰색

결론은 “최종 clear 한 곳만 고치면 된다”는 가설이 틀렸다는 것이다. decoder나 frame 생산이 실패한 것은 아니며, alpha가 intermediate surface에서 최종 Screen composition까지 전달되는 경로 중 다른 지점이 아직 불투명하다.

## 6. 흰 화면 원인 분석

### 6.1 이미 배제한 원인

다음은 B250 로컬 fixture 증거로 주원인에서 배제할 수 있다.

- YouTube CDN/network만의 문제: 영상은 단말 loopback HTTP fixture였다.
- H.264 decoder 미작동: `mm-renderer` Screen post가 지속 증가했다.
- frame timer 완전 정지: 약 30 posts/s가 반복됐다.
- B250 환경 knob 미전달: `pidin -p <PID> env`로 UI/Web/Network 모두 확인했다.
- UI/Web/Network 즉시 crash: controlled fixture 동안 세 process가 생존했다.

### 6.2 아직 확정하지 못한 경계

가능성이 높은 순서대로 확인해야 할 경계는 다음과 같다.

1. WebCore가 video 사각형에 alpha 0을 그렸지만 intermediate TextureMapper FBO를 상위 target에 `source-over`로 올리는 과정에서 destination alpha 1이 유지되는 경우
2. 최종 WPE site window가 RGBA8888이어도 Screen window transparency/property가 opaque로 취급되는 경우
3. video child보다 위에 있는 다른 WPE/white child window가 hole을 다시 덮는 경우
4. hole geometry와 native video destination geometry가 서로 다른 좌표계·clip·scale을 쓰는 경우
5. native video window가 post는 하지만 기대한 group/z-order/visibility로 합성되지 않는 경우

B250은 1번 후보 중 “최종 framebuffer 최초 clear”만 바꿨다. 흰 화면이 유지됐으므로 1번 전체를 배제한 것이 아니라 clear 이외의 blend/composite pass를 계속 봐야 한다.

`GATE10_MEDIA_SCREEN_METRICS`의 `fully_visible_ms=0`도 주의해서 해석해야 한다. 위에 RGBA site window가 존재하면 Screen window tree 기준으로 완전히 노출되지 않았다고 집계될 수 있으며, 그 위 window에 실제 alpha hole이 있는지는 이 수치가 판정하지 못한다.

### 6.3 절차상 잘못한 부분

B250에서 사용자가 “흰 화면”이라고 확인한 직후 B248로 너무 빨리 복귀했다. 사용 가능한 브라우저를 보존하려는 의도였지만, 이 시점에는 다음 증거를 먼저 수집했어야 했다.

- B250을 그대로 유지한 상태의 전체 Screen window tree
- 각 window의 group, ID, pixel format, transparency, z-order, visible, source/destination geometry
- video hole 중앙 pixel의 intermediate/final alpha
- playback 전·중·후 window 생성 순서
- 흰 화면과 post counter가 같은 시간축에서 겹치는지

즉 B250 rollback 자체가 잘못이라기보다 “원인 경계를 좁히기 전에 rollback한 순서”가 잘못이었다. B250 BAR와 E32 Docker volume은 보존돼 있으므로 엔진을 다시 빌드하지 않고 Debug를 재설치해 이 증거를 이어서 수집할 수 있다.

## 7. crash·engine stopped에 대해 수정한 내용

지금까지 서로 다른 crash 원인을 하나로 취급하지 않고 다음처럼 분리했다.

| 원인 | 수정 | 상태 |
|---|---|---|
| compositor callback이 종료 중 raw player pointer 보유 | E21 `WeakPtr` + shutdown guard | 코드상 수정 완료 |
| EGL context 없이 `glDelete*` | E27 deferred GL delete queue | 코드상 수정 완료 |
| QNX audio teardown 경합 | B239 직렬화된 audio teardown | 코드상 수정 완료 |
| EOS 후 ended renderer 재사용 | E30 다음 tick renderer recreate | 코드상 수정 완료 |
| non-loop EOS callback 중 backend 재진입 파괴 | E31 callback self `Ref` | 코드상 수정 완료 |
| YouTube 광고→본영상 전체 흐름 | 위 수정만으로 완전 통과하지 못함 | 미해결/미검증 |
| 흰 화면 | E32 final clear만으로 해결되지 않음 | 미해결 |

로컬 반복 fixture가 생존했다고 해서 실제 YouTube의 광고, MSE/progressive 전환, source 교체, player DOM 교체까지 안전하다고 판정하면 안 된다.

## 8. 실제 디버깅·검증 방식

### 8.1 BAR 정적 감사

모든 후보는 설치 전에 다음을 provenance와 BAR 내부에서 대조했다.

- BuildId와 Debug/Release flavor
- app commit
- BAR SHA-256
- app entry SHA-256
- engine SHA-256
- settings SHA-256와 byte 수
- required engine marker
- ELF `NEEDED` dependency와 누락 library
- Debug/Release 기능 설정 동일성
- JavaScript bridge/app overlay off 계약

Debug에만 verbose Screen post와 Web/Network stderr 진단을 허용하고 Release의 기능 knob는 동일하게 유지했다.

### 8.2 로컬 표준 영상 fixture

YouTube 변수를 제거하기 위해 Q20 자체에서 byte-range HTTP server를 실행했다.

```text
/base/usr/bin/python3.2 \
  /var/tmp/bb10browser44-range-http-18224.py \
  /var/tmp/bb10browser44-e26-fixtures 18226
```

주요 fixture:

- `http://127.0.0.1:18226/b246-hardcoded-video-30.html`
- 720x720 H.264 30fps, `<video controls autoplay muted loop>`
- `e26-standard-video-controls-test-r3.html`

`b246-hardcoded-video-30.html`은 끊기지 않는 연속 frame 관찰에 사용했다. controls test r3는 play→pause→seek→resume→resize/scroll을 자동 수행하지만 자체 단계에서 pause되며 38 posts 정도에서 멈춘 사례가 있어 연속 fps 시각 판정에는 사용하지 않았다.

loopback fixture의 목적:

- 인터넷 속도, CDN, 광고, codec adaptive selection 배제
- HTTP Range 요청과 native renderer 입력은 유지
- 같은 source로 build 간 반복 비교
- decoded 수가 아니라 실제 QNX Screen `posts_delta/posts_total/fps_milli` 확인

사용한 Debug marker 형식:

```text
GATE10_MEDIA_SCREEN_METRICS
window=...
posts_delta=...
posts_total=...
interval_ms=...
fps_milli=...
visible_ms=...
fully_visible_ms=...
reason=...
contract=actual-screen-post-e26-r1
```

B250에서 관측한 반복 구간은 약 29.7, 30.7, 29.9, 30.0, 29.7 posts/s였고 6초 loop당 약 179 posts였다. 이는 decoder callback 수가 아니라 Screen window post counter 기반이다. 다만 underlay 구조라 TextureMapper uploaded frame 수는 아니며, 실제 화면은 흰색이었으므로 최종 visible fps로 사용하지 않는다.

### 8.3 표준 DOM/YouTube 상태 probe

Debug UI process에 one-shot `pdebug`와 `ntoarm-gdb`를 연결한 probe를 사용했다.

- 실행 중 exact UI PID와 app mapping base 확인
- staging entry의 symbol offset과 GOT relocation을 `ntoarm-nm`/`ntoarm-readelf`로 계산
- `pdebug -1 <port>`를 한 번만 실행
- GDB attach 후 read-only media state JavaScript를 WebKit evaluate adapter로 전달
- `<video>` 존재, paused, readyState, networkState, error code, currentTime, duration, currentSrc, MediaSource type, YouTube player state 수집
- 즉시 detach하고 UI/Web/Network PID가 전후 동일한지 확인
- one-shot pdebug가 스스로 종료됐는지 확인

B244 이후 생성기는 `js-play` action을 제거하고 `js-probe`만 허용했다. 재생은 사용자의 표준 player click 또는 autoplay가 소유하며, GDB probe가 player를 강제로 재생시키는 영구 우회 경로가 아니다. 초기 B218 진단에서만 `playVideo()/click()/video.play()`를 호출하는 일회성 원인 확인 action을 사용했다.

이 방식은 production code에 JavaScript bridge를 설치하는 것과 다르지만, debugger가 UI process를 잠시 정지시키므로 fps/latency 측정 중에는 사용하지 않았다.

### 8.4 process·환경·로그

주요 read-only 수집:

```text
pidin ar
pidin -p <UI_PID> map
pidin -p <PID> env
cat /pps/services/backlight/display0/state
cat /proc/meminfo
df -h /accounts/1000/shared /accounts/1000/appdata
```

중요한 QNX 함정:

- 이 단말에서 `/proc/<PID>/environ`을 Linux처럼 읽어 환경을 판정하면 안 된다.
- B250 alpha knob는 `pidin -p <PID> env`로 확인했다.
- `head`, `tr`, `rmdir` 같은 일반 Unix command가 없거나 실행 불가인 경우가 있었다. device command는 QNX에 실제 존재하는 도구만 써야 한다.

로그 위치:

```text
/accounts/1000/shared/misc/BB10Browser44/debug.log
/accounts/1000/shared/misc/BB10Browser44/stderr.log
/dev/shmem/bb10browser44-timing.log
/dev/shmem/wpe-child-*.stderr.log
```

확인한 process는 UI, `WPEWebProcess.bin`, `WPENetworkProcess.bin` 세 종류다. “소리가 난다”만으로 WebProcess/video renderer가 정상이라고 판단하지 않고 각 PID 생존과 Screen post를 같이 봤다.

### 8.5 시각 판정

B250의 최종 흰 화면은 사용자가 단말을 직접 보고 확인했다. 당시 사용자가 screenshot을 찍지 말라고 명시했으므로 B250 판정용 screenshot은 수집하지 않았다.

따라서 B250에 대해 확정 가능한 시각 증거는 “사용자 관찰상 흰색”이고, 로그 증거는 “그 동안 native child가 약 30 posts/s”다. 두 증거가 함께 있어 decoder와 composition 문제를 분리할 수 있었다.

### 8.6 core dump 경계

과거 B214 core 하나는 사용자가 다음 범위로만 허용했다.

- Q20 단말→사용자 소유 Windows PC 복사 허용
- Mac이나 외부로 복사 금지

이 경계는 계속 지켜야 한다. core나 단말 private key를 Mac worktree, 채팅 작업 폴더, 외부 서비스에 옮기지 않는다.

## 9. 원격 접속과 단말 조작 방법

### 9.1 실제 경로

```text
Mac Codex
  → Windows OpenSSH
    → Windows PLINK/PSCP
      → USB Q20 root SSH
```

현재 Windows 기본 주소:

```text
WOOSIK@192.168.0.9
```

네트워크에 따라 사용자가 명시했을 때만 다음을 사용했다.

```text
Tailscale: WOOSIK@100.120.185.56
과거 LAN: WOOSIK@172.30.1.63
```

Mac→Windows:

```bash
ssh -i /Users/zerowoo6/blackberry/dev/bb10_build_ed25519 \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=accept-new \
  -o ConnectTimeout=10 \
  WOOSIK@192.168.0.9
```

Windows→Q20:

```powershell
$plink = 'C:\bb10dev\bb10ssh\putty\PLINK.EXE'
$pscp = 'C:\bb10dev\bb10ssh\putty\PSCP.EXE'
$key = 'C:\bb10dev\bb10ssh\private.ppk'

& $plink -batch -ssh root@169.254.0.1 -i $key `
  'echo DEVICE_SSH_OK; date; uname -a'
```

Q20 private key는 Windows에만 둔다.

### 9.2 원격 앱 실행

Windows에서 ASCII PPS payload를 만든다.

```text
@control
msg::launchApp
dat:json:{"dname":"<exact-DName>"}
id::<unique-request-id>
```

PSCP로 `/var/tmp`의 정확한 파일명에 전송하고 다음처럼 Navigator에 전달한다.

```sh
cat /var/tmp/<launch-file>.pps > /pps/system/navigator/control
```

실행 후 fixed sleep만 믿지 않고 `pidin ar`에서 exact DName, Web, Network 세 process를 확인한다. 설치 후에는 Debug 또는 Release를 즉시 전면 실행하고 `CurrentBrightness > 0`, `keep-awake=on`을 확인했다.

### 9.3 정상 종료

같은 DName의 entry PID만 정확히 찾아 `SIGTERM`을 보낸 뒤 자식이 모두 사라질 때까지 최대 15초 기다린다.

- `slay` 금지
- `pkill` 금지
- `kill -9`/SIGKILL 금지
- timeout이면 강제 종료하지 말고 test 실패 처리

반복 강제 종료는 KGSL/EGL context가 정리되지 않은 채 쌓일 수 있어 다음 미디어 시험을 오염시킨다.

### 9.4 BAR 설치와 전송 파일 정리

Windows의 `tools/windows/Install-Rooted.ps1`은 다음 순서다.

1. BAR filename을 안전한 문자로 검증
2. `/var/android/<exact-name>.bar`에 PSCP
3. `sud_install_package_2 -T 180` 실행
4. installer job에서 `result::success`, `progress::100` 확인
5. 설치 성공 여부와 관계없이 전송한 정확한 BAR만 삭제
6. symlink면 삭제 거부
7. 삭제 후 해당 exact path가 남지 않았는지 확인

wildcard로 `/var/android`를 지우지 않는다. 설치된 application data, cookie, login state도 미디어 build 전환 때문에 지우지 않는다.

### 9.5 settings 임시 변경

설정 A/B는 다음 규칙을 썼다.

1. shared `settings.conf`를 Windows로 회수
2. SHA-256 기록
3. candidate를 임시 filename으로 업로드
4. mode 확인 후 atomic `mv`
5. process 재시작
6. 시험 종료 후 같은 방식으로 원본 복원
7. 복원 hash 재확인

설정을 직접 덧붙여 누적하거나 전체 브라우저 data를 초기화하지 않는다.

### 9.6 화면·전원

- 자동화는 `CurrentBrightness`를 읽을 수 있지만 잠금 비밀번호 입력을 정상적인 자동 전제 조건으로 삼지 않는다.
- 화면이 켜지고 잠금이 풀린 상태에서 브라우저를 전면 실행한다.
- 새 BAR 설치를 위해 앱을 전환한 경우 설치 직후 다시 브라우저를 전면 실행한다.
- 화면이 꺼진 run은 fps/시각/상호작용 유효 표본이 아니다.

## 10. Windows 빌드 방식

### 10.1 소스와 작업 위치

- Mac 기준 프로젝트: `/Users/zerowoo6/blackberry/dev/BB10Browser44`
- 현재 media worktree: `/Users/zerowoo6/blackberry/dev/BB10Browser44/.codex-worktrees/e28-youtube`
- Windows app/build worktree: `C:\bb10dev\BB10Browser44-E30`
- Windows B233 보존 기준선: `C:\bb10dev\BB10Browser44-E10`

소스 수정은 Mac Git worktree에서 하고, direct `win` remote로 Windows project에 전달했다. NDK/Docker build와 BAR install은 Windows에서만 했다.

### 10.2 엔진 Docker volume 계보

엔진 단계마다 source/build/artifacts volume을 이전 단계에서 clone하고 immutable parent hash를 확인했다.

현재 중요한 volume:

```text
bb10browser-2444-source-e31-qnx-media-eos-lifetime-r1
bb10browser-2444-build-e31-qnx-media-eos-lifetime-r1
bb10browser-2444-artifacts-e31-qnx-media-eos-lifetime-r1

bb10browser-2444-source-e32-qnx-native-media-alpha-clear-r1
bb10browser-2444-build-e32-qnx-native-media-alpha-clear-r1
bb10browser-2444-artifacts-e32-qnx-native-media-alpha-clear-r1
```

Docker run은 `--network none`, read-only toolchain/dependency/profile mount, 별도 writable source/build/artifact volume을 썼다. E3 PGO-use profile도 유지했다.

### 10.3 앱-only와 엔진 build 구분

- settings/descriptor/policy만 바꾸는 후보는 기존 engine을 overlay해 Debug/Release BAR만 만들었다.
- WebCore/TextureMapper/ThreadedCompositor 변경은 엔진 build가 필요했다.
- E32처럼 translation unit 하나만 바뀌는 경우 전체 Ninja default target을 실행하지 않고 정확한 compile command와 final link command만 추출했다.
- 기능 설정은 Debug/Release 동일하고 diagnostics만 Debug에 넣었다.

## 11. 현재 단말에 남은 test fixture process

문서 작성 시 읽기 전용 snapshot에서 다음 로컬 HTTP fixture server가 아직 실행 중이었다.

| PID | process |
|---|---|
| `136728820` | `python3.2 -m http.server 18223` |
| `716677371` | `bozohttpd ... 127.0.0.1:18224` |
| `718938367` | `bozohttpd ... 127.0.0.1:18225` |
| `721436893` | `python3.2 ...range-http... 18226` |

이 문서 작업에서는 단말을 변경하지 않는다고 정했기 때문에 종료하거나 파일을 지우지 않았다. 다음 정리 때는 각 PID와 command line이 여전히 exact match인지 확인하고 정상 `SIGTERM`만 사용해야 한다. fixture directory를 지울 필요가 있다면 owner marker와 예상 파일을 검증한 뒤 exact 파일을 먼저 제거하고, QNX에 없는 `rmdir` 대신 안전 규칙에 맞는 exact `rm -r`만 사용한다.

## 12. 다음 원인 규명 순서

### 12.1 엔진 재빌드 없이 먼저 할 일

1. 보존된 B250 Debug BAR를 재감사한다.
2. B250 Debug를 재설치하고 즉시 전면 실행한다.
3. settings hash와 `BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR=1`을 `pidin env`로 재확인한다.
4. 연속 `b246-hardcoded-video-30.html`을 재생한다.
5. 흰 화면을 확인해도 즉시 rollback하지 않는다.
6. 재생 전·중·후 Screen window tree와 각 window property를 수집한다.
7. video child의 posts/fps와 위 WPE windows의 ID/group/format/transparency/z-order/geometry를 같은 시간축에 기록한다.
8. 사용자가 허용하면 screenshot을 한 장만 수집해 log timestamp와 맞춘다.
9. 증거를 다 수집한 뒤 B248로 복귀한다.

B250 BAR와 E32 engine이 이미 있으므로 이 단계에는 엔진 rebuild가 필요 없다.

### 12.2 한 번의 Debug 진단 build가 필요할 수 있는 단계

Screen property만으로 alpha 소실 지점을 확정할 수 없다면, 기능 변경 없이 Debug 진단만 추가한다.

- video hole 중심의 WebCore draw 직후 RGBA sample
- intermediate TextureMapper FBO 합성 직후 alpha sample
- final ThreadedCompositor swap 직전 alpha sample
- 적용된 blend mode와 `ShouldBlend` flag
- clip/transform 후 실제 hole rectangle
- site window buffer format와 alpha/transparency property

`glReadPixels`는 성능을 크게 방해할 수 있으므로 Debug에서 한 frame·한 pixel·한 번만 사용한다. 이 진단으로 alpha가 사라지는 정확한 pass가 확인되기 전에는 새로운 decoder, scheduler, codec, YouTube JavaScript 정책을 한꺼번에 바꾸지 않는다.

### 12.3 구현 GO 조건

다음 중 하나를 정확히 입증했을 때만 engine fix를 한다.

- video hole은 alpha 0이어야 하는데 intermediate FBO에서 alpha 1로 복원됨
- final framebuffer에는 alpha 0인데 Screen가 site window를 opaque로 취급함
- 다른 upper window가 hole을 덮음
- native child가 잘못된 group/z-order/geometry에 있음

원인이 확정되면 관련 수정만 모아 엔진 build 최대 한 번으로 처리하고 B248을 즉시 복귀 가능한 기준선으로 유지한다.

## 13. 최종 통과 기준

미디어 기능을 완료라고 부르려면 다음을 모두 충족해야 한다.

1. 별도 앱 영상창이나 JavaScript playback bridge 없이 표준 `<video>`가 DOM 안에서 보인다.
2. 720x404@30과 720x720@30 6초 fixture를 각각 3회 실행해 실제 visible frame이 매회 174/180 이상이다.
3. Screen post, 영상에 보인 frame, media time이 서로 일치한다.
4. pause/resume/seek/loop/resize/scroll/fullscreen과 standard controls가 동작한다.
5. YouTube 광고→본영상, source 교체, 일시정지·재개·탐색을 통과한다.
6. 20분 재생 중 UI/Web/Network가 생존하고 engine stopped, whiteout, A/V sync 이탈이 없다.
7. B248보다 발열·CPU·일반 browsing 안정성이 명백히 나빠지지 않는다.
8. 30fps 통과 후에만 같은 구조의 60fps를 별도 검증한다. 60fps는 평균 posts 수만으로 성공 처리하지 않는다.

## 14. 반복하면 안 되는 것

- source-color/RGBX의 동일 buffer-create 실패 조합 재시험
- decoded count나 Screen post만으로 visible 30/60fps 주장
- 흰 화면 직후 증거 수집 없이 즉시 rollback
- YouTube live 결과와 로컬 H.264 fixture 결과 혼합
- OpenMAX legacy knob가 있다는 이유만으로 current backend를 OpenMAX라고 해석
- GDB `js-play`를 production playback 해법으로 사용
- 하나의 engine build에 원인 미확정 decoder/scheduler/alpha/YouTube 정책을 모두 섞기
- `slay`, `pkill`, `kill -9`, QNX `rmdir`, 전체 data/cache 삭제
- 설치 후 `/var/android`에 전송 BAR 방치
- core나 Q20 private key를 Mac·외부로 복사

## 15. 관련 소스·스크립트

주요 엔진 패치:

- `tools/media/patch-wpe2444-qnx-gstreamer-compositor-lifetime-e21.sh`
- `tools/media/qnx-openmax-egl-probe.c`
- `tools/media/patch-wpe2444-qnx-openmax-texturemapper-e23.sh`
- `tools/media/patch-wpe2444-qnx-native-underlay-e26-r1.sh`
- `tools/media/patch-wpe2444-qnx-deferred-gl-delete-e27-r1.sh`
- `tools/media/patch-wpe2444-youtube-h264-policy-e28-r1.sh`
- `tools/media/patch-wpe2444-qnx-media-eos-lifecycle-e29-r1.sh`
- `tools/media/patch-wpe2444-qnx-media-renderer-recreate-e30-r1.sh`
- `tools/media/patch-wpe2444-qnx-media-eos-lifetime-e31-r1.sh`
- `tools/media/patch-wpe2444-qnx-native-media-alpha-clear-e32-r1.sh`

주요 build/package 도구:

- `tools/windows/Build-WPE2444E31QnxMediaEOSLifetimeEngine.ps1`
- `tools/windows/Finalize-WPE2444E31QnxMediaEOSLifetimeEngine.ps1`
- `tools/windows/Build-WPE2444B248QnxMediaEOSLifetimeBars.ps1`
- `tools/windows/Build-WPE2444E32QnxNativeMediaAlphaClearEngine.ps1`
- `tools/windows/Build-WPE2444B250QnxNativeMediaAlphaClearBars.ps1`
- `tools/windows/Install-Rooted.ps1`
- `tools/windows/Launch-Rooted.ps1`
- `tools/windows/Generate-WPE2444B244UiProbe.ps1`

fixture와 기존 방법 문서:

- `tools/media/e23/range_http_server.py`
- `tools/media/e23/e26-standard-video-controls-test.html`
- `docs/WPE2444_APP_TEST_METHODS_20260802.md`
- `docs/WPE2444_YOUTUBE_60FPS_FEASIBILITY_20260724.md`

## 16. 최종 인수인계 문장

B248은 일반 브라우징과 지금까지의 media crash 수정이 들어간 복귀 기준선이고, B250은 final alpha clear 가설을 검증했지만 “하드웨어 decoder와 30fps Screen post는 동작하고 WPE 위 surface 합성은 여전히 흰색”이라는 결과로 끝난 보존 후보다. 다음 작업은 새 codec이나 새 player를 추가하는 것이 아니라, B250을 재빌드 없이 다시 설치한 뒤 alpha가 WebCore hole→intermediate TextureMapper FBO→final WPE buffer→QNX Screen 중 정확히 어디서 사라지는지 한 단계씩 확정하는 것이다.
