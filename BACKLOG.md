# Backlog

Deferred work, roughly in the order it was requested.

## ~~1. Menu bar icon metric selection~~ (done)

Shipped on `feature/menubar-metric-picker`: Settings picker with Off
(default), Current tokens/sec (0 t/s when idle), Memory used, KV cache
used, and Average generation tokens/sec. The bolt keeps its existing
behavior; the metric renders beside it.

## 2. Multiple oMLX servers

The original Phase 2: a server config list in Settings (the same server
added twice must be allowed), per-server Keychain namespacing, a fleet
coordinator with one `StatusMonitor` per server, persisted
`selectedServerId`, and wiring the Settings server-list editor into the
existing fleet grid UI.

## 3. Floating-window layout options

A skinny/compact layout option for the pinned dashboard window, with
choices: **Full**, **wide and short**, **skinny and tall**. Needs a
display-model for the chosen layout, a Settings (or in-window) control,
and width/height variants of `MenuBarContent` plus the window-resize
math in `StatusItemController.applyDashboardContentSize`.
