<div align="center">

<div>
    <a href="https://resource.anywhere-proxy.com/Anywhere.dmg">
        <img width="100" height="100" alt="Anywhere" src="https://storage.argsment.com/Anywhere-AppIcon-iOS.png" />
    </a>
</div>

# Anywhere

**The best native proxy client for macOS.**

A native proxy client built entirely in Swift.
No Electron. No WebView. No sing-box wrapper. Pure protocol implementation from the ground up.

<div>
    <a href="https://resource.anywhere-proxy.com/Anywhere.dmg"><b>Download for Mac</b></a>
    <br>
    <sub>macOS 26 or later · Apple silicon and Intel</sub>
</div>

</div>

---

## Why Anywhere?

Most Mac proxy clients are an Electron or WebView shell around a Go core such as mihomo, sing-box, or Xray-core. Anywhere takes a different approach — it is a SwiftUI and AppKit app in which every protocol, every transport, the QUIC stack, and the TCP/IP stack are implemented natively in Swift. The result is a smaller binary, lower memory usage, tighter system integration, and no bridging overhead.

## Features

### Highlights

- **Native core** — Swift 6 with strict concurrency, the native AnywhereIP TCP/IP stack, the native AnywhereQUIC engine, and native BLAKE2b and BLAKE3. No Go or C++ core, no bridging layer, no third-party networking engines.
- **Native TLS stack** — TLS 1.2 and 1.3, client and server, implemented in Swift. Browser-exact ClientHello fingerprints for Chrome, Firefox, Safari, and Edge; Encrypted Client Hello from an inline configuration or from DNS HTTPS records; hybrid X25519 and ML-KEM key shares. The same stack terminates TLS for MITM and provides the handshake primitives for Reality.
- **Native QUIC stack** — AnywhereQUIC implemented in Swift, with BBR, CUBIC, and Brutal congestion control, connection migration, DATAGRAM frames, session resumption, and pluggable packet obfuscation. One engine serves Hysteria2, Nowhere, and XHTTP over HTTP/3.
- **Gateway** — route the other devices on your network through this Mac. Point a device's router and DNS at the Mac and its traffic enters the same routing, proxy, and MITM pipeline through kernel IP forwarding. The Gateway Utility window lists every device with its live traffic and lets each one have its own mode and MITM switch; a built-in profile server hands out the MITM certificate, and the Mac stays awake while the gateway is on.
- **Multi-stage routing** — domain-suffix tries, keyword automata, and CIDR tries classify each destination at DNS time, at connect time, and again from the sniffed TLS SNI. Bundled service, ad-block, and country-bypass rule sets are complemented by importable and subscribable `.arrs` rule sets.
- **Built-in MITM and Modules** — HTTPS terminated with a generated root CA, HTTP/1.1 and HTTP/2 rewritten by declarative rules or JavaScript, with separate switches for this Mac and for gateway devices. `.amod` modules bundle routing and MITM rule sets into one subscribable unit.
- **Purify and DNS** — block advertisements, QUIC, UDP, and WebRTC, prevent DNS leaks, and choose independent plain or DoH resolvers for proxy servers, subscriptions, ECH, local requests, and fallback. Host mappings, included and excluded routes, excluded domain suffixes, and switches to exclude local networks, APNs, cellular services, and device communication.
- **Scenes and Energy** — pick a mode for each Wi-Fi network, and switch to Strict Direct automatically when this Mac sits behind another Anywhere Gateway. Choose between the Blaze and Breeze power modes for peak throughput or energy efficiency.
- **Platform integration** — Control Center controls for the VPN, Global mode, and Direct mode; Shortcuts actions to connect, disconnect, select a proxy, set the mode, and update subscriptions; iCloud sync through CloudKit; Sparkle updates; a built-in throughput test; and alternate app icons.

### Protocols

