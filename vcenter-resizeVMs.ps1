###########################################################
# SCRIPT DE RESIZE DE VMs NO VSPHERE (CPU / CORE / MEM)   #
###########################################################

# Autor: Paulo Henrique da Silva Motta Rodrigues
# Ambiente: VMware vSphere vCenter
# Ambiente de teste: vCenter/ESXi 7.0 e 8.0 e PowerShell ISE 5.1
# Data de criação: 03/04/2023
#
# Uso:
#  - Script simples para resize de VMs via CSV
#  - Fluxo: Shutdown -> Resize -> PowerOn
#
# CSV (mem em GB):
# vmname,cpu,cores,mem
# vm01,8,8,8
# vm02,32,16,64
###########################################################

$vcenter = "vcenter.meudominio.local"

# Ajustes simples de tempo
$WaitShutdownSec = 300   # quanto tempo esperar o shutdown graceful
$PollSec         = 10    # de quanto em quanto tempo checar o estado

Import-Module VMware.PowerCLI

# Silencia warnings do PowerCLI (somente nesta sessão)
Set-PowerCLIConfiguration -Scope Session -Confirm:$false | Out-Null

Connect-VIServer -Server $vcenter | Out-Null

# Import VM list
$vmlist = Import-Csv -Path C:\Scripts\resizeVMs\vms.csv

# Shutdown VMs
foreach ($item in $vmlist) {
    $vm = Get-VM -Name $item.vmname -ErrorAction Stop

    if ($vm.PowerState -eq "PoweredOn") {
        Write-Host "Shutting down $($vm.Name)..."

        Shutdown-VMGuest -VM $vm -Confirm:$false -ErrorAction SilentlyContinue | Out-Null

        # Espera a VM desligar (loop simples com timeout)
        $elapsed = 0
        do {
            Start-Sleep -Seconds $PollSec
            $elapsed += $PollSec
            $vm = Get-VM -Name $item.vmname
        } while ($vm.PowerState -ne "PoweredOff" -and $elapsed -lt $WaitShutdownSec)

        if ($vm.PowerState -eq "PoweredOff") {
            Write-Host "$($vm.Name) powered off successfully"
        }
        else {
            Write-Host "Forcing power off $($vm.Name)..."
            Stop-VM -VM $vm -Confirm:$false | Out-Null
        }
    }
    else {
        Write-Host "$($vm.Name) already powered off"
    }
}

# Resize VMs
foreach ($item in $vmlist) {
    $vm = Get-VM -Name $item.vmname

    if ($vm.PowerState -eq "PoweredOff") {
        Write-Host "Resizing $($vm.Name)..."

        $mem = [int]$item.mem * 1024

        Set-VM `
            -VM $vm `
            -NumCpu $item.cpu `
            -CoresPerSocket $item.cores `
            -MemoryMB $mem `
            -RunAsync `
            -Confirm:$false | Out-Null
    }
    else {
        Write-Host "Skipping resize, VM still ON: $($vm.Name)"
    }
}

# Start VMs
foreach ($item in $vmlist) {
    $vm = Get-VM -Name $item.vmname
    Write-Host "Starting $($vm.Name)..."
    Start-VM -VM $vm -RunAsync -Confirm:$false | Out-Null
}

Disconnect-VIServer -Server $vcenter -Confirm:$false | Out-Null
