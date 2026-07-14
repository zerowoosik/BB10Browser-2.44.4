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

## App diagnostics knob

`/accounts/1000/shared/misc/BB10Browser44/app-diagnostics.txt` is the master
runtime knob for app-side measurement and logging. It defaults to `off`.

- `off`: no 500ms FCP JavaScript polling, load-finished/10-second waterfall,
  5-second loading heartbeat, login/language/DOM probes, console diagnostics,
  touch log, or routine app debug log.
- `on`: restores those diagnostics after an app restart.
- `performance-probe.txt=on` takes effect only while this master knob is also
  `on`; its independent default remains `off`.
- The native loading cover still retires at `load-finished`, with a 20-second
  non-JavaScript timeout as a safety fallback.
- Async-signal-safe crash records remain enabled even when routine diagnostics
  are off.

## Screen idle and P0 timing knobs

- `keep-awake.txt` defaults to `on`. While the app's native Screen window is
  visible it applies `SCREEN_IDLE_MODE_KEEP_AWAKE`, so the five-minute display
  timeout does not interrupt an unattended run. `off` restores the normal
  system idle policy after an app restart; closing or backgrounding the app
  also releases the visible-window keep-awake condition.
- `startup-timing.txt` defaults to `off`. `on` creates the RAM-only
  `/dev/shmem/bb10browser44-timing.log` and records native startup checkpoints,
  every prefault HIT/MISS and duration, effective JSC/Nicosia/filter/preconnect
  settings, navigation start/commit/finish, and one post-load Performance API
  snapshot.
- Startup timing does not enable `app-diagnostics.txt`: it performs no 500ms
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
