# knothole on macOS (experimental)

**This path is untested.** The Linux scripts are the same; the VM and the firewall are different. If you get it working, please open a pull request with what you changed.

Apple Silicon note: CI images are usually `linux/amd64`. On Apple Silicon you run `arm64` Linux, so your pipelines and images must support arm64, or use Rosetta for amd64 containers. Check before you commit to this.

## 1. A VM that is not Docker Desktop

Docker Desktop containers share your Mac's network. Use a real VM so you can wall it off. [Lima](https://lima-vm.io) is a good fit:

```bash
brew install lima
limactl start --name=knothole template://ubuntu-lts --vm-type=vz --cpus=4 --memory=8 --disk=100
limactl shell knothole
```

Use `--network=vzNAT` or a shared network, and **do not** enable Lima's host folder mounts: edit the instance config (`limactl edit knothole`) and set `mounts: []`.

## 2. Install Docker in the VM

Inside the VM, install Docker Engine from your distribution, then run the Linux scripts as in [linux.md](linux.md).

## 3. The walls (sketch, not verified)

The idea is the same as on Windows: from the VM's subnet, block every private range, your home public IP and IPv6, and allow only web, Cloudflare Tunnel (tcp/udp 7844) and time. On macOS that is a `pf` anchor. Find the VM's subnet first, then a starting point looks like:

```
# /etc/pf.anchors/knothole  (example; replace VMNET with the Lima subnet, e.g. 192.168.105.0/24)
block out quick from VMNET to { 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 169.254.0.0/16 100.64.0.0/10 } 
block out quick inet6 from any to any
pass  out quick proto { tcp } from VMNET to any port { 80 443 7844 }
pass  out quick proto udp from VMNET to any port { 7844 123 53 }
```

Problem: the VM's own subnet is itself a private range, and its DNS and gateway live there. Order and exceptions matter, and the rules must filter the VM's traffic as it leaves the Mac. **Test with `drill.sh`**; if any "wall" check fails, the isolation is not real and you should not run untrusted jobs.

## 4. Keep it awake

`sudo pmset -a sleep 0 disablesleep 1` or run `caffeinate -s` under a launch agent, or the VM will pause when your Mac sleeps.

## 5. Install the agent

Same as Linux. Run `install-agent.sh`, `health-timer.sh`, `drill.sh` inside the VM.