| Protocol | Highlights |
| --- | --- |
| **[Nowhere](https://github.com/NodePassProject/Nowhere)** | TCP and UDP forwarding over TLS 1.3 or QUIC · Morph masking · dedicated TLS flows · QUIC streams and QUIC DATAGRAM |
| **VLESS** | VLESS Encryption · XTLS-RPRX-Vision · Reality with browser fingerprints · WebSocket, HTTPUpgrade, gRPC, and XHTTP transports · XHTTP over HTTP/1.1, HTTP/2, and HTTP/3 with upload/download detach and XMUX · XUDP |
| **Hysteria2** | Brutal congestion control · Salamander and Gecko obfuscation · UDP over QUIC DATAGRAM |
| **Sudoku** | Payload encoded as Sudoku-grid hints with per-direction ASCII or entropy layouts and randomly selected custom tables · KIP X25519 handshake with session rekeying · HTTP masquerade in legacy, stream, poll, and WebSocket modes · pure-downlink mode · native multiplexing |
| **Trojan** | Kept for subscription compatibility |
| **AnyTLS** | Kept for subscription compatibility |
| **Shadowsocks** | Shadowsocks · Shadowsocks 2022 |
| **SOCKS5** | Standard SOCKS5 Proxy · UDP ASSOCIATE |
| **RFC** | Standard `CONNECT` Proxy · HTTP/1.1 or HTTP/2 |

## Documentation

- [AJSON Subscriptions](https://github.com/NodePassProject/Anywhere/blob/main/Documentations/AJSON.md) — serving proxies in Anywhere's own subscription format: detection, the document and proxy fields for every protocol, templates, and stable proxy identities.
- [Routing Rule System](https://github.com/NodePassProject/Anywhere/blob/main/Documentations/Routing.md) — authoring routing rule sets and the `.arrs` import format: rule types, matching semantics, and the source-tier priority model.
- [MITM Rewrite System](https://github.com/NodePassProject/Anywhere/blob/main/Documentations/MITM.md) — authoring TLS interception rule sets and `process(ctx)` scripts: the import format, rule operations, rewrite actions, and the full `Anywhere` scripting API.
- [Modules](https://github.com/NodePassProject/Anywhere/blob/main/Documentations/Module.md) — bundling routing and MITM rule sets into one `.amod` module: the module model, the import format, subscription refresh, and the sync size limits.

## Local Control API

In **Toolbox → Personalization → Remote Control**, turn on **Allow Local Control** and copy the access token. This setting is off at launch. Changes in this pane take effect immediately. Rotate the token or apply a custom token to disconnect existing clients and invalidate the old token. Custom tokens are in memory only, must be different for local and network access, and use 24–128 ASCII letters, digits or `-._~`. Prefer randomly generated values. Quitting also revokes access.

Use HTTP/1.1 at `http://127.0.0.1:8788` with `Authorization: Bearer <token>` on every request. Treat the token like a password: it grants all operations below. Do not expose this listener to the public internet. Send one request at a time, without a body. For polling, send `Connection: keep-alive` and reuse the connection; idle connections close after 15 seconds.

| Method | Path | Result |
| --- | --- | --- |
| GET | `/api/status` | VPN state, mode, selected ID, available actions, traffic totals and TCP/UDP counts when available |
| GET | `/api/proxies` | Proxy and chain IDs, display names, kinds and selection state |
| GET | `/api/connections` | Current TCP/UDP counts and up to 200 active connection summaries: endpoint, protocol, state, route target, rule set, source device and byte totals |
| GET | `/api/rules` | Service rules and assignment targets grouped by source; excludes the separate ad-block setting |
| POST | `/api/rules/{id}/{policy}` | Updated rule only, including its new ID |
| POST | `/api/proxies/{uuid}` | Select a proxy or chain |
| POST | `/api/mode/{mode}` | Set a mode from the status response |
| POST | `/api/connect` or `/api/disconnect` | Connect or disconnect the VPN |
| POST | `/api/subscriptions/refresh` | Run Update All Subscriptions, including subscribed rule sets and modules |

Use the latest `rules[].id` as an opaque revision. The policy is `default`, `proxy`, `direct`, `reject` or a UUID from `sections[].items[].id`. Groups and subscriptions organize choices; they are not targets. Saving returns the app's current assignment, not confirmation that the tunnel has finished applying it.

On HTTP 401, obtain the current token. On HTTP 409, check the JSON `error`: refresh the catalog for `routingChanged`, finish local routing edits for `routingBusy`, or wait for a pending operation for `busy`. After a timeout, read the state before retrying a change.

### Optional private network access

Local control alone does not listen on any external interface. Enter the Mac's private IPv4 address and, optionally, one permitted client source IPv4. Leaving the client field blank allows connections from any reachable RFC 1918 or shared-address (100.64.0.0/10, including Tailscale) IPv4 client. It does not bypass TLS or bearer authentication. Never forward this port to the internet.

Enable **Private Network HTTPS** with one of two certificate sources:

- **Use Gateway Root CA:** use the existing gateway/MITM CA to issue a separate server certificate for the Mac IP, valid for up to seven days. No CA private key is exported or used as the server key. Devices that already trust that CA need no additional root. Toggle HTTPS off and back on after the CA or IP changes, or before the server certificate expires.
- **PKCS#12:** import a dedicated server identity with the Mac IP in its subject alternative names and a chain trusted by the client. Import is in memory; the app does not install or trust a root certificate on either device.

Connect to the displayed HTTPS address on port 8789 using the separate **Network Token**. The API and permissions are identical to local control. TLS 1.2 or newer is required. Turning off network access closes its sessions and invalidates its token without stopping local control. Turning off local control stops both listeners.

## Deep Links

Anywhere registers several URL schemes so external apps and websites can trigger proxy import directly.

### `anywhere://` Scheme

Every import deep link has the same shape: a host naming the action and a single `link`. The `link` is taken verbatim as everything after `?link=`, so the inner URL does **not** need to be percent-encoded, and only one link fits in a deep link. For example, `anywhere://add-proxy?link=https://example.com/sub?token=abc&foo=bar` works as expected.

#### Add Proxy

```
anywhere://add-proxy?link=<link>
```

`<link>` can be any URL the app supports: a subscription URL, a `nowhere://` link, a `vless://` link, an `ss://` link, etc.

#### Import Rule Set

```
anywhere://add-rule-set?link=<arrs-or-amrs-url>
```

Subscribe to a single routing (`.arrs`) or MITM (`.amrs`) rule set from a remote link; the kind is taken from the file extension. The app previews the rule set before importing. To ship several rule sets at once, bundle them in a module.

#### Import Module

```
anywhere://add-module?link=<amod-url>
```

Subscribe to a module (`.amod`) from a remote link. A module bundles routing and MITM rule sets; the app previews them before importing.

#### Activate License

```
anywhere://activate?key=<license-key>
```

Opens the License tool with the key filled in, ready to activate on this Mac.

### Proxy URI Schemes

Opening any of the following links on the Mac will open Anywhere and pre-fill the full URI in the Add Proxy view for import:

`nowhere://` · `vless://` · `hysteria2://` (`hy2://`) · `sudoku://` · `trojan://` · `anytls://` · `ss://` · `socks5://` (`socks://`) · `rfc://`

### Integration Example

Link from a webpage:

```html
<a href="anywhere://add-proxy?link=https://example.com/subscription">Import Subscription</a>
```

Open from another Mac app:

```swift
if let url = URL(string: "anywhere://add-proxy?link=nowhere://0123456789abcdef0123456789abcdef@host:443?net=udp") {
    NSWorkspace.shared.open(url)
}
```

Open from Terminal:

```sh
open "anywhere://add-proxy?link=https://example.com/subscription"
```

## License

The Anywhere **source code** is licensed under the [GNU General Public License v3.0](LICENSE). You are free to use, study, modify, and redistribute the source under the terms of that license.

Because Anywhere is GPLv3, anyone who distributes the app — original or modified — must, at a minimum:

- **Keep it open source** — provide the *complete corresponding source code* of their version to all recipients under the GPLv3, including every modification (GPLv3 §5 & §6). Shipping a binary without making its source available is not permitted.
- **Declare their changes** — carry prominent notices stating that the files were changed, with the date of each change (GPLv3 §5a), and preserve all existing copyright, license, and attribution notices.
- **License the whole under the same terms** — release the entire modified work under the GPLv3, adding no further restrictions on the code itself.

## Trademarks & Branding

The GPLv3 applies to the **source code only**. It does **not** grant any right to use the Anywhere name or branding. The following are proprietary and are **not** covered by the GPLv3 or any other open-source license:

- The names **"Anywhere"** and **"Anywhere Proxy"**
- The **Anywhere app icon**, together with any other Anywhere logos, marks, and brand assets

These remain the exclusive property of NodePassProject and may not be used without prior written permission, except for fair nominative references to the official app.

**Argsment Limited** is the official issuer and publisher of the Anywhere app (including the App Store release and the Mac release) and is fully authorized to act for and represent Anywhere and the NodePassProject team in all matters — including any licensing of, or permission to use, the names, app icon, and brand assets above. Requests for permission may be directed to Argsment Limited.

Restricting use of these marks is **not** an "additional restriction" forbidden by the GPL — GPLv3 §7(e) expressly lets the copyright holder decline to grant trademark rights, so the open-source obligations above and the branding terms here are fully consistent.

In addition to the GPLv3 obligations above, if you fork, build, or redistribute this project you **must remove or replace** the "Anywhere" and "Anywhere Proxy" names and the Anywhere app icon with your own branding before distribution. You may not publish a build under the "Anywhere" or "Anywhere Proxy" name, or carrying the Anywhere app icon, in any app store or elsewhere, in a way that could imply it is the official app or is endorsed by NodePassProject.

---

© 2026 NodePassProject. The Anywhere app is issued and published by **Argsment Limited**, which is fully authorized to represent Anywhere. **"Anywhere"**, **"Anywhere Proxy"**, and the Anywhere app icon are trademarks of NodePassProject and may not be used without permission.

If you find Anywhere useful, consider starring the repo. It helps others discover it.
