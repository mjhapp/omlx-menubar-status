# Backlog

Deferred work, roughly in the order it was requested.

## 1. Menu bar icon metric selection

Settings option for what the menubar icon shows: a chosen metric (e.g.
live generation rate) or **none** — in which case the icon falls back to
the plain lightning bolt. Touches `MenuBarStatus`, `SettingsFormModel`,
`UserDefaultsConfigurationStore`, and `StatusItemController.updateIcon()`.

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
