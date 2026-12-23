# UniProxy

[中文](README.md) | **English**

**An ultra-lightweight transparent split-routing proxy for generic Linux and routers.**

> Single static pure-Rust binary (~2.9 MB, ~2–3 MB RAM, zero `systemd` runtime dependency). Built around **simplicity, efficiency, and minimal intrusion**—runs cleanly on **Debian / Ubuntu hosts and gateways**, **OpenWrt**, dual-NIC soft routers, and stock-firmware routers alike.

---

## Dashboard Preview

![UniProxy Dashboard](homepage.png)

---

## Key Features

- **Minimal Intrusion**: Does not modify core system files, hijack package managers, write logs to disk, or lock you into a fixed install path (copy the files to install; disable autostart and remove the directory to uninstall cleanly with zero residue). Routes traffic strictly through isolated firewall chains, cleans up rules in `<0.1s` on stop or abnormal exit, and defaults to transparent proxy **disabled** on restart.
- **Preserves Hardware Offloading**: Automatically detects LAN bridges/interfaces (`br0`, `br-lan`, etc.) on routers and intercepts only DNS and rule-matched Fake-IP / CIDR traffic. **Direct traffic stays 100% on hardware NPU / FFE forwarding**.
- **Works Out of the Box on Generic Linux**: No `br0` required on desktops or servers—automatically uses `OUTPUT` + `SO_MARK` loopback-free interception, natively supporting both `nftables` (e.g. Debian 13) and `iptables`.
- **Minimal Exposed Ports**: Focused on transparent routing by default; `:2334` (HTTP/SOCKS5 mixed proxy) is **disabled by default** and can be toggled on demand from the web dashboard.
- **Rich Protocols & Modern Web UI**: Standalone pure-Rust protocol stack (not a sing-box wrapper) supporting **VLESS** (Reality / Encryption / Vision / WS / TLS), **Trojan**, **Shadowsocks** (`aes-128-gcm` / `aes-256-gcm` / `chacha20-ietf-poly1305` + `simple-obfs` HTTP), **Hysteria2**, **WireGuard** (pure-Rust Noise_IKpsk2 user-space IPv4 tunnel, zero extra dependencies), **OpenVPN** (user-space IPv4 tunnel), **SOCKS5**, and **HTTP / HTTPS** (TLS-encrypted `CONNECT`). Includes a built-in Web console (`:9090`, default password `admin`) with a unified **Import Node** menu (compatible with Sing-box outbound JSON fields, Clash YAML/JSON, share URIs, and Base64; HTTPS / WireGuard / OpenVPN configs are parsed locally in the browser before upload), resource charts, in-browser 5-minute log cache, subscriptions, and latency testing.

---

## How Routing Works

```mermaid
flowchart LR
    APP["Local Apps / LAN Devices"] -->|"UDP 53"| DNS["uniproxy DNS (:15353)"]
    DNS -->|"Direct domain -> upstream real IP"| DIRECT["Kernel Direct / Router NPU Offload (0% CPU)"]
    DNS -->|"Proxied domain -> Fake-IP (198.19.240.x)"| TPROXY["uniproxy TProxy (:12345)"]
    APP -->|"Direct IP"| DIRECT
    APP -->|"Fake-IP / Proxy CIDR (TCP)"| TPROXY --> OUT["VLESS / Trojan / SS / Hy2 / WG / OVPN / SOCKS5 / HTTP(S)"]
    APP -.->|"Manual proxy (optional :2334)"| TPROXY
```

- **Routers / Gateways**: Intercepts forwarded traffic via `PREROUTING -i <lan_if>`; unmatched traffic never enters userspace.
- **Generic Linux Hosts**: Intercepts local outbound traffic via `OUTPUT`; outbound dials are tagged with `SO_MARK` to prevent routing loops.

---

## Installation & Deployment

UniProxy does **not** require a fixed install path—deploy it to any readable/writable persistent directory by copying these files:

