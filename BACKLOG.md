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

## ~~7. Swift 6 strict-concurrency audit — isolation fixes~~ (done)

Audit (2026-12-27, Swift 6.4.2, `-swift-version 6`) found 77
`[#ActorIsolatedCall]` warnings, all in the window-factory enums:
`DashboardWindow`/`TopBarWindow`/`SideBarWindow` were nonisolated but
created and mutated `@MainActor` AppKit objects. Fixed by annotating
all three enums `@MainActor` (zero call-site changes — every caller in
`StatusItemController`/`BarResizeOutline` was already MainActor).
Build is warning-free (concurrency) and 192/192 tests pass. Remaining
audit findings are items 8–11 below.

## ~~3. Floating-window layout options~~ (superseded by 4/5)

Superseded 2026-12-28: the wanted shapes shipped as dedicated
placements instead of a dashboard layout switch — items 4 and 5
delivered the short-wide top bar and the tall-skinny side bar via the
placement picker (persisted, selectable). The floating dashboard stays
full-width with a fixed top edge and content-following height, so no
`MenuBarContent` width/height variants are needed.

## 6. Cleartext-HTTP endpoint warning + TLS guidance (security audit F5)

The app attaches the oMLX main API key as a Bearer header to any
accepted URL, and `http://` passes validation
(`SettingsFormModel.validatedURL`). The main key is not read-only —
it controls model downloads, global settings, and server restarts —
so a key sniffed on the LAN means remote control of the inference
box. Loopback HTTP is fine; the exposure is non-loopback `http://`.
oMLX now ships native TLS (`--tls-port`, default 8443; plain HTTP
moves to 127.0.0.1 when TLS is on). Note: with no
`NSAppTransportSecurity` in Info.plist, ATS already blocks cleartext
to non-loopback IP literals (−1022), so today this path is partly
theoretical — the danger is "fixing" it with `NSAllowsArbitraryLoads`.

- [x] Insecure-endpoint warning (shipped 2026-12-28, replacing the
      original save-time-dialog plan): `ServerDraft.isInsecureEndpoint`
      flags plain-HTTP non-loopback endpoints live as the user types,
      and `ServerDraftRow` renders a red caption row under the URL —
      "This server uses plain HTTP, so your API key and stats travel
      unencrypted. For network access, enable TLS in oMLX — see the
      README." Loopback (`localhost`, `127.*`, `::1`) is exempt. Tests
      in `ServerDraftTests`.
- [x] Placeholder + validation copy no longer teach the LAN-IP HTTP
      pattern: `ServerDraftRow` placeholder is now
      `http://127.0.0.1:8000`, and the `SettingsFormModel` validation
      error suggests `https://your-server:8443` or
      `http://127.0.0.1:8000`.
- [x] README + Settings copy (shipped 2026-12-28): README gained an
      "Encrypting network access (TLS)" section under Getting started —
      the single happy path (mkcert cert → oMLX web dashboard Settings →
      Global → TLS → trust the CA on the client Mac → connect via
      `https://your-server.local:8443`), verified against oMLX
      `TLSSettings` and the web dashboard template. Deliberately GUI-
      only, per user: no CLI-flag/settings.json/OpenSSL variants (the
      oMLX Mac app has no TLS-listener GUI — its Network → TLS section
      is only an outbound `ca_bundle`). The warning row's "see the
      README" resolves here. Settings copy already covered by the
      shipped warning row.
- [ ] Decide on `NSAllowsLocalNetworking`: add only that key (never
      `NSAllowsArbitraryLoads`) if LAN-IP HTTP becomes a requirement,
      paired with the warning above. Otherwise leave ATS as-is.
