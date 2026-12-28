# OMLX Menubar Status

A macOS menubar app that watches your
[oMLX](https://github.com/jundot/omlx) server(s) and shows live serving
status at a glance: requests, throughput, model memory with pressure
coloring, SSD cache efficiency, and per-model activity.

This app was built using mlx-community/Qwen4-35B-A3B-oQ6e running on a Mac Studio
M5 Pro with 64gigs of RAM, orchestrated using Opencode.  That may be a positive or a
negative for you.

I created this for my personal use.  If you would like to contribute, let me know and
I'll try to set this up for pull requests.  If you would like to contribute to me, feel
free to [buy me a coffee](http://buymeacoffee.com/_mjh_).  Otherwise, enjoy.

## Features

- **Menubar snapshot** — connection state and key metrics without opening
  anything.
- **Rich dashboard** — activity and throughput cards, model memory with the
  server's soft/hard pressure thresholds marked on the bar, SSD cache card,
  and live per-model generation rows.
- **Memory pressure colors** — memory figures follow the server's reported
  pressure: black (blue bar) when healthy, orange at the soft limit, rust at
  the hard limit. No thresholds are guessed locally; the server decides.
- **Multi-server fleet** — poll several oMLX servers, switch between them
  from the header picker.
- **Four window placements** — dropdown attached to the menubar item, a
  free-floating pinned window, a short-and-wide bar pinned near the top of
  the screen, and a tall-and-skinny side bar (the top bar rotated a quarter
  turn). Drag any standalone window wherever you like; its position is
  remembered across launches.
- **Self-identifying** — the app's version shows in small print at the
  bottom-right of the dashboard.

## Install

1. Download `OMLXMenubarStatus.dmg` from
   [Releases](../../releases).
2. Open the disk image and drag **OMLX Menubar Status** to your
   Applications folder.

**Updating:** Sparkle checks for new builds automatically (it may prompt
on the second launch) — or use **Settings → Check for Updates…**.
Alternatively, download the newest release's DMG and drag the app over
the installed copy.

Official releases are signed with a Developer ID certificate and notarized
by Apple — macOS opens them with no Gatekeeper warnings.

**Requirements:** macOS 26 or later, and at least one oMLX server. After
launching, open Settings (gear icon) and add your server's URL and API key.

### Encrypting network access (TLS)

Plain HTTP is fine on the same Mac — `http://127.0.0.1:8000` never
leaves the machine. For servers reached over the network, turn on
oMLX's built-in TLS so your API key isn't sent in the clear. With TLS
on, the server is served at `https://<host>:8443`, and the plain HTTP
port stays available on `127.0.0.1` only.

**1. Create a certificate** (on the Mac running oMLX). [mkcert](https://github.com/FiloSottile/mkcert)
makes a local certificate authority that macOS trusts automatically:

```sh
brew install mkcert
mkcert -install
mkdir -p ~/.omlx/tls && cd ~/.omlx/tls
mkcert -cert-file chain.pem -key-file key.pem your-server.local
chmod 600 key.pem
```

Replace `your-server.local` with every name or IP clients will use to
reach the server — the certificate must list them all, or connections
will fail with a name error.

**2. Turn on TLS** in the oMLX web dashboard
(`http://127.0.0.1:8000/admin`, or *Open Web Dashboard* from the oMLX
menubar app): **Settings → Global → TLS**. Enable it, keep port
`8443`, and point the cert and key fields at
`~/.omlx/tls/chain.pem` and `~/.omlx/tls/key.pem`. Save and restart
the server when prompted.

**3. Trust the certificate on the client Mac.** If this app runs on a
*different* Mac than the server, copy `$(mkcert -CAROOT)/rootCA.pem`
from the server to the client, double-click it in Keychain Access, and
set it to **Always Trust**. Same Mac? Nothing to do.

**4. Connect.** Add the server in this app as
`https://your-server.local:8443` with your API key, and verify first
with:

```sh
curl --fail "https://your-server.local:8443/health"
```

## Building from source

```sh
brew install xcodegen
xcodegen generate
open OMLXMenubarStatus.xcodeproj
```

Run the `OMLXMenubarStatus` scheme, or from the command line:

```sh
xcodebuild test -project OMLXMenubarStatus.xcodeproj \
  -scheme OMLXMenubarStatus -destination 'platform=macOS,arch=arm64'
```

Local builds are unsigned (ad-hoc). Expect macOS to prompt for Keychain
access on each build — that is normal for unsigned binaries. If you download
a build rather than building it, clear the quarantine attribute first:

```sh
xattr -dr com.apple.quarantine OMLXMenubarStatus.app
```

## Privacy

The app stores server URLs and API keys locally (Keychain for keys,
UserDefaults for configuration) and talks only to the servers you
configure. Nothing is sent anywhere else, and no analytics or telemetry are
collected.

## Contributing

Pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md) for
ground rules and setup. Bug reports: open an [issue](../../issues) with
the bug report form. Security issues: see [SECURITY.md](SECURITY.md).

## License

Apache License 2.0 — see [LICENSE](LICENSE).