> Upgrading from legacy `zxproxy`? See the [ZXProxy Migration Guide](docs/migrate-from-zxproxy.md) (in Chinese) to preserve existing config and remove legacy files.

```text
<install-dir>/
├── uniproxy                 # Binary
├── uniproxy.sh              # Daemon & lifecycle script
└── devices/
    └── <device-alias>.sh    # Platform-specific autostart script
```

### Supported Device Scripts (`scripts/devices/`)

Device scripts only handle **platform-specific autostart** (enable, disable, status). All runtime and watchdog logic lives in `uniproxy.sh`:

| Device Alias | Platform / Model | Recommended Path | Autostart Mechanism |
| :--- | :--- | :--- | :--- |
| `generic_linux` | Generic Linux (Debian / Ubuntu / CentOS / Arch, etc.) | `/opt/uniproxy` | `systemd` / `/etc/rc.local` / `crontab` |
| `openwrt` | Generic OpenWrt devices | `/etc/uniproxy` | `/etc/init.d/uniproxy` (or `/etc/rc.local`) |
| `sr7410` | ZTE Wentian BE7200 Pro+ (`ZXSLC SR7410`) | `/Plugin/uniproxy` | `/Plugin/dlspeed_rt/dlspeed_monitor.sh` |
| `sr6211` | ZTE AX5400 Pro+ (`SR6211`) | `/status/uniproxy` | `/owdptsplugin/bin/owdpts/start.sh` |

> Other architecture-matching Linux routers can generally run the binary directly; only built-in autostart scripts are device-specific. PRs for new devices are welcome.

### Management Commands

Run from any `<install-dir>`:

```bash
<install-dir>/uniproxy.sh start                            # Start with self-healing watchdog (zero disk logs)
<install-dir>/uniproxy.sh stop                             # Stop and clean up firewall rules
<install-dir>/uniproxy.sh restart                          # Restart service
<install-dir>/uniproxy.sh status                           # Show running & transparent proxy status
<install-dir>/uniproxy.sh reset-password                   # Reset web console password to admin
<install-dir>/uniproxy.sh autostart enable <device-alias>  # Enable autostart (requires device alias)
<install-dir>/uniproxy.sh autostart disable <device-alias> # Disable autostart
<install-dir>/uniproxy.sh autostart status <device-alias>  # Check autostart status
```

---

### 1. Generic Linux (recommended: `/opt/uniproxy`)

#### Option A: Release Archive

```bash
tar -xzf uniproxy-<tag>-x86_64-unknown-linux-musl.tar.gz
sudo mkdir -p /opt/uniproxy/devices
sudo cp uniproxy uniproxy.sh /opt/uniproxy/
sudo cp devices/generic_linux.sh /opt/uniproxy/devices/
sudo chmod +x /opt/uniproxy/uniproxy /opt/uniproxy/uniproxy.sh

sudo /opt/uniproxy/uniproxy.sh start
sudo /opt/uniproxy/uniproxy.sh autostart enable generic_linux
```

#### Option B: Build from Source

```bash
# Recommended: static musl binary (example: x86_64)
rustup target add x86_64-unknown-linux-musl
sudo apt-get install -y musl-tools
CC_x86_64_unknown_linux_musl=musl-gcc \
cargo build --release --locked --target x86_64-unknown-linux-musl

# Or build with the host default target (outputs target/release/uniproxy)
# cargo build --release --locked
```

Deploy to `/opt/uniproxy`:

```bash
sudo mkdir -p /opt/uniproxy/devices
sudo cp target/x86_64-unknown-linux-musl/release/uniproxy scripts/uniproxy.sh /opt/uniproxy/
sudo cp scripts/devices/generic_linux.sh /opt/uniproxy/devices/
sudo chmod +x /opt/uniproxy/uniproxy /opt/uniproxy/uniproxy.sh

sudo /opt/uniproxy/uniproxy.sh start
sudo /opt/uniproxy/uniproxy.sh autostart enable generic_linux
```

