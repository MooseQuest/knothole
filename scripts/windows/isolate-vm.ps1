#Requires -RunAsAdministrator
<#
knothole: wall the CI VM off from your home network using Hyper-V port ACLs.
The VM can reach the public internet (web, Cloudflare Tunnel, time) and nothing else:
no host, no LAN, no router, no IPv6, and nothing can connect IN.

  .\isolate-vm.ps1                 apply the rules (reads ..\..\knothole.conf)
  .\isolate-vm.ps1 -Remove         remove every rule (undo)

Higher weight wins. Rules are per VM network adapter and survive VM restarts.
Restoring a checkpoint taken before the rules existed can drop them: re-run the script.
#>
param(
    [switch]$Remove,
    [string]$Config = (Join-Path $PSScriptRoot '..\..\knothole.conf')
)
$ErrorActionPreference = 'Stop'

function Read-Conf($path) {
    $h = @{}
    if (Test-Path $path) {
        Get-Content $path | Where-Object { $_ -match '^\s*[A-Z_]+=' } | ForEach-Object {
            $k, $v = $_ -split '=', 2
            $h[$k.Trim()] = $v.Trim()
        }
    }
    $h
}
$conf = Read-Conf $Config
$vm = if ($conf.VM_NAME) { $conf.VM_NAME } else { 'knothole' }
$report = Join-Path $PSScriptRoot 'isolate-report.txt'

# Read before any rule is cleared, so a bad config leaves the current rules alone
if (-not $Remove) {
    $homeIp = $conf.HOME_PUBLIC_IP
    if (-not $homeIp) { throw "Set HOME_PUBLIC_IP in $Config (your home's public IPv4)." }
    [void][ipaddress]$homeIp
}

function Clear-Rules {
    Get-VMNetworkAdapterExtendedAcl -VMName $vm | Remove-VMNetworkAdapterExtendedAcl
}

function Add-Rule($action, $direction, $weight, $remote = 'ANY', $proto, $remotePort, $localPort, [switch]$Stateful) {
    $p = @{ VMName = $vm; Action = $action; Direction = $direction; Weight = $weight; RemoteIPAddress = $remote }
    if ($proto)      { $p.Protocol = $proto }
    if ($remotePort) { $p.RemotePort = "$remotePort" }
    if ($localPort)  { $p.LocalPort = "$localPort" }
    if ($Stateful)   { $p.Stateful = $true }
    Add-VMNetworkAdapterExtendedAcl @p
}

try {
    Clear-Rules
    if (-not $Remove) {
        # DNS from the Default Switch gateway (its 172.x address changes on reboot), and DHCP
        Add-Rule Allow Outbound 100 '172.16.0.0/12' UDP 53 -Stateful
        Add-Rule Allow Outbound 99  '172.16.0.0/12' TCP 53 -Stateful
        Add-Rule Allow Outbound 98  'ANY'           UDP 67 68
        Add-Rule Allow Inbound  98  'ANY'           UDP -localPort 68

        # Every private and local range: this PC, your LAN, your router
        $w = 80
        foreach ($net in '10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16', '169.254.0.0/16', '100.64.0.0/10', 'fe80::/10', 'fc00::/7') {
            Add-Rule Deny Outbound $w $net
            $w--
        }

        # Your home's own public address (no hairpinning back at your router), and all IPv6
        Add-Rule Deny Outbound 70 $homeIp
        Add-Rule Deny Outbound 69 '::/0'

        # The internet: web, Cloudflare Tunnel, time
        Add-Rule Allow Outbound 50 'ANY' TCP 80   -Stateful
        Add-Rule Allow Outbound 49 'ANY' TCP 443  -Stateful
        Add-Rule Allow Outbound 48 'ANY' TCP 7844 -Stateful
        Add-Rule Allow Outbound 47 'ANY' UDP 7844 -Stateful
        Add-Rule Allow Outbound 46 'ANY' UDP 123  -Stateful

        # Everything else: no
        Add-Rule Deny Outbound 1
        Add-Rule Deny Inbound  1
    }
    $result = if ($Remove) { 'REMOVED' } else { 'APPLIED' }
    @(
        "$result $(Get-Date -Format s)"
        Get-VMNetworkAdapterExtendedAcl -VMName $vm |
            Sort-Object Direction, @{ e = 'Weight'; Descending = $true } |
            Format-Table Direction, Weight, Action, RemoteIPAddress, Protocol, RemotePort, LocalPort, Stateful -AutoSize |
            Out-String -Width 200
    ) | Set-Content $report -Encoding utf8
}
catch {
    $why = $_.Exception.Message
    # Never leave a partial rule set behind
    try { Clear-Rules } catch {}
    "FAILED $(Get-Date -Format s): $why" | Set-Content $report -Encoding utf8
}
Get-Content $report
