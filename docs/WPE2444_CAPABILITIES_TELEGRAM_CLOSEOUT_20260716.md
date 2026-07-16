# WPE 2.44.4 capability and Telegram closeout — 2026-07-16

## Final verdict

The installed release is **BB10Browser44 B71 / 1.0.0.61**.

- Brotli HTTP response decoding is enabled and proven on the Q20.
- Telegram Web K reaches the visible authentication UI on three consecutive runs.
- IndexedDB, WebCrypto, Service Worker, and Worker operations complete successfully on Telegram.
- WebAssembly remains disabled because the QNX ARM32 runtime crashes on a minimal real module instantiation.
- GStreamer, video playback, and WebAudio remain excluded. This package has no complete QNX media backend, sink, plugin set, scanner, or codec chain.
- No device reboot was issued.

This is therefore a browser/runtime capability build, not a multimedia build. Telegram page and authentication UI access are working; account authentication and media playback were not claimed or tested.

## Final artifact

| Field | Value |
|---|---|
| BAR | `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B71-TelegramIDB-Release-Rooted.bar` |
| Installed version | `1.0.0.61` |
| App source commit | `4dbc8b1` (`Resolve BB10 WPE storage from data home`) |
| BAR SHA-256 | `B3A6CAED74F50CCA2E033526AB4B47ECBEDD2FAF558F43C2D7806D0982970A8A` |
| WPE engine SHA-256 | `2F6BE14355B1ECED79230917404B894DAF0A9FEDFFB38F3373201B1B47782C65` |
| Settings SHA-256 | `73736CED18AAA5FDDB15141C45CAC178372C4332B4007CE5679D2B68700416B5` |
| Entry binary SHA-256 | `EEA7684AB1D16506C562E06A9EF8A34E08751866C62A2A4BCA2E93D22E8F026D` |
| Package audit | `AUDIT_OK elf_files=62 needed_edges=314 missing=0` |
| Installer result | `progress::100`, `result::success` |

The build used only isolated Docker named volumes and `docker cp`; it did not use a bind mount.

Final build inputs:

```text
artifact volume: bb10browser-2444-artifacts-capabilities-r1
deps volume:     bb10browser-2444-deps-capabilities-r1
runtime volume:  bb10browser44-runtime-b71-telegram-idb-home-r1
container:       bb10browser44-b71-telegram-idb-home-assemble
build id:        61
flavor:          Release
RequireBrotli:   true
```

## Capability disposition

| Capability | Final state | Evidence or reason |
|---|---|---|
| Brotli | Included | Real `Content-Encoding: br` response produced `BB10_BROTLI_DECODE_OK` in the device DOM. |
| IndexedDB | Included | Real open/create/delete probe succeeded; Telegram current databases remain intact. |
| WebCrypto | Included | Real SHA-256 `SubtleCrypto.digest` probe succeeded. |
| Service Worker | Included | `getRegistrations()` probe succeeded. |
| Dedicated Worker | Included | Blob worker round-trip probe succeeded. |
| WebAssembly | Disabled | Minimal module instantiation crashes the QNX ARM32 WPEWebProcess through the incomplete JIT-gated Wasm callee path. A feature object alone was not accepted as proof. |
| GStreamer | Excluded | No complete QNX GStreamer runtime, plugin scanner, sink, plugin set, and codec chain is packaged. |
| HTML video playback | Excluded | Depends on the missing media stack above. Telegram can log a non-fatal missing `HTMLVideoElement` reference on a media/image helper path. |
| WebAudio | Excluded | Depends on the missing media backend and was not enabled as a false-positive setting. |

The packaged audit requires these safety defaults:

```text
webassembly=off
telegram-worker-mode=main
telegram-legacy-idb-cleanup=auto
```

## Telegram root cause

Telegram's visible `ReferenceError: Cannot access uninitialized variable` was a secondary error, not the primary failure.

Source-map inspection resolved the minified site error to Telegram's `src/lib/files/idb.ts` transaction watchdog. Its `setTimeout` closure referenced `transaction` before initialization because the preceding IndexedDB open remained pending for more than ten seconds.

The pending open was isolated to the migrated legacy database named `tweb`:

```text
tweb SHA-256 directory:
A9F83BAB68FDC2194B23C9BF49B1C797A09206692804B85FF7A5BA4E37FF830F
```

The current databases were not the cause:

```text
tweb-common:
2F74BB00C3C886B88DF60A54C4554BAA6E6492F9508E7456881FAE37E3A0A680

tweb-account-1:
C924EDC537904525A14A8753A73555BE18AFF12E81CA8E8D58ADC14A25C317F8
```

Two read/rename-only A/B runs established causality:

| Test | Result directory | Result |
|---|---|---|
| Entire Telegram IndexedDB moved aside | `C:\bb10dev\BB10Browser44\.device\site-tests\20260716-143117-eaf3226b-telegram-fresh-idb-ab2` | Authentication UI visible, capability probes OK. |
| Original data restored; only legacy `tweb` moved aside | `C:\bb10dev\BB10Browser44\.device\site-tests\20260716-143540-cf30df59-telegram-existing-minus-legacy-tweb` | Same success while current account databases remained present. |

