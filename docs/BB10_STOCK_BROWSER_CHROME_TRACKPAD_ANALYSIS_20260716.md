# BlackBerry 기본 브라우저 HTML Chrome 및 Q20 트랙패드 마우스 분석

- 작성일: 2026-07-16
- 대상 앱: `BB10Browser44` / WPE WebKit 2.44.4
- 참고 패키지: `/Users/zerowoo6/blackberry/dev/browser-10.3.3.16`
- 분석 범위: 기본 브라우저의 주소창·탭 UI 구조, BB10Browser44 재현 가능성, Q20 트랙패드 포인터 구현 경계
- 상태: 읽기 전용 분석 완료. 이 문서 작성 외 소스·빌드·기기 변경 없음

## 1. 결론

BlackBerry 10 기본 브라우저의 주소창·탭·메뉴 UI가 HTML/CSS/JavaScript로 만들어졌다는 판단은 맞다.

다만 방문한 웹사이트의 DOM에 주소창 HTML을 삽입한 구조는 아니다. 기본 브라우저는 다음 두 영역을 분리한다.

```text
OS weblauncher
├─ Chrome WebView (상위 Z-order)
│  ├─ 주소창
│  ├─ 탭 UI
│  ├─ 메뉴·설정
│  └─ 축소 mini-bar
│
│  window.setDiscardRects로 사이트 영역을 뚫음
│
└─ Site WebView (하위 Z-order)
   └─ 실제 웹사이트 렌더링과 입력 처리
```

따라서 다음과 같이 판단한다.

1. HTML/CSS로 주소창 UI를 새로 만드는 것은 가능하다.
2. 기본 브라우저의 HTML/JS를 그대로 복사해 BB10Browser44에서 실행하는 것은 불가능하다.
3. stock과 유사한 생산형 구조는 별도의 local-only HTML chrome View와 사이트 WPE View를 분리해야 한다.
4. 현재 BB10Browser44에서는 기존 네이티브 OpenGL overlay를 개선하는 방법이 가장 빠르고 안전하다.
5. 별도 HTML chrome View는 WPE/JSC 엔진 재빌드보다 앱 및 프로젝트 BB10 backend 리팩터 범위에 가깝지만, 다중 renderer target 실기기 smoke test가 먼저 필요하다.
6. Q20 트랙패드의 커서·hover·클릭·가장자리 스크롤은 현재 앱이 가진 Screen 입력과 WPE pointer API를 이용해 앱-only로 구현할 가능성이 높다.

## 2. 기본 브라우저 패키지 성격

### 2.1 앱 진입점

`native/browser`는 ELF 브라우저 엔진이 아니라 다음 두 줄의 셸 스크립트다.

```sh
#!/bin/sh
exec weblauncher "$@"
```

관련 근거:

- `browser-10.3.3.16/native/browser:1-2`
- `browser-10.3.3.16/META-INF/MANIFEST.MF:24-30`
- `browser-10.3.3.16/native/bar-descriptor.xml:52-61`

BAR는 `Entry-Point-Type: Qnx/WebKit`이며 `systemChrome=none`, `transparent=true`인 전체 화면 창을 사용한다. 실제 WebKit 엔진, 다중 WebView 관리, Screen 입력과 private native bridge는 BAR 내부가 아니라 BB10 OS의 `weblauncher` 쪽에 있다.

`native/resources.rx`는 `chrome/index.html`, `chrome/browser.js`, CSS, 이미지 등의 chrome 자산을 묶는 resource archive/index다. 독립 브라우저 엔진 라이브러리는 아니다.

### 2.2 Cascades/QML 여부

압축 해제 폴더에는 Cascades QML 기반 브라우저 UI가 없다. 핵심 UI는 HTML/CSS/JavaScript이며, OS의 Qnx/WebKit launcher가 이를 privileged chrome 문서로 실행한다.

## 3. 주소창·탭 UI 동작

### 3.1 실제 HTML 요소

`native/chrome/index.html`에서 확인되는 주요 요소는 다음과 같다.

| 위치 | 역할 |
|---|---|
| `index.html:35-65` | chrome 전체 껍데기, 화면과 페이지 영역 |
| `index.html:497-536` | 브라우저 action bar와 navigation bar |
| `index.html:519` | `#locationbar` |
| `index.html:521` | 실제 `<input id="urlfield">` 주소 입력창 |
| `index.html:545-554` | 접힌 상태의 `#mini-bar` |

