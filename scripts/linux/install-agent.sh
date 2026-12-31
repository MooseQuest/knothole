#!/usr/bin/env bash
# knothole: install the Woodpecker agent (and optional Cloudflare Access tunnel client)
# inside the isolated Linux host. Run as a normal user with sudo. Debian/Ubuntu.
#
# Secrets are typed at hidden prompts (read -rs). Nothing secret is echoed or logged;
# the status file only records names and lengths.
#
#   ./install-agent.sh [path/to/knothole.conf]
set -euo pipefail

CONF="${1:-knothole.conf}"
[ -f "$CONF" ] || { echo "Config not found: $CONF (copy knothole.conf.example first)"; exit 2; }
# shellcheck disable=SC1090
. "$CONF"

: "${AGENT_NAME:?set AGENT_NAME}"
: "${AGENT_LABELS:?set AGENT_LABELS}"
: "${MAX_WORKFLOWS:=2}"
: "${MEM_LIMIT_BYTES:=5368709120}"
: "${WOODPECKER_VERSION:=v3.16.0}"
TUNNEL_HOSTNAME="${TUNNEL_HOSTNAME:-}"
SERVER_GRPC="${SERVER_GRPC:-}"

ETC=/etc/knothole
LOG="$HOME/knothole-setup-status.txt"
: > "$LOG"
st() { echo "$*" | tee -a "$LOG"; }
trap 'st "FAILED at line $LINENO"' ERR

command -v docker >/dev/null || { echo "Docker is not installed. See docs for your platform."; exit 2; }
sudo -v
st "START $(date -Is)"
sudo install -d -m 0700 -o root -g root "$ETC"

if [ -n "$TUNNEL_HOSTNAME" ]; then
  # ---- 1. cloudflared from Cloudflare's apt repo
  sudo mkdir -p --mode=0755 /usr/share/keyrings
  curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg | sudo tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null
  echo 'deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main' \
    | sudo tee /etc/apt/sources.list.d/cloudflared.list >/dev/null
  sudo apt-get update -qq
  sudo env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get install -y cloudflared
  st "cloudflared: $(cloudflared --version 2>&1 | head -1)"

  # ---- 2. Access service token (hidden prompts)
  sudo install -m 0600 -o root -g root /dev/null "$ETC/tunnel.env"
  read -rs -p 'Cloudflare Access service token CLIENT ID: ' v1; echo
  read -rs -p 'Cloudflare Access service token CLIENT SECRET: ' v2; echo
  printf 'TUNNEL_SERVICE_HOSTNAME=%s\nTUNNEL_SERVICE_URL=127.0.0.1:9000\nTUNNEL_SERVICE_TOKEN_ID=%s\nTUNNEL_SERVICE_TOKEN_SECRET=%s\n' \
    "$TUNNEL_HOSTNAME" "$v1" "$v2" | sudo tee "$ETC/tunnel.env" >/dev/null
  unset v1 v2

  # ---- 3. systemd unit: local listener on 127.0.0.1:9000 that dials OUT to Cloudflare
  sudo tee /etc/systemd/system/knothole-tunnel.service >/dev/null <<EOF
[Unit]
Description=knothole: Cloudflare Access TCP client to the Woodpecker gRPC port
After=network-online.target
Wants=network-online.target

[Service]
EnvironmentFile=$ETC/tunnel.env
ExecStart=/usr/bin/cloudflared access tcp
Restart=always
RestartSec=5
DynamicUser=yes
StateDirectory=knothole-tunnel
Environment=HOME=/var/lib/knothole-tunnel
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes

[Install]
WantedBy=multi-user.target
EOF
  sudo systemctl daemon-reload
  sudo systemctl enable --now knothole-tunnel
  sleep 5
  st "tunnel service: $(systemctl is-active knothole-tunnel || true)"

  # ---- 4. prove gRPC reaches the server: HTTP 415 means "the server answered, but this isn't gRPC"
  code=$(curl -sS --http2-prior-knowledge -o /dev/null -m 20 -w '%{http_code}' http://127.0.0.1:9000/ || true)
  st "gRPC probe: ${code:-none} (want 415)"
  if [ "$code" != "415" ]; then
    st "STOPPED before starting the agent. Check the Access policy and the service token."
    exit 1
  fi
  WP_SERVER="127.0.0.1:9000"; WP_SECURE=false
else
  [ -n "$SERVER_GRPC" ] || { echo "Set TUNNEL_HOSTNAME or SERVER_GRPC in $CONF"; exit 2; }
  WP_SERVER="$SERVER_GRPC"; WP_SECURE=true
fi

# ---- 5. agent env file (agent secret typed at a hidden prompt)
sudo install -m 0600 -o root -g root /dev/null "$ETC/agent.env"
read -rs -p 'Woodpecker AGENT SECRET (from the server UI): ' v3; echo
{
  echo "WOODPECKER_SERVER=$WP_SERVER"
  echo "WOODPECKER_GRPC_SECURE=$WP_SECURE"
  echo "WOODPECKER_AGENT_SECRET=$v3"
  echo "WOODPECKER_HOSTNAME=$AGENT_NAME"
  echo "WOODPECKER_AGENT_LABELS=$AGENT_LABELS"
  echo "WOODPECKER_MAX_WORKFLOWS=$MAX_WORKFLOWS"
  echo "WOODPECKER_BACKEND=docker"
  echo "WOODPECKER_BACKEND_DOCKER_LIMIT_MEM=$MEM_LIMIT_BYTES"
  echo "WOODPECKER_BACKEND_DOCKER_LIMIT_MEM_SWAP=$MEM_LIMIT_BYTES"
  echo "WOODPECKER_HEALTHCHECK_ADDR=127.0.0.1:3000"
  echo "WOODPECKER_LOG_LEVEL=info"
} | sudo tee "$ETC/agent.env" >/dev/null
unset v3
st "agent secret length: $(sudo awk -F'WOODPECKER_AGENT_SECRET=' '/AGENT_SECRET/{print length($2)}' "$ETC/agent.env")"

# ---- 6. start the agent
sudo docker rm -f knothole-agent >/dev/null 2>&1 || true
sudo docker run -d --name knothole-agent --restart unless-stopped \
  --network host \
  --env-file "$ETC/agent.env" \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -v knothole-agent-config:/etc/woodpecker \
  "woodpeckerci/woodpecker-agent:${WOODPECKER_VERSION}" >/dev/null
sleep 20
st "agent: $(sudo docker inspect --format '{{.State.Status}} {{.State.Health.Status}}' knothole-agent)"
st "log problems: $(sudo docker logs --tail 50 knothole-agent 2>&1 | grep -ciE 'rpc error|unauthenticated|connection refused' || true)"
st "DONE $(date -Is)"
echo
echo "Next: in the Woodpecker UI the agent should show as connected. Create a draft pipeline that"
echo "targets its labels, and keep the agent paused until you have watched it for a day."