Open `http://<lan-ip>:9090` (or `http://127.0.0.1:9090` locally; default password `admin`) to import nodes and enable transparent proxying.

---

### 2. OpenWrt (recommended: `/etc/uniproxy`)

```bash
tar -xzf uniproxy-<tag>-aarch64-unknown-linux-musl.tar.gz
mkdir -p /etc/uniproxy/devices
cp uniproxy uniproxy.sh /etc/uniproxy/
cp devices/openwrt.sh /etc/uniproxy/devices/
chmod +x /etc/uniproxy/uniproxy /etc/uniproxy/uniproxy.sh

/etc/uniproxy/uniproxy.sh start
/etc/uniproxy/uniproxy.sh autostart enable openwrt
```

---

### 3. ZTE Stock-Firmware Routers (`sr7410` / `sr6211`, offline SSH push)

> In AP / bridge mode, avoid global transparent proxying; enable the `:2334` manual proxy from the dashboard instead.
> Stock ZTE firmware lacks a full HTTPS download toolchain—use a Release archive or cross-compile locally and push over SSH (for persistent SSH setup, see [zte-router-telnet-ssh](https://github.com/geekdex/zte-router-telnet-ssh)).

#### Cross-compile (`aarch64-unknown-linux-musl`)

```bash
rustup target add aarch64-unknown-linux-musl
sudo apt-get install -y gcc-aarch64-linux-gnu

CC_aarch64_unknown_linux_musl=aarch64-linux-gnu-gcc \
AR_aarch64_unknown_linux_musl=aarch64-linux-gnu-ar \
cargo build --release --locked --target aarch64-unknown-linux-musl
```

#### Push via SSH

Example for `sr7410` (`/Plugin/uniproxy`). For `sr6211`, replace `/Plugin/uniproxy` with `/status/uniproxy` and `sr7410` with `sr6211`:

```bash
ssh sr7410 'mkdir -p /Plugin/uniproxy/devices && cat > /Plugin/uniproxy/uniproxy && chmod +x /Plugin/uniproxy/uniproxy' < target/aarch64-unknown-linux-musl/release/uniproxy
ssh sr7410 'cat > /Plugin/uniproxy/uniproxy.sh && chmod +x /Plugin/uniproxy/uniproxy.sh' < scripts/uniproxy.sh
ssh sr7410 'cat > /Plugin/uniproxy/devices/sr7410.sh' < scripts/devices/sr7410.sh

ssh sr7410 '/Plugin/uniproxy/uniproxy.sh start && /Plugin/uniproxy/uniproxy.sh autostart enable sr7410'
```

---

### 4. Upgrade & Uninstall

- **Upgrade**: Run `<install-dir>/uniproxy.sh stop`, replace `uniproxy`, `uniproxy.sh`, and `devices/<device-alias>.sh` (keep `state.json`), then run `start`.
- **Uninstall**:

```bash
<install-dir>/uniproxy.sh autostart disable <device-alias>
<install-dir>/uniproxy.sh stop
rm -rf <install-dir>
```

---

## Contributing a Device Script

To add autostart support for another router or OS, create `scripts/devices/<device-alias>.sh` (lowercase letters, digits, `_`, `-`), use the `$DIR` variable passed by `uniproxy.sh`, and implement these three POSIX `/bin/sh` functions:

- `device_autostart_enable`: register autostart to run `"$DIR/uniproxy.sh" start`
- `device_autostart_disable`: cleanly remove the autostart entry/snippet
- `device_autostart_status`: inspect and print the current autostart state

---

## Disclaimer & License

> [!WARNING]
> **Disclaimer**: This is a hobby project provided as-is at your own risk, with no warranty. Modifying device configurations or enabling low-level access may violate vendor terms, ISP terms, or local laws. This is not a commercial product and is unaffiliated with any hardware vendor or carrier. Always back up your stock configuration first.

- Licensed under the **[MIT License](https://opensource.org/licenses/MIT)**.
