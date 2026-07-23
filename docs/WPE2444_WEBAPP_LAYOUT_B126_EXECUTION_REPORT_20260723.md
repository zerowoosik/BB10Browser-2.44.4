# WPE 2.44.4 B126 internal-scroll web app layout report

Date: 2026-07-23 KST

## Result

B126 fixes the fixed-bottom clipping seen in Telegram-style internal-scroll
web apps without rebuilding WPE or JavaScriptCore.

- App version: `b126-webapp-layout-r1`
- BB10 package version: `1.0.0.126`
- App commit: `7c8c8a9`
- Engine SHA-256, Debug and Release:
  `dc72162bec55c8cae3afdc849231125cc8c5dd21ea3ca4e162ad31d106ceca83`
- The engine hash is unchanged from B125. This is an app-only change.

## Implemented policy

1. `web.telegram.org` and `app.slack.com` use overlay chrome.
   The native compact/full address bar no longer translates the 720x720 Site
   View downward, so a fixed bottom composer remains on-screen.
2. Normal document pages keep the existing compact-bar inset policy.
3. Telegram's per-touchmove JavaScript blue scrollbar was removed.
4. Telegram site scrollbars are hidden, and stale root-compositor scrollbar
   metrics are cleared when entering the internal-scroll host.
5. `webapp-overlay-chrome=off` restores the former translate-and-clip behavior
   after restart for rollback testing.

## Build and package audit

Both flavors were built from the same B126 source and settings. Both audits
reported `elf_files=62`, `needed_edges=314`, `missing=0`.

### Debug

- BAR: `BB10Browser44-WPE2444-B126-WebAppLayoutR1-Debug-Rooted.bar`
- BAR SHA-256:
  `66f3a6d0cadf4d2c335a5553c9528d454ab79f3a43131024c709317923cfc487`
- Entry SHA-256:
  `06b5beef8ad56d14a15f43d9a009aafa7d1c342d88d32b32fd329f84b1a2cca3`

### Release

- BAR: `BB10Browser44-WPE2444-B126-WebAppLayoutR1-Release-Rooted.bar`
- BAR SHA-256:
  `cb024a7fee9fd88b05664feb6dadb657aa6b56fbd58957bd2ad0c9c84302f5cc`
- Entry SHA-256:
  `121f132ca3f76337db5dfd1afe4ee1f7ef99cef59b7001b7d8c59626642aa098`

The packaged settings SHA-256 is identical in both flavors:
`a76ef7501c53f97df321083163e0031301ac8a07528c6834e0818a50298b4ba0`.
Only the diagnostic compile profile differs.

## Device installation

Both packages were installed through the Windows USB route
`root@169.254.0.1`.

- Debug DName:
  `com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b`
- Release DName:
  `com.example.BB10Browser44.testRel_10Browser44d41af1d8`
- Both installer jobs reported `progress::100`, `result::success`, and
  `actual_version::1.0.0.126`.

## Telegram automatic validation

Test URL:
`https://web.telegram.org/k/?noWorker=1#93372553`

Windows evidence directory:
`C:\bb10dev\BB10Browser44\.device\site-tests\20260723-210225-e6a2a376-b126-telegram-webapp-layout`

Results:

- URI committed: yes
- Load finished: yes
- Telegram chat UI visible: yes (`pageChatsDisplay=flex`)
- Visible input/editable elements: `1 / 1`
- IndexedDB: `ok`
- Worker: `ok`
- App, WebProcess, NetworkProcess alive: yes
- Fatal marker: no
- Overall site test: success

Screen geometry evidence remained:

```text
GATE9_WEBVIEW_DESTINATION y=0 height=720 applied=1 failed=0
verified=1 mismatch=0 reason=main-frame-load-start

GATE9_WEBVIEW_DESTINATION y=0 height=720 applied=1 failed=0
verified=1 mismatch=0 reason=main-frame-load-committed
```

The same `y=0 / height=720` result was retained while the top tab animated.
The compositor scrollbar reset reported success. The captured DOM contained
`__bb10_internal_scroll_app` and did not contain the retired
`__bb10_telegram_scroll_indicator` element.

The site-test settings backup and restored file had the same SHA-256:
`b67c2c7ca8c7602f97065ddfc4770c8505964cee1a674bb61b883d44a40a30f4`.

## Remaining physical check

Automation proves the viewport, DOM and process state, but cannot perform the
final visual/tactile judgment. On the device, open a Telegram conversation,
reveal the compact address bar, and confirm:

1. the chat composer remains fully visible at the bottom;
2. the chat list/conversation scrolls internally;
3. no blue application scrollbar appears.
