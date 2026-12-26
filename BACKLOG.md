# Backlog

Deferred work, roughly in the order it was requested.

## ~~1. Menu bar icon metric selection~~ (done)

Shipped on `feature/menubar-metric-picker`: Settings picker with Off
(default), Current tokens/sec (0 t/s when idle), Memory used, KV cache
used, and Average generation tokens/sec. The bolt keeps its existing
behavior; the metric renders beside it.

## ~~2. Multiple oMLX servers~~ (done)

Shipped on `feature/multi-server`: `ServerConfig` list with UUID
identities (the same server added twice is allowed), optional custom
names, per-server Keychain accounts with one-time legacy-key migration,
a `FleetCoordinator` running one `StatusMonitor` per server with
identity-preserving reloads, persisted selection (the menubar icon
follows the selected server), a fleet-wide stats-scope switch, and a
Settings server-list editor with per-row URL, name, and API key.

## ~~4. Window placement picker~~ (done)

Shipped on `feature/window-placement`: the footer pin button became a
segmented placement picker with four SF Symbols — menubar dropdown and
floating window (selectable), plus reserved top and side placements
rendered dimmed and disabled. The choice persists in the configuration
store and a floating choice reopens its window at launch.

## ~~5. Top placement bar~~ (done)

Shipped on `feature/top-placement`: the top picker segment opens a
short, wide, always-visible bar (placement picker, selected-server
metrics line — Avg t/s, memory, cache hit — and compact server pills).
Draggable by its background, never dismissable except via the picker,
and its position persists across launches.

## 3. Floating-window layout options

A skinny/compact layout option for the pinned dashboard window, with
choices: **Full**, **wide and short**, **skinny and tall**. Needs a
display-model for the chosen layout, a Settings (or in-window) control,
and width/height variants of `MenuBarContent` plus the window-resize
math in `StatusItemController.applyDashboardContentSize`.
