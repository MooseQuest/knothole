# Security notes

knothole reduces risk. It does not remove it. Read this before running code you didn't write.

## What the walls stop

- A job reaching your LAN, your router, your NAS or the host PC.
- A job connecting back to your public IP (a hairpin through your router).
- IPv6 routes around the rules.
- Anything connecting **in** to the VM.

## What they don't stop

- A job abusing the internet: mining, spam, attacking third parties. It has outbound web access.
- A job reading anything the agent can read: the agent secret and the tunnel token live in the VM (root-only files). Treat the VM as compromised if a job escapes its container. The agent mounts the Docker socket, which is root-equivalent inside the VM.
- A hypervisor escape. Rare, but not impossible; keep the host patched.
- Poisoned pipelines. If anyone can open a pull request that runs on this agent, they can run code on it.

## Rules we run by

1. **Public repos' pull requests do not run here.** Limit the agent to your own repos with a repo label.
2. **No credentials on the runner.** Deploys and anything with cloud keys stay on infrastructure you trust more.
3. **Nothing of yours in the VM**: no shared folders, no mapped drives, no copied credential files.
4. **Cap each job.** Memory limit per container, a small number of parallel workflows.
5. **Pause first.** Keep the agent paused for a day, watch `/var/log/knothole-health.log`, then enable it.
6. **Drill after every change** (`scripts/linux/drill.sh`).

## Secrets

- Typed at hidden prompts, written to files that only root can read.
- The setup status file records names and lengths only.
- `.gitignore` excludes `knothole.conf`, `*.env`, reports and keys. Check `git status` before every commit.

## Reporting a problem

Open a GitHub issue **without** secrets, hostnames or IPs. For a vulnerability, use GitHub's private security advisory on the repo.
