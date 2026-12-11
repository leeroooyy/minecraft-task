#!/bin/bash
set -euo pipefail

cat > /etc/systemd/system/minecraft.service <<'UNIT'
[Unit]
Description=Minecraft: Java Edition server
After=network-online.target
Wants=network-online.target

[Service]
User=minecraft
Group=minecraft
WorkingDirectory=/opt/minecraft
ExecStart=/usr/local/bin/minecraft-server
SuccessExitStatus=0 143
Restart=on-failure
RestartSec=10
TimeoutStopSec=90

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable minecraft.service

if systemctl is-active --quiet firewalld; then
  firewall-cmd --permanent --add-port=25565/tcp
  firewall-cmd --reload
fi
if command -v ufw >/dev/null && [[ "$(ufw status)" == *"Status: active"* ]]; then
  ufw allow 25565/tcp
fi
