# OxiPulse

**A small Rust agent that sends your servers' host metrics to any OpenTelemetry (OTLP) backend.**

One binary (about 4 MB download), installed as a systemd or Windows service. It collects CPU, memory, swap, disk, network, load average and uptime, and pushes them over OTLP/gRPC to your own collector, Grafana/Prometheus, any OTLP-compatible vendor, or [SecuryBlack Cloud][urls.securyblack].

[![License: Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/securyblack/oxi-pulse)](https://github.com/securyblack/oxi-pulse/releases/latest)
[![Arch](https://img.shields.io/badge/arch-x86__64%20%7C%20aarch64-informational?logo=linux&logoColor=white)](https://github.com/securyblack/oxi-pulse/releases)
[![OpenTelemetry](https://img.shields.io/badge/protocol-OTLP%2FgRPC-blueviolet)](https://opentelemetry.io/)
[![Website](https://img.shields.io/badge/website-securyblack.com-33E1BF)](https://securyblack.com/en/agents/oxipulse)

<p align="center">
  <img src="assets/oxipulse-banner.png" alt="OxiPulse" width="560" />
</p>

- **Light.** On Linux, 11 MB of RSS (3.5 MB private) and 0.01 % of one CPU core at the default 30 s interval; node_exporter used 24 MB and the OTel Collector's hostmetrics receiver 204 MB in the same run. On Windows 11, 15.5 MB of private memory and 0.07 % of one core. Method and reproducible script in [bench/](bench/README.md).
- **Vendor-neutral.** Standard OTLP. No account needed, no hardcoded backend.
- **Offline buffer.** Keeps up to 72 h of metrics (default) while the backend is unreachable and sends them, with their original timestamps, when it comes back. About 2-3 KB per interval in memory, so roughly 20 MB after a full 72 h outage.
- **Self-updating, optionally.** Checks GitHub Releases daily; turn it off with `auto_update = false`.
- **Private by default.** With a non-SecuryBlack endpoint it talks only to your endpoint and GitHub. See [what it sends](#what-oxipulse-sends-and-where).

---

## Quickstart: your own Prometheus + Grafana

On the machine that will store the metrics (needs Docker):

```bash
git clone https://github.com/securyblack/oxi-pulse && cd oxi-pulse/examples/prometheus-grafana
docker compose up -d
```

On every Linux host you want to monitor:

```bash
curl -fsSL https://install.securyblack.com/oxipulse | sudo bash -s -- --endpoint http://<collector-host>:4317
```

Open Grafana on `http://<collector-host>:3000`: the home page is a ready-made OxiPulse dashboard with every host. Details in [examples/prometheus-grafana](examples/prometheus-grafana/README.md).

Prefer to read the installer first? It is [scripts/install.sh](scripts/install.sh) (and [install.ps1](scripts/install.ps1) for Windows). You can also download the binary from [Releases][urls.releases] and run it yourself.

---

## Where to send metrics

| Backend | How |
|---|---|
| **Your own stack** (OTel Collector, Prometheus, Grafana, VictoriaMetrics, SigNoz, OpenObserve, Uptrace…) | Point `endpoint` at its OTLP/gRPC receiver. Tested guides for [SigNoz, OpenObserve, Uptrace and VictoriaMetrics](docs/backends/) |
| **An OTLP vendor** | Their OTLP/gRPC endpoint, with the API key as `token` (Bearer) or in [`headers`](docs/backends/#headers) |
| **[SecuryBlack Cloud][urls.securyblack]** | Hosted dashboards, alerts and security audit for your servers, with a free Hobby plan for one server. Add a server in the [panel][urls.securyblack_app] and copy the install command, which already includes endpoint and token |

---

## Installation

### Linux

```bash
curl -fsSL https://install.securyblack.com/oxipulse | sudo bash -s -- --endpoint <OTLP endpoint> [--token <TOKEN>] [--no-auto-update]
```

Without arguments the script asks interactively. It downloads the release for your architecture, verifies its SHA-256 checksum, writes `/etc/oxipulse/config.toml` and installs a systemd service.

### Debian, Ubuntu (.deb) and RHEL, Rocky, Fedora (.rpm)

Each [release][urls.releases] has packages for amd64 and arm64, if you prefer your package manager to a script. Replace the version with the latest one:

```bash
# Debian / Ubuntu
curl -fsSLO https://github.com/securyblack/oxi-pulse/releases/download/v0.5.5/oxipulse_0.5.5_amd64.deb
sudo apt install ./oxipulse_0.5.5_amd64.deb

# RHEL / Rocky / Alma / Fedora
sudo dnf install https://github.com/securyblack/oxi-pulse/releases/download/v0.5.5/oxipulse-0.5.5-1.x86_64.rpm
```

The package installs `/usr/bin/oxipulse` and a systemd service but does not start it. Set `endpoint` (and `token` if needed) in `/etc/oxipulse/config.toml`, then `sudo systemctl enable --now oxipulse`. Self-update is off; upgrades come from installing the next package, which keeps your config.

Proxmox VE (node, LXC containers, VMs): see [docs/proxmox.md](docs/proxmox.md).

Ansible: the [`securyblack.oxipulse`](ansible/) collection installs the package, writes the config and enables the service on Debian, Ubuntu and RHEL-family hosts.

### Docker

Multi-arch image (amd64, arm64) on GitHub Container Registry. Run it with the host network, so it sees the host's interfaces and hostname, and the host's `/` mounted read-only, so it sees the host's disks:

```bash
docker run -d --name oxipulse --restart unless-stopped   --network host   -v /:/hostfs:ro   -e OXIPULSE_HOST_ROOT=/hostfs   -e OXIPULSE_ENDPOINT=http://<collector-host>:4317   ghcr.io/securyblack/oxipulse:latest
```

Or with Compose:

```yaml
services:
  oxipulse:
    image: ghcr.io/securyblack/oxipulse:latest
    network_mode: host
    volumes:
      - /:/hostfs:ro
    environment:
      OXIPULSE_HOST_ROOT: /hostfs
      OXIPULSE_ENDPOINT: http://<collector-host>:4317
      # OXIPULSE_TOKEN: <token>
    restart: unless-stopped
```

All [configuration](#configuration) goes through `OXIPULSE_*` variables. The container runs as a non-root user, logs to stdout (`docker logs oxipulse`) and does not update itself: pull a new tag instead. Pin a version (`ghcr.io/securyblack/oxipulse:0.5.5`) if you prefer.

### Windows (PowerShell as Administrator)

```powershell
$script = irm https://install.securyblack.com/oxipulse
& ([scriptblock]::Create($script)) -Endpoint "https://collector.example.com:4317"
```

`-Token "<TOKEN>"` and `-NoAutoUpdate` are optional.

### Pre-built binaries

| Platform          | Asset                                        |
|-------------------|----------------------------------------------|
| Linux x86\_64     | `oxipulse-x86_64-unknown-linux-gnu.tar.gz`   |
| Linux arm64       | `oxipulse-aarch64-unknown-linux-gnu.tar.gz`  |
| Windows x86\_64   | `oxipulse-x86_64-pc-windows-msvc.zip`        |

Each asset has a `.sha256` file next to it on the [Releases page][urls.releases].

### Build from source

```bash
git clone https://github.com/securyblack/oxi-pulse && cd oxi-pulse
cargo build --release
```

Requires Rust 1.85+ (edition 2024).

---

## Configuration

`/etc/oxipulse/config.toml` on Linux, `C:\ProgramData\oxipulse\config.toml` on Windows. Environment variables override the file.

```toml
endpoint = "http://collector.example.com:4317"   # required, OTLP/gRPC
token    = ""                                    # optional, sent as Authorization: Bearer

interval_secs   = 30      # collection and export interval
buffer_max_size = 8640    # exports kept while offline (8640 x 30 s = 72 h)
auto_update     = true    # daily self-update from GitHub Releases
latency_targets = []      # host:port list to measure TCP connect time to; empty = none
# telemetry_enabled = false  # usage ping to SecuryBlack, see below

# [headers]               # extra gRPC headers, e.g. for OpenObserve or Uptrace
# organization = "default"
```

| Variable | Setting |
|---|---|
| `OXIPULSE_ENDPOINT` | `endpoint` |
| `OXIPULSE_TOKEN` | `token` |
| `OXIPULSE_HEADERS` | `headers` (`key=value,key=value`) |
| `OXIPULSE_INTERVAL_SECS` | `interval_secs` |
| `OXIPULSE_BUFFER_MAX` | `buffer_max_size` |
| `OXIPULSE_AUTO_UPDATE` | `auto_update` (`true`/`false`) |
| `OXIPULSE_LATENCY_TARGETS` | `latency_targets` (comma-separated) |
| `OXIPULSE_TELEMETRY` | `telemetry_enabled` (`true`/`false`) |
| `OXIPULSE_HOST_ROOT` | where the host's `/` is mounted when running in a container (Docker image) |
| `RUST_LOG` | log level (`info` by default) |

---

## Metrics

Names follow the [OpenTelemetry semantic conventions for system metrics](https://opentelemetry.io/docs/specs/semconv/system/system-metrics/), the same ones the OTel Collector's hostmetrics receiver uses, so queries and dashboards work for both. Prometheus names are as they appear through the OTel Collector's Prometheus exporter:

| OTLP name | Prometheus name | Unit | Attributes / notes |
|---|---|---|---|
| `system.cpu.utilization` | `system_cpu_utilization_ratio` | 0-1 | All cores together |
| `system.cpu.logical.count` | `system_cpu_logical_count` | CPUs | |
| `system.cpu.load_average.1m` / `5m` / `15m` | `system_cpu_load_average_1m` … | | Not sent on Windows |
| `system.memory.usage` | `system_memory_usage_bytes` | bytes | `state`: `used`, `free` |
| `system.memory.limit` | `system_memory_limit_bytes` | bytes | Total memory |
| `system.paging.usage` | `system_paging_usage_bytes` | bytes | Swap. `state`: `used`, `free`. Not sent without swap |
| `system.filesystem.usage` | `system_filesystem_usage_bytes` | bytes | `device`, `mountpoint`, `type`, `state`: `used`, `free` |
| `system.network.io` | `system_network_io_bytes_total` | bytes | Counter. `device`, `direction`: `receive`, `transmit`. Use `rate()` |
| `system.uptime` | `system_uptime_seconds` | s | |
| `system.network.latency` | `system_network_latency_milliseconds` | ms | OxiPulse only, no convention exists. TCP connect time per `target`, `status`: `success`, `failure` (value -1) |
| `system.filesystem.inodes.usage` | `system_filesystem_inodes_usage` | inodes | `device`, `mountpoint`, `state`: `used`, `free`. Not sent where the filesystem has no fixed inode table (btrfs) or on Windows |

On Linux, also:

| Metric | Prometheus | Unit | Notes |
|---|---|---|---|
| `system.cpu.mode.utilization` | `system_cpu_mode_utilization_ratio` | 0-1 | `cpu.mode`: `steal`, `iowait`. Since the previous collection |
| `system.pressure.stall` | `system_pressure_stall_ratio` | 0-1 | PSI: share of time tasks waited on a resource since the previous collection. `resource`: `cpu`, `memory`, `io`; `kind`: `some`, `full` (not for `cpu`). Kernel 4.20+ |
| `system.oom_kills` | `system_oom_kills` | processes | Killed by the OOM killer since the previous collection |
| `system.systemd.units.failed` | `system_systemd_units_failed` | units | Not sent without systemd |
| `system.thread.count` | `system_thread_count` | threads | |
| `system.service.memory.usage` | `system_service_memory_usage_bytes` | bytes | Per systemd service (cgroup v2), `service.unit`. The 10 with most memory plus the 10 with most CPU |
| `system.service.cpu.utilization` | `system_service_cpu_utilization_ratio` | 0-1 | Same services, fraction of all CPUs |

Rates and per-interval values start at the second collection.

Resource attributes on every series: `host.name`, `host.os.name`, `host.os.version`, `host.kernel.version`, `host.cpu.model`, `service.name`, `service.version`.

Usage metrics are sent as gauges rather than the spec's UpDownCounter; in Prometheus the series are identical. Versions before 0.4.0 used other names (`system.cpu.usage`, `system.memory.used`, `system.disk.used`, …); see the [changelog](CHANGELOG.md).

---

## What OxiPulse sends, and where

| Destination | When | What |
|---|---|---|
| Your `endpoint` | Every `interval_secs` | The metrics above. Your `token`, if set |
| GitHub Releases | Once a day, unless `auto_update = false` | Latest-release check, and the new binary if there is one |
| Latency targets | Every interval | A TCP connect, to measure latency |
| `api.securyblack.com` | **Only** if the endpoint is SecuryBlack Cloud, or you set `telemetry_enabled = true` | Agent version, OS, arch, interval, uptime, exported-metric count, buffer usage and last error kind. No metric values |

With any other endpoint and default settings, OxiPulse never contacts SecuryBlack and your token only goes to your own endpoint. Details, including privileges, in [SECURITY.md](SECURITY.md).

---

## Known limitations

- The Linux service runs as **root** (the self-updater needs to replace the binary). See [SECURITY.md](SECURITY.md) to run it unprivileged with `auto_update = false`.
- The self-updater only installs signed archives (since 0.4.5), but the signature does not cover the version number: someone able to publish a release could ship an older signed build under a newer tag.
- No macOS build and no per-container (Docker) metrics yet.

---

## Service management

### Linux (systemd)

```bash
systemctl status oxipulse
journalctl -fu oxipulse
systemctl restart oxipulse

# Uninstall
systemctl disable --now oxipulse && rm -rf /usr/local/bin/oxipulse /etc/systemd/system/oxipulse.service /etc/oxipulse
```

### Windows (PowerShell)

```powershell
Get-Service OxiPulse
Restart-Service OxiPulse

# Uninstall
Stop-Service OxiPulse; sc.exe delete OxiPulse
```

Logs are written next to the config file (`/etc/oxipulse`, `C:\ProgramData\oxipulse`).

---

## Contributing

OxiPulse is open source and contributions are welcome.

1. Fork the repository
2. Create a feature branch: `git checkout -b feat/my-feature`
3. Commit your changes following [Conventional Commits][urls.conventional_commits]
4. Open a pull request

Please read our [Code of Conduct][urls.code_of_conduct] before contributing.

### Development

```bash
# Run against a local OTLP collector (e.g. examples/prometheus-grafana).
# Logs go next to the config (/etc/oxipulse or C:\ProgramData\oxipulse),
# so the process needs write access there.
OXIPULSE_ENDPOINT=http://localhost:4317 OXIPULSE_AUTO_UPDATE=false cargo run

# Build for all platforms (requires WSL2 on Windows for Linux targets)
cargo build --release --target x86_64-unknown-linux-gnu
cargo build --release --target x86_64-pc-windows-msvc
```

---

## Releases

OxiPulse follows [Semantic Versioning][urls.semver]. Every push to a `v*` tag
triggers the CI/CD pipeline, which cross-compiles binaries for all supported
platforms into a draft on [GitHub Releases][urls.releases]. The archives are then
signed offline with an ed25519 key (zipsign), get their SHA256 checksums and the
release is published. The installer checks the SHA256; the self-updater checks
the signature.

Unless `auto_update = false`, the agent checks for a new release every 24 hours
and applies it, restarting through the service manager.

---

## Other SecuryBlack agents

OxiPulse is maintained by [SecuryBlack](https://securyblack.com), which also publishes these Apache-2.0 agents:

| Agent | Core Focus | Official Website | Repository |
| :--- | :--- | :--- | :--- |
| **OxiPulse** | Server telemetry and OTLP metrics | [securyblack.com](https://securyblack.com/en/agents/oxipulse) | [securyblack/oxi-pulse](https://github.com/securyblack/oxi-pulse) |
| **FerroSentry** | Server security audit | [securyblack.com](https://securyblack.com/en/agents/ferrosentry) | [securyblack/ferro-sentry](https://github.com/securyblack/ferro-sentry) |
| **CupraFlow** | Domains, HTTPS and traffic for your apps | [securyblack.com](https://securyblack.com/en/agents/cupraflow) | [securyblack/cupra-flow](https://github.com/securyblack/cupra-flow) |
| **CromoForge** | Docker containers, logs & PostgreSQL management | [securyblack.com](https://securyblack.com/en/agents/cromoforge) | [securyblack/cromo-forge](https://github.com/securyblack/cromo-forge) |
| **TitanVault** | Backups to S3-compatible storage, with restore | [securyblack.com](https://securyblack.com/en/agents/titanvault) | [securyblack/titan-vault](https://github.com/securyblack/titan-vault) |

All of them can report to [SecuryBlack Cloud](https://securyblack.com).

---

## License

OxiPulse is licensed under the [Apache License, Version 2.0][urls.license].

All dependencies are compatible with Apache 2.0 (MIT, Apache-2.0, or BSD licensed).

---

<p align="center">
  Maintained by <strong><a href="https://securyblack.com">SecuryBlack</a></strong>
  &nbsp;&mdash;&nbsp;
  <a href="https://github.com/securyblack/oxi-pulse/security/policy">Security Policy</a>
  &nbsp;&mdash;&nbsp;
  <a href="https://github.com/securyblack/oxi-pulse/blob/main/LICENSE">Apache 2.0 License</a>
</p>

[urls.rust]: https://www.rust-lang.org/
[urls.otel]: https://opentelemetry.io/
[urls.otel_semconv]: https://opentelemetry.io/docs/specs/semconv/system/
[urls.securyblack]: https://securyblack.com
[urls.securyblack_app]: https://app.securyblack.com
[urls.releases]: https://github.com/securyblack/oxi-pulse/releases/latest
[urls.security_policy]: https://github.com/securyblack/oxi-pulse/security/policy
[urls.license]: https://github.com/securyblack/oxi-pulse/blob/main/LICENSE
[urls.code_of_conduct]: https://github.com/securyblack/oxi-pulse/blob/main/CODE_OF_CONDUCT.md
[urls.conventional_commits]: https://www.conventionalcommits.org/
[urls.semver]: https://semver.org/

## Maintainer context (workspace)

English is the primary language for this repository's public documentation. Shared product decisions, commercial terms and the backlog live in the [workspace wiki](../sb-wiki/Índice.md), [current state](../sb-wiki/Producto/Estado%20actual.md) and [product log](../sb-wiki/Producto/Bitácora.md). These links require `sb-wiki` as a sibling checkout. Keep agent-specific usage and technical contracts here; update shared decisions in the wiki.
