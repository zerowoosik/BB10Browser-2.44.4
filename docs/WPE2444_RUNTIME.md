# WPE 2.44.4 Core Native runtime

`BB10Browser44` now follows the working `BB10Browser` architecture instead of
executing the prebuilt BerryBrowser-WPE 2.42 shell.

- The BAR entry point is the project-owned `BB10Browser44` Core Native binary.
- The Screen/EGL backend is compiled from the copied and isolated
  `tools/runtime/wpe-bb10-backend.c` source.
- `WPEWebProcess` and `WPENetworkProcess` use project-owned environment
  wrappers and keep the engine executables as adjacent `.bin` files.
- WPE WebKit, libwpe, GLib, libsoup3, nghttp2, ICU, and the remaining runtime
  libraries come from the isolated WPE 2.44.4 named volumes.
- Docker assembly uses `bb10browser44-runtime-core-native-r1` and rejects bind
  mounts.
- The default remote URL is `https://m.naver.com/`.

## Consolidated runtime settings

All production and experiment knobs are now `key=value` entries in one file:

`/accounts/1000/shared/misc/BB10Browser44/settings.conf`

The shared file wins over the BAR's `data/settings.conf`; a missing key uses
the compiled default. Device apply/benchmark scripts atomically replace this
file and remove legacy `*.txt` files. The individual-file readers remain only
as a migration fallback when no consolidated file exists.

## App diagnostics knob

`app-diagnostics` is the master runtime knob for app-side measurement and
logging. It defaults to `off`.

- `off`: no diagnostic waterfall, 5-second loading heartbeat,
  login/language/DOM probes, console diagnostics, touch log, or routine app
  debug log. It does not override the separate `cover-fcp` policy below.
- `on`: restores those diagnostics after an app restart.
- `performance-probe=on` takes effect only while this master knob is also
  `on`; its independent default remains `off`.
- `cover-fcp=on` is independent of diagnostics. It uses only the bounded
  first-contentful-paint check while the startup/recovery cover is visible,
  then stops. Normal later navigations retain the previous page surface while
  the replacement renderer reaches its first committed frame.
- `cover-fcp=off` restores the conservative `load-finished` cover release;
  the 20-second non-JavaScript timeout remains the final safety fallback.
- Async-signal-safe crash records remain enabled even when routine diagnostics
  are off.

## Screen idle and P0 timing knobs

- `keep-awake` defaults to `on`. While the app's native Screen window is
  visible it applies `SCREEN_IDLE_MODE_KEEP_AWAKE`, so the five-minute display
  timeout does not interrupt an unattended run. `off` restores the normal
  system idle policy after an app restart; closing or backgrounding the app
  also releases the visible-window keep-awake condition.
- Screen unlock/foreground restoration reasserts the native and WPE child
  window idle policy, WPE visible/focused/in-window activity, 16ms pacing,
  size, z-order and repaint in two passes. These passes run even when touch or
  trackpad interaction starts immediately after unlock.
- `foreground-resume-grace-ms` defaults to `30000`. During this grace period
  routine memory-cache clearing is deferred and the soft governor cannot hide
  a page that has just returned from the QNX APS stop partition. An urgent
  memory-cache clear remains available below the soft-suspend floor.
- `memory-cache-clear-mb` defaults to `620`. Above that threshold the 96MB RAM
  resource cache is retained. Below it an idle page may clear only the WebKit
  memory cache; loading, recent input, post-load, editor, and foreground grace
  defer routine clearing. Below the `560MB` soft-suspend floor an urgent clear
  may run after direct/kinetic interaction settles. At the `300MB` emergency
  floor cache clearing is skipped so the independent WebProcess hard guard can
  act first.
- `memory-soft-suspend-mb` / `memory-soft-resume-mb` default to `560` / `620`.
  Background windows are already inactive and are never marked soft-suspended
  during the ten-second interval before APS stops the process. The independent
  `mem-guard=300` emergency path is unchanged.
- `startup-timing` defaults to `off`. `on` creates the RAM-only
  `/dev/shmem/bb10browser44-timing.log` and records native startup checkpoints,
  every prefault HIT/MISS and duration, effective JSC/Nicosia/filter/preconnect
  settings, navigation start/commit/finish, and one post-load Performance API
  snapshot.