주소 입력창은 일반 HTML input이지만 BB10 가상 키보드용 속성을 사용한다.

```html
<input id="urlfield"
       type="text"
       data-blackberry-virtual-keyboard-enter-key="go"
       data-blackberry-virtual-keyboard-type="url"
       autocomplete="on"
       spellcheck="off">
```

### 3.2 JavaScript 상태 머신

`native/chrome/browser.js`는 minify된 AMD module 묶음이다. 주소창과 화면 분리에 관련된 주요 모듈은 다음과 같다.

| 모듈 | 역할 |
|---|---|
| `plugins/navigationbar/index` | 주소 input의 클릭·포커스·선택·입력·Enter·blur 처리 |
| `plugins/actionbar/index` | action bar 확장·축소·숨김 |
| `plugins/minibar/index` | 축소 URL 표시와 전체 주소창 복귀 |
| `iris/tabs/webview` | 사이트 WebView 생성·geometry·visible·active·URL load |
| `iris/hole.punch` | chrome 창의 사이트 영역을 `window.setDiscardRects`로 뚫음 |
| `iris/internal` | native WebView 이벤트를 JavaScript event bus로 전달 |

주소 이동 흐름은 다음과 같다.

```text
사용자가 #urlfield 입력
  -> Enter/Go
  -> navigationbar가 선택 탭 URL 갱신
  -> native bridge 호출
  -> webview.loadURL(siteViewId, url)
  -> native Location/Committed/Progress/Security 이벤트
  -> 주소·보안 아이콘·stop/reload UI 갱신
```

이 구조 덕분에 사이트가 navigation 중이거나 WebProcess가 느려져도 주소창 문서 자체는 사이트 DOM과 분리된다.

### 3.3 HTML이지만 단순 삽입형 UI가 아닌 이유

기본 브라우저 chrome은 다음 private API에 의존한다.

- `qnx.callExtensionMethod("webview.create", ...)`
- `webview.loadURL`
- `webview.setGeometry`
- `webview.setVisible`
- `webview.setActive`
- `webview.setZOrder`
- `webview.setMouseTriggerBox`
- `window.setDiscardRects`

일반 WPE WebView에는 이 BlackBerry 전용 bridge가 없다. `index.html`도 `window.qnx`가 없으면 `callExtensionMethod`를 no-op으로 만든다. 따라서 추출한 stock HTML/JS를 BB10Browser44에 넣어도 UI 모양 일부만 보일 뿐, 실제 페이지 제어는 동작하지 않는다.

## 4. BB10Browser44에서 주소창 구현 선택지

### 4.1 현재 네이티브 overlay 확장

현재 BB10Browser44는 이미 사이트 WPE surface와 분리된 네이티브 Screen/OpenGL overlay를 갖고 있다.

관련 코드:

- `BB10Browser44/main.c:4106-4191`: 주소탭 표시·숨김과 전체 화면 상태
- `BB10Browser44/main.c:9898-9948`: 네이티브 overlay 창 속성
- `BB10Browser44/main.c:10115-10178`: 주소탭과 상단 edge marker 렌더링
- `BB10Browser44/main.c:12377-12415`: 상단 터치 영역과 주소 편집 진입

현재 계층은 개념적으로 다음과 같다.

```text
Native OpenGL overlay: Z-order 100
WPE site child:       Z-order 50
```

장점:

- 앱-only 수정
- 사이트 DOM/CSS/CSP와 완전 분리
- 페이지 hang이나 navigation 중에도 UI 유지 가능
- 기존 URL load/back/forward/reload C 함수를 바로 사용 가능
- 두 번째 WPE renderer target 불필요

단점:

- HTML/CSS보다 레이아웃과 텍스트 input UI 작성이 번거롭다.
- 복잡한 탭·메뉴 UI로 커질수록 수작업 렌더링 코드가 증가한다.

현재 단계에서 단순 주소창을 빠르고 안정적으로 완성하려면 이 방법이 우선이다.

### 4.2 사이트 DOM에 Shadow DOM 주소창 주입

document-start user script에서 closed Shadow DOM으로 고정 주소창을 삽입하는 PoC는 앱-only로 가능하다.

