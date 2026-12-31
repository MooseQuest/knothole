# knothole on Linux

The agent scripts are written for Debian/Ubuntu with systemd and Docker. They run **inside** the isolated host. That host is either a VM on your own machine (KVM, libvirt, VirtualBox) or a spare box on its own network segment.

## Option A: a VM on your Linux desktop (libvirt/KVM)

1. Create an Ubuntu Server VM (4+ vCPU, 8+ GB RAM, 100 GB disk).
2. Put it on a **separate libvirt network**, not the default bridge to your LAN. A routed or NAT network is fine.
3. On the host, block that network's traffic to your LAN and to the host itself, for example with nftables:

   ```bash
   # VMNET = the libvirt subnet (example 192.168.122.0/24)
   sudo nft add table inet knothole
   sudo nft 'add chain inet knothole fwd { type filter hook forward priority -10; policy accept; }'
   sudo nft 'add rule inet knothole fwd ip saddr 192.168.122.0/24 ip daddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 169.254.0.0/16, 100.64.0.0/10 } drop'
   sudo nft 'add rule inet knothole fwd ip6 saddr ::/0 oifname != "virbr0" drop'
   ```

   Also protect the host's own address on that bridge (an `input` chain rule that drops traffic from the VM subnet except DNS/DHCP). These examples are a starting point; verify with `drill.sh`.
4. Install Docker in the VM. Use `/etc/docker/daemon.json` with a private pool that won't collide with your home range.

## Option B: a spare box

Plug it into a VLAN with internet access only, no route to your LAN. That is the strongest and simplest isolation if your switch and gateway support it.

## Install

Inside the host:

```bash
cp knothole.conf.example knothole.conf     # edit it
./scripts/linux/install-agent.sh
./scripts/linux/health-timer.sh
./scripts/linux/drill.sh
```

`drill.sh` must print `DRILL PASSED`. If a wall check fails, stop.

## Day two

- Logs: `tail /var/log/knothole-health.log`
- Agent: `sudo docker logs knothole-agent`
- Tunnel: `systemctl status knothole-tunnel`
- Upgrade: bump `WOODPECKER_VERSION`, then re-run the last step of the installer (it replaces the container).