- Startup timing does not enable `app-diagnostics`: it performs no 500ms
  FCP polling, heartbeat, DOM/login/language probe, full waterfall, touch log,
  or persistent routine log writes. A timer-free document-start
  `PerformanceObserver` retains the paint entries; the one post-load query
  reports FCP, loadEvent, resource count, and aggregate transfer size.
- `tools/device/p0-benchmark-settings` is the reproducible Release baseline:
  Naver start URL, diagnostics/probes off, RAM timing and keep-awake on,
  prefault on, JSC RAM 512MB, RegExp JIT off, preconnect off, content and
  webfont filters on, and one Nicosia painting thread.
- `tools/device/p1-optimized-settings` is the remotely validated production
  profile. It sets JSC RAM to 768MB and turns the completed P0 timing path back
  off; the ABBA evidence and rejected alternatives are recorded in
  `P0_P1_REMOTE_RESULTS_20260715.md`.

## Physical touch response

The production profile keeps the low-latency first-motion threshold while
separating click forgiveness from scroll startup:

- `touch-tap-slop-px`: default 2, accepted 0..24.
- A completed gesture that lasts at most 700ms and remains within 8 physical
  pixels is treated as a tap even if the 2px scroll threshold was crossed.
  This prevents ordinary link and Telegram chat-row taps from being swallowed
  by capacitive-panel jitter without restoring an 8px scroll dead zone.
- `touch-axis-decision-px`: default 24, accepted tap slop..64.
- `touch-dispatch-ms`: default 16, accepted 4..50.
- `touch-early-scroll-priority`: default `off`.

The separate `tools/device/profiles/touch-response-candidate.conf` may turn
early priority on for an isolated A/B; it does not change these production
defaults.

## Internal-scroll web app chrome

- `webapp-overlay-chrome=on` is the production default. On
  `web.telegram.org` and `app.slack.com`, the compact native address bar is
  composited over the 720x720 Site View instead of translating that Site View
  downward. This preserves fixed bottom chat composers and keeps WPE input
  coordinates unchanged.
- Normal document pages retain the compact-bar inset policy. The host
  allowlist is intentionally narrow so ordinary pages do not lose visible
  content beneath the bar.
- Telegram's chat list and conversation use nested virtualized scrollers, not
  the document root. The former JavaScript blue thumb listened to every
  touchmove and represented a different scroll owner, so it has been removed.
  Site scrollbars remain hidden and stale root-compositor scrollbar metrics
  are cleared when entering an internal-scroll app.
- `webapp-overlay-chrome=off` restores the previous translate-and-clip
  behavior after an app restart for A/B or rollback testing.

## YouTube list-only compatibility

- The native home screen links its third shortcut directly to
  `https://m.youtube.com/`; it replaces the former Slack shortcut without
  changing the separately supported Slack navigation path.
- `youtube-mobile-mode=on` keeps explicit YouTube navigation on
  `m.youtube.com` and catches only root-level desktop-shell redirects.
- The document-start compatibility layer supplies the omitted `Audio`,
  `HTMLVideoElement`, and `HTMLMediaElement` constructor surfaces that
  YouTube names while creating its home/search list.
- Codec support remains the empty string and synthesized audio operations are
  inert. This does not enable video or audio playback, WebGL, MediaSource, or
  GStreamer.
- Set `youtube-mobile-mode=off` to stop URL rewriting. The constructor surface
  remains site-scoped and playback stays disabled.

The first Berry-shell build was removed from the design after both `testDev`
and `testRel` device logs showed SIGBUS in
`WebsiteDataStoreConfiguration(const String&, const String&)`. The faulting
Clang 17 instruction was an SLP-generated 16-byte-aligned NEON store against an
8-byte-aligned QNX allocation. The engine must therefore come from
`bb10browser-2444-artifacts-alignment-fix-r1`.

Build on Windows after the alignment-fix engine completes:

```powershell
Set-Location C:\bb10dev\BB10Browser44
.\tools\windows\Build-WPE2444Bar.ps1
```

Do not install merely because packaging succeeds. Before device installation,
verify the faulting constructor no longer contains an aligned `vst1.64`, audit
the complete ELF dependency closure, and confirm the BAR entry point is
`BB10Browser44`, not `launcher` or `berrybrowser-wpe`.