장점:

- HTML/CSS로 빠르게 UI 제작 가능
- 별도 WPE View나 renderer target 불필요

문제:

- 사이트와 같은 WebView 및 WebProcess에 묶인다.
- 페이지 hang·crash·navigation 시 주소 UI도 같이 사라지거나 멎는다.
- 사이트가 위치·입력·전체 화면·gesture를 방해할 수 있다.
- 신뢰할 수 있는 browser chrome과 사이트 콘텐츠의 보안 경계가 없다.
- 사이트가 유사 UI를 만들어 주소창을 spoof할 수 있다.

따라서 동작 확인용 PoC 외에는 권장하지 않는다.

사이트를 chrome HTML 내부의 `iframe`으로 넣는 방식도 일반 해법이 아니다. `X-Frame-Options`, CSP `frame-ancestors`, 동일 출처 정책 때문에 많은 사이트가 열리지 않거나 주소·제목·내부 navigation을 신뢰성 있게 제어할 수 없다.

### 4.3 별도 local-only HTML WPE chrome View

stock 구조와 가장 가까운 방법이다.

```text
Local HTML chrome WPE View
  <-> C bridge: navigate/back/forward/reload/status/focus

Remote site WPE View
```

C 쪽이 다음 권한과 상태를 소유해야 한다.

- URL 정규화와 validation
- `load_uri`, back, forward, reload
- 현재 URL·제목·로드 진행률·보안 상태 전달
- chrome/site View의 visibility, geometry, focus와 input routing
- 사이트에 노출되지 않는 trusted command bridge

Local chrome 문서는 외부 navigation과 네트워크를 차단하는 것이 안전하다.

```text
default-src 'self'
connect-src 'none'
frame-src 'none'
```

사이트 View는 720x720을 유지하고, 주소창 View만 위에 표시·숨김해야 페이지 resize와 타일 재구성을 피할 수 있다.

#### 현재 포팅의 선행 조건

현재 코드에는 production path가 renderer target 하나만 생성하도록 고정돼 있다.

- `BB10Browser44/main.c:9848-9854`

과거 disposable preflight target을 생성·초기화·파괴할 때 WPE 2.44/QNX에서 SIGBUS가 발생했다. 이것이 동시에 두 WebView를 유지할 수 없다는 확정 증거는 아니지만, 두 번째 chrome View를 바로 제품 코드에 넣기에는 위험 신호다.

따라서 다음 smoke test를 먼저 수행해야 한다.

1. 두 번째 WPE backend/View 생성
2. local HTML 로드
3. 사이트 View와 동시에 서로 다른 Z-order로 표시
4. 두 View 사이 pointer·keyboard focus 전환
5. cover 진입/복귀와 Navigator window restack 확인
6. navigation 반복 후 renderer fd와 child Screen window 상태 확인
7. runtime 중 View 파괴 없이 유지했을 때 안정성 확인
8. 종료·재실행 시 SIGBUS/FD leak 확인

이 테스트가 통과하면 엔진 WebCore/JSC 재빌드 없이 `main.c`와 프로젝트의 `wpe-bb10-backend` 수정 및 앱 runtime 빌드로 진행할 가능성이 높다.

### 4.4 선택지 비교

| 방법 | 빌드 범위 | 난이도 | 안정성 | 권장 용도 |
|---|---|---:|---:|---|
| 기존 native overlay 개선 | 앱-only | 낮음~중간 | 높음 | 즉시 사용할 주소창 |
| Shadow DOM 주입 | 앱-only | 중간 | 낮음 | 짧은 PoC |
| 별도 local HTML WPE View | 앱/backend | 중간~높음 | 검증 후 높음 | 장기 브라우저 UI |
| stock 코드·API 직접 복사 | 적용 불가 | 해당 없음 | 해당 없음 | 사용하지 않음 |

## 5. 기본 브라우저의 Q20 트랙패드 처리

### 5.1 Classic 기기 판별

`iris/device`는 720x720 장치에서 PPS hardware inventory의 `KeyboardType === "Classic"`을 확인한다. Q20/Classic에서는 spatial navigation과 pointer 전용 경로를 활성화한다.

### 5.2 Chrome View와 사이트 View의 역할 분리

