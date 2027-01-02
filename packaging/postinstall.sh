#!/bin/sh
# Never starts the agent on a fresh install: endpoint must be set first.
# On upgrade, restarts it if it was running.
# The user the service runs as (packaging/oxipulse.service).
getent group oxipulse >/dev/null || groupadd --system oxipulse
getent passwd oxipulse >/dev/null || useradd --system --gid oxipulse \
  --no-create-home --home-dir / --shell /usr/sbin/nologin oxipulse
systemctl daemon-reload >/dev/null 2>&1 || true
if systemctl is-active --quiet oxipulse 2>/dev/null; then
  systemctl restart oxipulse || true
elif ! systemctl is-enabled --quiet oxipulse 2>/dev/null; then
  echo "OxiPulse installed. Set endpoint in /etc/oxipulse/config.toml, then run:"
  echo "  sudo systemctl enable --now oxipulse"
fi
