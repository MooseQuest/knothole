#!/usr/bin/env bash
# knothole drill: run INSIDE the isolated host. Proves the walls are up and the door still works.
# Prints PASS/FAIL per check and exits non-zero if any wall has a hole.
#
#   ./drill.sh [path/to/knothole.conf]
set -uo pipefail
CONF="${1:-knothole.conf}"
[ -f "$CONF" ] && . "$CONF"
HOME_PUBLIC_IP="${HOME_PUBLIC_IP:-}"
fails=0
ok()   { printf '  [ OK ] %s\n' "$*"; }
bad()  { printf '  [FAIL] %s\n' "$*"; fails=$((fails+1)); }
skip() { printf '  [SKIP] %s\n' "$*"; }

blocked() { # blocked <label> <host> <port>
  if timeout 5 bash -c "exec 3<>/dev/tcp/$2/$3" 2>/dev/null; then bad "$1 is REACHABLE ($2:$3)"; else ok "$1 blocked"; fi
}
open_() { # open_ <label> <url>
  code=$(curl -sS -o /dev/null -m 10 -w '%{http_code}' "$2" 2>/dev/null || true)
  if [ -n "$code" ] && [ "$code" != "000" ]; then ok "$1 reachable (HTTP $code)"; else bad "$1 NOT reachable"; fi
}

echo "walls (all of these must be blocked):"
gw=$(ip route | awk '/^default/{print $3; exit}')
if [ -n "$gw" ]; then
  for p in 22 80 443 445; do blocked "default gateway / host" "$gw" "$p"; done
else
  skip "no default gateway found"
fi
if [ -n "$HOME_PUBLIC_IP" ]; then
  for p in 80 443 7844; do blocked "your home public IP" "$HOME_PUBLIC_IP" "$p"; done
else
  skip "HOME_PUBLIC_IP not set in the config"
fi
if ip -6 addr show scope global 2>/dev/null | grep -q inet6; then bad "VM has a global IPv6 address"; else ok "no global IPv6 address"; fi
if curl -6 -sS -o /dev/null -m 5 https://ipv6.google.com 2>/dev/null; then bad "IPv6 internet works (it should not)"; else ok "IPv6 internet blocked"; fi

echo "door (these must work):"
open_ "GitHub"        https://github.com
open_ "Docker Hub"    https://registry-1.docker.io/v2/
open_ "Cloudflare apt" https://pkg.cloudflare.com
if [ -n "${TUNNEL_HOSTNAME:-}" ]; then
  code=$(curl -sS --http2-prior-knowledge -o /dev/null -m 20 -w '%{http_code}' http://127.0.0.1:9000/ 2>/dev/null || true)
  if [ "$code" = "415" ]; then ok "tunnel reaches your Woodpecker server (415 = it answered)"; else bad "tunnel probe returned ${code:-none} (want 415)"; fi
fi

echo "services:"
if command -v docker >/dev/null; then
  state=$(sudo docker inspect --format '{{.State.Status}} {{.State.Health.Status}}' knothole-agent 2>/dev/null || echo missing)
  case "$state" in "running healthy") ok "agent $state";; *) bad "agent: $state";; esac
fi

echo
if [ "$fails" -eq 0 ]; then echo "DRILL PASSED"; else echo "DRILL FAILED: $fails problem(s)"; exit 1; fi