기본 브라우저는 대략 다음과 같이 설정한다.

| 대상 | 설정 |
|---|---|
| HTML chrome View | spatial navigation ON, pointer interaction mode OFF |
| 사이트 WebView | pointer interaction mode ON, shutter mode ON |

사이트 View에는 다음 private API가 사용된다.

- `webview.setEnablePointerInteractionMode(viewId, true)`
- `webview.enableShutterMode(viewId, true)`
- `webview.setMouseTriggerBox(viewId, rect)`
- `webview.setScrollTriggerBox(...)`

`iris/mouse.trigger.box`는 주소창·action bar를 제외한 콘텐츠 영역을 trigger box로 설정한다. 커서가 영역 경계에 도달하면 `MouseTriggerBoxEvent`, `PointerEdgeEvent`, `ScrollTriggerBoxDirectionChanged` 등을 통해 스크롤과 UI focus 전환을 처리한다.

`iris/trackpad`는 네이티브가 처리하지 못한 `UnhandledGamepad` 버튼을 chrome HTML 요소의 mouse down/up 또는 context menu로 변환한다.

중요한 점은 다음과 같다.

> 커서 이동·hover·웹페이지 click·edge scroll의 핵심은 HTML이 아니라 OS `weblauncher`/WebKit의 native pointer interaction mode다.

## 6. BB10Browser44의 현재 트랙패드 기반

현재 코드에는 다음 기반이 이미 있다.

| 코드 | 현재 동작 |
|---|---|
| `main.c:9991-10058` | Q20 optical trackpad를 `SCREEN_EVENT_JOYSTICK` session으로 수신 |
| `main.c:11644-11665` | WPE pointer motion과 left-button down/up dispatch |
| `main.c:12272-12355` | 트랙패드 displacement Y를 WPE axis scroll로 변환 |
| `main.c:12539-12565` | JOYSTICK/POINTER displacement와 button 값을 읽음 |

현재 동작의 한계:

- X축 displacement를 커서 이동에 사용하지 않는다.
- Y축은 커서가 아니라 스크롤에만 사용한다.
- `SCREEN_PROPERTY_BUTTONS`를 읽지만 click down/up으로 전달하지 않는다.
- 화면에 포인터 커서를 그리지 않는다.
- hover 및 주소 UI/웹 콘텐츠 간 pointer routing이 없다.

즉 하드웨어 이벤트가 없는 것이 아니라, 현재 앱이 이를 세로 스크롤로만 해석하고 있다.

## 7. 트랙패드 마우스 구현안

### 7.1 앱-only 구현 가능 항목

다음은 WPE/JSC 엔진 재빌드 없이 구현할 가능성이 높다.

- 가상 커서 X/Y 상태
- displacement 기반 cursor acceleration과 sensitivity
- GLES native cursor overlay
- WPE pointer motion dispatch
- 트랙패드 눌림의 button down/up 변환
- 웹 요소 hover와 click
- 상·하단 edge autoscroll
- chrome 영역과 사이트 영역 hit routing
- 기존 세로 스크롤 모드 보존

### 7.2 권장 입력 모드

설정 노브를 두고 세 모드를 지원하는 것이 안전하다.

| 값 | 동작 |
|---|---|
| `trackpad-mode=scroll` | 현재처럼 트랙패드 Y축을 직접 스크롤로 사용 |
| `trackpad-mode=pointer` | X/Y를 커서 이동으로 사용하고 눌림을 click으로 처리 |
| `trackpad-mode=hybrid` | 평소 pointer, 화면 위·아래 edge에서 WPE axis scroll |

기본값으로는 `hybrid`가 적합하다. 웹 요소 선택·hover·주소창 조작을 지원하면서 빠른 세로 스크롤도 유지할 수 있다.

추가 노브 후보:

```text
trackpad-pointer-sensitivity-percent
trackpad-pointer-acceleration
trackpad-edge-scroll-px
trackpad-edge-scroll-speed
trackpad-cursor-hide-ms
trackpad-button-mask
```

### 7.3 실기기에서 먼저 확인할 값

트랙패드 눌림이 실제로 어떤 `SCREEN_PROPERTY_BUTTONS` bit transition으로 들어오는지 짧은 진단이 필요하다.

검증 항목:

