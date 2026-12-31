# Let Claude Code set it up

[Claude Code](https://claude.com/claude-code) can drive most of this for you, on Windows, macOS or Linux. You still type the secrets yourself.

## Ground rules (tell it these first)

- It may read this repo, run the scripts, and check the results.
- **You** type every password, token and key, at the hidden prompts. It must never ask you to paste a secret into chat, and never read the files in `/etc/knothole`.
- It must **not** open a port on your router, change your router or firewall settings, or touch anything outside the VM and its own virtual network card without asking you first.
- Reboots, UAC/sudo prompts and anything that sends data outward need your yes.

## Prompt to paste

```
I want to set up knothole (this repo) so my <Windows PC | Mac | Linux box> runs CI jobs
for my Woodpecker server. Read README.md and docs/<windows|mac|linux>.md first.

Rules: I type all secrets at hidden prompts. Never read /etc/knothole or ask me to paste a
token. Do not change my router or open any port. Ask before rebooting or elevating.

Steps: 1) check my machine can do it (virtualization, free disk and RAM), 2) create the VM and
walls, 3) run scripts/linux/install-agent.sh with me, 4) run scripts/linux/drill.sh and show me
the result, 5) leave the agent paused and tell me what to watch before I enable it.
Report each step plainly, including anything that failed.
```

## Why it works well

The scripts are idempotent where it matters, they print PASS/FAIL, and every sensitive step is a hidden prompt, so an assistant can run the whole thing without ever holding a secret.

## What it can't do for you

Create your Woodpecker agent token, create the Cloudflare Access service token, or log in to your accounts. Those are yours to do in the web UIs.
