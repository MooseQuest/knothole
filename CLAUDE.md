# Notes for an AI assistant working in this repo

knothole sets up an isolated VM that runs Woodpecker CI jobs on someone's own PC or Mac.

- The user types every secret at a hidden prompt. Never ask for one in chat, never read `/etc/knothole`, never print env files.
- Never put a real IP, hostname, token, org name or account name in a committed file, an issue or a message. Use placeholders (`grpc-ci.example.com`).
- Never open a router port or change router/firewall settings outside the VM's own virtual network adapter.
- Ask before rebooting, elevating, or sending anything off the machine.
- After any change to scripts, run `scripts/linux/drill.sh` and report the real output, including failures.
- Status honesty: Windows works and is in a trial run (do not call it "production" until the maintainers say so); Mac and Linux are untested. Don't claim otherwise in docs.