1. 아무 버튼도 누르지 않은 기본 mask
2. 트랙패드 press 시 mask
3. release 시 mask
4. press 상태에서 displacement가 함께 오는지
5. click과 물리 키 입력이 중복 전달되는지
6. event timestamp와 repeat 특성

이 값만 확정되면 기본적인 pointer·hover·click에는 WPE/JSC 재빌드가 필요하지 않을 가능성이 높다.

## 8. 권장 진행 순서

### 1단계: 앱-only 트랙패드 pointer PoC

1. raw button bit 진단 노브 추가
2. 가상 cursor와 WPE pointer motion 연결
3. button down/up 연결
4. native cursor 표시
5. `scroll|pointer|hybrid` 노브 추가
6. 네이버 링크·입력창·작은 아이콘에서 hover/click 검증

### 2단계: 기존 native 주소탭 안정화

1. 현재 top-edge hit 영역과 표시 상태 점검
2. URL 표시, select-all, cursor, Enter, Esc 완성
3. 트랙패드 cursor가 주소탭과 콘텐츠 사이를 이동하도록 routing
4. 웹사이트 로딩·hang 중에도 주소탭이 반응하는지 확인

### 3단계: 별도 HTML chrome multi-view smoke

1. 최소 local HTML View 한 개 추가
2. 동시에 두 renderer target을 유지
3. Z-order·투명도·focus·cover lifecycle 검증
4. SIGBUS, FD leak, child Screen window 중복 여부 확인

### 4단계: smoke 성공 시 HTML chrome 채택 검토

1. stock 파일을 복사하지 않고 새 HTML/CSS/JS 작성
2. C가 소유하는 제한된 command bridge 제공
3. URL·progress·title·security 상태 동기화
4. 주소창, mini-bar, back/forward/reload 구현
5. 사이트 View는 계속 720x720 유지

multi-view가 불안정하면 native overlay를 최종 UI로 유지하는 것이 맞다.

## 9. 빌드 범위 정리

| 작업 | 설정만 | 앱-only | 프로젝트 BB10 backend | WPE/WebCore/JSC 엔진 |
|---|---:|---:|---:|---:|
| 현재 주소탭 모양·동작 개선 |  | O |  |  |
| Shadow DOM 주소창 PoC |  | O |  |  |
| 트랙패드 pointer/hybrid |  | O | 필요 시 소폭 | 원칙상 불필요 |
| 두 번째 local HTML WPE View |  | O | O | 원칙상 불필요, smoke 결과에 따라 재평가 |
| stock private `webview.*` API 사용 | 불가 | 불가 | 불가 | OS `weblauncher` 전용 |

설정값만 바꿔 주소창이나 pointer mode를 새로 만들 수는 없다. 최소 앱 빌드는 필요하다.

## 10. 라이선스 및 clean-room 원칙

`browser-10.3.3.16/native/chrome/LICENSE`는 BlackBerry Limited 저작권과 `All rights reserved`를 명시한다.

따라서 다음 원칙을 적용한다.

- 다중 chrome/site View 구조와 동작 원리만 참고한다.
- stock `browser.js`, CSS, 이미지, 아이콘은 복사하지 않는다.
- 주소창 HTML/CSS/JS와 C bridge는 새로 작성한다.
- BlackBerry private API 이름을 일반 WPE API인 것처럼 노출하지 않는다.

## 11. 최종 판단

주소창 UI를 HTML로 만드는 것 자체는 어렵지 않다. 어려운 부분은 사이트와 격리된 trusted chrome, 다중 WPE View lifecycle, focus/IME/input routing이다.

현재 상태에서 가장 현실적인 판단은 다음과 같다.

1. 단기: 기존 native overlay 주소창을 완성한다.
2. 단기: 트랙패드 pointer/hybrid는 앱-only로 구현한다.
3. 중기: 두 번째 local HTML WPE View smoke test를 수행한다.
4. smoke가 안정적이면 stock과 유사한 HTML chrome으로 확장한다.
5. 다중 View가 불안정하면 native overlay를 유지하되 HTML chrome의 상태 머신과 UX만 clean-room 방식으로 참고한다.

이 순서는 현재 WPE 2.44.4 포팅의 안정성을 해치지 않으면서 주소창과 Q20 마우스 기능을 추가할 수 있는 가장 안전한 경로다.
