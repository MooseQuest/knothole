# knothole on Windows 11

Tested path: Windows 11 Pro, Hyper-V, an Ubuntu Server VM. Home/Pro/Enterprise editions that include Hyper-V work; Windows Home does not ship it.

You need: about 30 GB free disk, 12 GB RAM to spare, a Woodpecker server you control, and a Cloudflare account if you use the tunnel mode.

## 1. Turn on Hyper-V

In an administrator PowerShell, then reboot:

```powershell
Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All
```

## 2. Create the VM

Hyper-V Manager > New > Virtual Machine, Generation 2.

- Name: `knothole` (match `VM_NAME` in `knothole.conf`)
- 6 vCPU, 12 GB RAM, dynamic disk of 300 GB (it only uses what it needs)
- Network: **Default Switch**
- Install Ubuntu Server LTS. Create one admin user, enable OpenSSH, skip extra snaps.
- Set the VM to start with the host: `Set-VM knothole -AutomaticStartAction Start -AutomaticStartDelay 60 -AutomaticStopAction ShutDown`
- Optional: `sudo apt install linux-cloud-tools-virtual` for Hyper-V integration.

Install Docker (`docker.io` or Docker's own repo). Then give Docker a private address pool that can't collide with your home range:

```json
{ "default-address-pools": [ { "base": "10.200.0.0/16", "size": 24 } ] }
```

Put that in `/etc/docker/daemon.json` and `sudo systemctl restart docker`.

## 3. Build the walls

Copy `knothole.conf.example` to `knothole.conf`. Set `HOME_PUBLIC_IP` to your home's public IPv4 (ask any "what is my IP" site; do not commit it). Then, in an **administrator** PowerShell:

```powershell
.\scripts\windows\isolate-vm.ps1
```

It writes `isolate-report.txt` with the rule table. Undo any time with `-Remove`.

Because the VM can no longer reach your PC, SSH from the host is blocked too. To SSH in for setup, temporarily allow inbound TCP 22 from `172.16.0.0/12` at a higher weight, then remove it. Or paste commands in the Hyper-V console.

## 4. Install the agent

Inside the VM, copy this repo and your `knothole.conf`, then:

```bash
./scripts/linux/install-agent.sh
./scripts/linux/health-timer.sh
./scripts/linux/drill.sh
```

## 5. Check it survives a restart

Restart the PC and **do not sign in**. The VM should start by itself, the tunnel and agent should come back, and `drill.sh` should still pass. If it doesn't, fix that before you trust it.

## Gotchas we hit

- The Default Switch's gateway address changes on reboot. The script allows DNS from the whole `172.16.0.0/12` block for that reason.
- Restoring an old checkpoint can drop the ACL rules. Re-run the script.
- Do not share folders or map drives into the VM. The point is that it holds nothing of yours.
- Microsoft Defender can scan the VM's disk and eat CPU; an exclusion for the VM folder is optional.
