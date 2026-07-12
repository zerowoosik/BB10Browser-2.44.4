# WPE 2.44.4 runtime shell

`BB10Browser44` keeps the original Momentics GLES2 source as the validated
Screen/EGL smoke test, but the BAR entry point is the BerryBrowser-WPE launcher.
Only its small QNX Screen backend, input shell, launcher, and OpenSSL GIO module
are reused. WebKit, helper processes, libwpe, GLib, libsoup3, nghttp2, ICU, and
the other cross-built libraries come from the isolated WPE 2.44.4 volumes.

Build on Windows:

```powershell
Set-Location C:\bb10dev\BB10Browser44
.\tools\windows\Build-WPE2444Bar.ps1
.\tools\windows\Install-Rooted.ps1
```

The build uses the dedicated `bb10browser44-runtime-r1` named volume and rejects
Docker bind mounts. Its start page immediately redirects to
`https://m.naver.com/`.