- [ ] Optional, later: per-host trust challenge for self-signed LAN
      certs, validating an SPKI pin recorded on first accept — never
      an unconditional `useCredential` (see the swift-security-expert
      skill's `certificate-trust.md`). Defer until users hit the
      CA-install friction.

## 8. `CachingAPIKeyStore` write/cache atomicity (concurrency audit, Medium)

`OMLXMenubarStatus/Services/APIKeyStore.swift:54-62`. The type declares
`@unchecked Sendable` + `NSLock`, but `save`/`delete` perform the
Keychain write **outside** the lock and only the cache update inside:

```swift
func save(_ key: String) throws {
    try wrapped.save(key)          // ← unserialized
    lock.withLock { cache = key }  // ← serialized
}
```

Two concurrent savers can interleave (save k2 → save k1 → cache k1 →
cache k2), leaving the cache stale against the Keychain, so every
later `currentKey()` returns a stale key. Not exploitable today — all
callers (`SettingsFormModel.save`, `StatusMonitor.restart`, startup
migration) run on `MainActor` — but the declared contract invites
cross-actor use.

- [ ] Preferred fix: make write + cache update atomic under the lock
      (the wrapped store is `KeychainAPIKeyStore`, which takes no
      locks, so no deadlock):

      ```swift
      func save(_ key: String) throws {
          try lock.withLock {
              try wrapped.save(key)
              cache = key
          }
      }

      func delete() throws {
          try lock.withLock {
              try wrapped.delete()
              cache = nil
          }
      }
      ```

      Caveat: this holds the lock across a Keychain round-trip, which
      can surface the access-consent prompt while another thread waits.
- [ ] Alternative if that matters: drop `@unchecked Sendable` and make
      the cache explicitly `@MainActor`-bound instead — the honest
      contract given current usage.
- [ ] Verify: `xcodebuild ... build` clean + full test suite
      (`KeychainAPIKeyStoreTests`, `ServerAPIKeyMigrationTests` must
      pass). Consider a concurrency test that hammers `save` from two
      tasks and asserts `currentKey()` matches the last write.

## 9. Concurrency-audit housekeeping (Low)

Small robustness/documentation items from the 2026-12-27 audit. No
behavioral risk today; do them in one pass.

- [ ] `OMLXMenubarStatus/UI/PreviewSamples.swift:155` — make
      `PreviewConfigurationStore`'s `Sendable` conformance explicit
      instead of relying on the compiler's inference for final classes
      with all-`let` stored properties (verified to work on Swift
      6.4.2, but implicit inference is fragile across toolchains):

      ```swift
      final class PreviewConfigurationStore: ServerConfigurationStore, Sendable {
      ```

- [ ] `OMLXMenubarStatus/Services/StatusItemController.swift:925-935`
      (and the `queue: .main` NotificationCenter blocks at lines 81-90
      and 879-889) — add a one-line comment documenting that
      `MainActor.assumeIsolated` here relies on AppKit delivering mouse
      events / `.main`-queue notification delivery on the main thread,
      so the pattern isn't copied into genuinely-unknown contexts.
- [ ] `StatusItemController.installClickMonitors` stores monitor tokens
      in `monitors: [Any]` but never calls `NSEvent.removeMonitor`.
      Fine for an app-lifetime controller; document the intent (or
      remove monitors when the dropdown closes for good) so it doesn't
      read as an oversight.
- [ ] `project.yml:9` — bump `SWIFT_VERSION` from `"6.0"` to `"6.2"`
      (toolchain is Swift 6.4.2; behavior-neutral), then regenerate the
      Xcode project from `project.yml` and confirm the build stays
      warning-free.

## 10. Evaluate Swift 6.2 default MainActor isolation (optional, Low)

The app is almost entirely MainActor-bound (all view models,
coordinator, monitor, controllers are `@MainActor`). Swift 6.2's
approachable-concurrency mode (Xcode: "Default Actor Isolation" =
MainActor, or `defaultIsolation(MainActor)` in SwiftSettings) would
infer the annotations and erase most manual `@MainActor` declarations.

- [ ] Scope the migration first: it would also isolate
      `OMLXHTTPClient`'s members and `StatusMonitor`'s `@Sendable`
      closure seams by default. Polling work stays off-main inside
      `URLSession`, but DTO decoding/mapping would move to the MainActor
      — acceptable for 2 s polls of small JSON, but measure first.
- [ ] Decide per-file opt-outs (`nonisolated` on pure computation like
      `StatusFormat`, `BarRowLayout`, geometry enums) vs. leaving them
      isolated.
- [ ] Migrate with the swift.org migration tooling, not by hand.
      Defer until items 8–9 land; not urgent while warnings are zero.

## 11. Async seam for synchronous Keychain I/O (design note, Low)

(Security audit 2026-12-27 finding F10 maps here.)

Keychain access is synchronous (`SecItemCopyMatching`/`SecItemAdd` in
`KeychainAPIKeyStore`) and runs on the MainActor at:
`SettingsFormModel` init (lines 59-60), `removeAPIKey` (114), `save`
(196, 210), `hasKey` (257); `StatusMonitor.restart` (line 93);
`AppDelegate` startup migration (`OMLXMenubarStatusApp.swift:43-49`).
Each first access per item can show the system access-consent dialog,
which blocks the main thread.

- [ ] Only act if users report Settings/polling stalls on first key
      access. The sync protocol is a deliberate testable seam; don't
      churn it preemptively.
- [ ] If it bites: add an `async` variant of `APIKeyStore`
      (`func currentKey() async throws -> String?`) with a `nonisolated`
      conformance on `KeychainAPIKeyStore` so reads hop off-main, keep
      the sync protocol for tests, and route `SettingsFormModel`/
      `StatusMonitor` call sites through the async one.

## 12. Keychain attribute + write-pattern hardening (security audit F1/F2/F9, Medium)

All in `OMLXMenubarStatus/Services/APIKeyStore.swift`
(`KeychainAPIKeyStore`); one pass, one test run.

- [ ] `save()` (~line 170): set `kSecAttrAccessible` explicitly on the
      add dictionary — the implicit system default (`WhenUnlocked`) is
      invisible in review. This is a foreground-only menubar app with
      no background polling, so
      `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` is the right value.
- [ ] `baseQuery` (~line 189): add
      `kSecUseDataProtectionKeychain: true` to every query. The app is
      sandboxed so modern macOS routes there anyway, but the flag makes
      the TN3137 policy explicit and regression-proof.
- [ ] `save()`: replace check-then-add with the canonical
      add-or-update pattern — `SecItemAdd`, and on `errSecDuplicateItem`
      fall back to `SecItemUpdate`. The current `SecItemCopyMatching`
      probe has a TOCTOU window and the `default:` branch fires a
      *second* query just to build the error, discarding the original
      status.
- [ ] Handle `errSecInteractionNotAllowed` distinctly everywhere:
      treat as retry-later, never delete (it can mean a locked screen
      or a transient securityd state, not a missing item).
- [ ] Verify: `KeychainAPIKeyStoreTests` still green; add a case that
      saves twice and asserts the update path (not a duplicate add).

## 13. Legacy-migration error surfacing + orphan key sweep (security audit F3/F4, Medium)

- [ ] `OMLXMenubarStatusApp.swift:43-49` wraps
      `LegacyAPIKeyMigration.migrate` in `try?`, so a Keychain failure
      (e.g. `errSecInteractionNotAllowed`) leaves the user silently
      keyless with the legacy entry still around and zero feedback.
      Log/surface the failure — `KeychainError.errorDescription`
      already contains no key material, so it's safe to show.
- [ ] Server ids are fresh UUIDs, and Keychain items survive
      uninstall, so removed/reinstalled servers leave orphaned key
      entries forever. Add a launch-time sweep: query all items with
      service `com.marshallhapp.OMLXMenubarStatus.apiKey` and delete
      any account not in the configured server list.
- [ ] Verify: extend `ServerAPIKeyMigrationTests` for the failure path;
      new test for the sweep (orphan deleted, live keys kept).

## 14. URL validation + repo hygiene (security audit F6, Low)

- [ ] `SettingsFormModel.validatedURL` (~line 260): reject URLs with
      embedded credentials — add `url.user == nil && url.password ==
      nil` to the guard. Today `http://user:pass@host` would persist
      the credentials to UserDefaults (server list JSON) and display
      them. `OMLXHTTPClient.makeRequest` drops userinfo when building
      the request, so nothing leaks over the wire — but don't store it.
- [x] Delete the stray 0-byte file literally named
      `OMLXMenubarStatus/*.swift` (shell-glob accident; XcodeGen would
      otherwise pick it up as a source). Deleted 2026-12-28.
- [ ] Test: `SettingsFormModelTests` case for a userinfo URL failing
      validation.

## 15. CI release-workflow hardening (security audit F8, Low)

`.github/workflows/release.yml` — ephemeral GitHub runners limit the
blast radius, but close the gaps anyway:

- [ ] Lines 40-42: `security create-keychain/unlock-keychain -p
      "$KEYCHAIN_PASSWORD"` exposes the password in process arguments
      (visible via `ps` on the runner). Pass it via stdin or a
      `security ... -P` file-based path instead.
- [ ] Line 51: `cert.p12` is written to the CWD with the default umask
      before being `rm`ed — add `umask 077` around the import step
      (the notarize and appcast steps already do this correctly).

## 16. Optional: biometric-protected API keys (security audit F7, Low)

Nothing gates Keychain reads with biometrics today. If the stored
oMLX keys ever deserve protection beyond the login session, store them
with `SecAccessControl(createFlags: [.biometryCurrentSet, ...])` so the
Secure Enclave prompts during `SecItemCopyMatching` — never an
`LAContext.evaluatePolicy()` boolean gate (runtime-patchable). Reasonable
to skip for a monitoring app; decide when there's demand.
