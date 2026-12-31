#!/usr/bin/env bash
# knothole: a tiny health sampler. Every 5 minutes it appends COUNTS and STATUSES only
# (never log text, never values) to /var/log/knothole-health.log, which anyone can read.
#
# Remove with:
#   sudo systemctl disable --now knothole-health.timer
#   sudo rm /etc/systemd/system/knothole-health.* /usr/local/sbin/knothole-health-sample
set -euo pipefail
sudo -v
sudo tee /usr/local/sbin/knothole-health-sample >/dev/null <<'EOF'
#!/usr/bin/env bash
ts=$(date -Is)
tun=$(systemctl is-active knothole-tunnel 2>/dev/null || true)
tunr=$(systemctl show knothole-tunnel -p NRestarts --value 2>/dev/null || echo 0)
tune=$(journalctl -u knothole-tunnel --no-pager -o cat 2>/dev/null | grep -ciE ' ERR |retry|connection lost' || true)
ag=$(docker inspect --format '{{.State.Status}} {{.State.Health.Status}} docker_restarts={{.RestartCount}}' knothole-agent 2>&1 | head -1)
age=$(docker logs knothole-agent 2>&1 | grep -ciE 'rpc error|unauthenticated|connection refused|reconnect|transport is closing|unavailable' || true)
hz=$(curl -s -m 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:3000/healthz || true)
echo "$ts tunnel=$tun tunnel_restarts=$tunr tunnel_err_lines=$tune agent=[$ag] agent_err_lines=$age healthz=$hz" >> /var/log/knothole-health.log
EOF
sudo chmod 755 /usr/local/sbin/knothole-health-sample
sudo install -m 0644 /dev/null /var/log/knothole-health.log
sudo tee /etc/systemd/system/knothole-health.service >/dev/null <<'EOF'
[Unit]
Description=knothole health sample (counts only)
[Service]
Type=oneshot
ExecStart=/usr/local/sbin/knothole-health-sample
EOF
sudo tee /etc/systemd/system/knothole-health.timer >/dev/null <<'EOF'
[Unit]
Description=knothole health sample every 5 minutes
[Timer]
OnBootSec=2min
OnUnitActiveSec=5min
[Install]
WantedBy=timers.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now knothole-health.timer
sudo systemctl start knothole-health.service
echo "--- first sample:"
tail -1 /var/log/knothole-health.log