This excludes Service Worker, CacheStorage, RAM pressure, GPU state, and WebAssembly as the primary cause of this specific startup stall.

## App-only repair

Commits:

```text
91da4f6 Route Telegram K through proven worker fallback
8c6d5d3 Quarantine migrated Telegram legacy database
4dbc8b1 Resolve BB10 WPE storage from data home
```

The app now scans WPE storage before creating NetworkProcess or WebProcess. For the `web.telegram.org` origin it atomically renames only the legacy `tweb` directory into `LegacyIndexedDBQuarantine`.

Safety rules:

- `auto` quarantines only when both `tweb-common` and `tweb-account-1` exist.
- An old-only profile is preserved so a required migration is not destroyed.
- Data is renamed, not deleted, and remains in the app sandbox for rollback.
- `off` disables the behavior.
- `force` permits quarantine without the current-schema guard for manual recovery.
- The operation runs after the single-instance lock and before any WebKit child exists.

B70 exposed a path-composition defect during its first real run: BB10 Navigator already sets `HOME` to the package `data` directory, while the code appended another `/data`. The log showed `.../data/data/.local/share/wpe/storage`. B71 corrected the primary path to `$HOME/.local/share/wpe/storage` and retains an appdata-root fallback for alternate launchers.

The proven B71 startup log was:

```text
GATE5_TELEGRAM_IDB_LEGACY action=scan ... home_layout=data-root
GATE5_TELEGRAM_IDB_LEGACY action=quarantined current_schema=1 ...
```

Afterward, the legacy hash was absent from active `IndexedDB`, the current schema directories remained present, and the old directory existed under `LegacyIndexedDBQuarantine`.

## Telegram repeat results

All three B71 runs used `https://web.telegram.org/k/?noWorker=1`, Safari UA, `compat-js`, and WebAssembly OFF.

| Run | Result directory | Result |
|---|---|---|
| First run with legacy DB restored | `C:\bb10dev\BB10Browser44\.device\site-tests\20260716-145859-d3aa37af-b71-telegram-first-auto-cleanup` | Success; automatic quarantine; 4 visible auth candidates. |
| Repeat 2 | `C:\bb10dev\BB10Browser44\.device\site-tests\20260716-150128-fcec7641-b71-telegram-repeat-2` | Success; 4 visible auth candidates. |
| Repeat 3 | `C:\bb10dev\BB10Browser44\.device\site-tests\20260716-150327-35ee2a8a-b71-telegram-repeat-3` | Success; 4 visible auth candidates. |

Every run reported:

```text
committed=true
load_finished=true
telegram_ui_ready=true
indexedDB.status=ok
indexedDB.cleanupStatus=ok
webCrypto.status=ok
serviceWorker.status=ok
worker.status=ok
app_process_alive=true
web_process_alive=true
network_process_alive=true
fatal_marker=false
success=true
```

Telegram reports a non-fatal `{type: "NO_WASM"}` rejection and may report `HTMLVideoElement` missing in a media/image helper. Neither stopped the authentication UI. Defining fake media constructors was deliberately rejected because it could make the site select playback paths that this build cannot implement.

## Final Brotli device proof

The Windows listener served a 78-byte Brotli-compressed HTML response on `169.254.0.2:17844`. Device SSH and all file operations still used only `169.254.0.1`.

The first final attempts did not reach the listener because Windows inbound filtering blocked the temporary port. A narrowly scoped temporary rule allowed only TCP port 17844 from `169.254.0.1`; it was removed in `finally` and later audited absent.

The response was then served and the Q20 log proved:

```text
GATE5_LOAD_FINISHED ... url=http://169.254.0.2:17844/
title=BB10 Brotli OK
preview=BB10_BROTLI_DECODE_OK
```

The same marker remained present in the 45-second post-load DOM probe. The harness's final SSH collection timed out once after the page had loaded, so the on-device log was recovered separately:

```text
C:\bb10dev\BB10Browser44\.device\site-tests\20260716-152000-4f879181-brotli-local-decode\debug.recovered-after-ssh-timeout.log
SHA-256: EEE93526A0008DD5EB6C82744C789D85B09E7E43579BA4AB599EE3C428675B9E
```

This is direct decode evidence; it is not inferred only from linked libraries or response headers.

## Final device state

After testing:

- the temporary Windows firewall rule was absent;
- the shared settings were restored to `start-url=https://m.naver.com/`;
- `app-diagnostics`, `dom-probe`, `performance-probe`, and `startup-timing` were OFF;
- `webassembly=off`;
- BB10Browser44, WPENetworkProcess, and WPEWebProcess were running;
- the app was relaunched once more from the production settings;
- no reboot command was sent.

## Remaining boundary

The next multimedia step is not an app-only switch. It requires an isolated dependency and WPE rebuild that supplies, at minimum, GStreamer core, registry/scanner behavior suitable for QNX, playback plugins, demuxers/parsers/decoders, audio/video sinks, and lifecycle integration. Enabling `VIDEO` or `WEB_AUDIO` without that chain would create misleading feature detection and a broken runtime, so it remains outside B71.
