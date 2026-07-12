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
