# knothole

**Safe, self-hosted CI runners on your home PC or Mac.**

Your CI bill is paying for a computer you already own. knothole turns a spare
PC or Mac into a [Woodpecker CI](https://woodpecker-ci.org) runner that sits in a
walled-off VM, so a bad job can't touch your files or your home network. If your
machine goes down, an optional on-demand cloud agent takes over.

```
 your Woodpecker server  <--- dials OUT only ---  [ VM: agent + Docker jobs ]  on your PC or Mac
      (cloud)               Cloudflare Tunnel        walls: LAN, router, files, IPv6, inbound
```

> Not affiliated with the Woodpecker CI project. The mascot is original art.

## What you get

- **A walled VM.** Jobs run in Docker inside a VM that can reach the internet and nothing else.
- **Outbound-only.** The agent dials your server through a Cloudflare Tunnel. No port is opened on your router.
- **A drill.** One script proves the walls are up and the door still works.
- **A health log.** Counts and statuses only, every 5 minutes, no secrets.
- **Secrets stay yours.** Tokens are typed at hidden prompts and stored root-only. Nothing is echoed or logged.

## Status

| Platform | State |
| --- | --- |
| Windows 11 (Hyper-V + Ubuntu VM) | **Working, in a trial run.** Everything below is written from this setup. One real pipeline has passed on it so far, and a longer soak is still under way. |
| Linux host (KVM or a spare box) | Same Linux scripts; isolation is yours to configure. Untested end to end. |
| macOS (Lima VM) | Documented, **untested**. PRs and bug reports welcome. |

Be honest with yourself about the threat model: read [docs/security.md](docs/security.md) before you let it run code from pull requests.

## Quick start

1. Pick your path: [Windows](docs/windows.md) | [Mac](docs/mac.md) | [Linux](docs/linux.md) | [Claude Code does it for you](docs/claude-code.md).
2. `cp knothole.conf.example knothole.conf` and fill it in. It is git-ignored and holds no secrets.
3. Build the VM, wall it off (`scripts/windows/isolate-vm.ps1` on Windows), then inside it:

   ```bash
   ./scripts/linux/install-agent.sh      # tunnel + agent; secrets typed at hidden prompts
   ./scripts/linux/health-timer.sh       # optional health log
   ./scripts/linux/drill.sh              # prove the walls
   ```

4. Keep the agent **paused** in the Woodpecker UI for a day. Watch the health log. Then run a draft pipeline on it.

## How it works

1. Your PC or Mac runs a VM. Everything that executes CI jobs lives in there.
2. A firewall on the VM's virtual network card blocks every private address (your LAN, your router,
   the host PC), your home public IP, all IPv6 and all inbound traffic. Web, Cloudflare Tunnel and time are allowed out.
3. Inside the VM a small tunnel client listens on `127.0.0.1:9000` and dials out to Cloudflare Access with a service token.
4. The Woodpecker agent talks to that local port. The server never connects in; the agent pulls its jobs.
5. Pipelines pick the agent by label, for example `location=home`. Credentialed jobs (deploys, anything with cloud keys) should stay on infrastructure you trust more.

## Layout

```
knothole.conf.example    settings, no secrets
scripts/windows/         isolate-vm.ps1 (Hyper-V port ACLs)
scripts/linux/           install-agent.sh, health-timer.sh, drill.sh
docs/                    windows, mac, linux, claude-code, security
site/                    the one-screen website (plain HTML, CSS, SVG)
```

## Contributing

Issues and pull requests are welcome, especially a tested macOS path and a Linux isolation recipe.
Please never paste a token, hostname or home IP into an issue.

## License

MIT. See [LICENSE](LICENSE).
