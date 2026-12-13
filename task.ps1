
param(
    [string]$SshPublicKeyPath = "$env:USERPROFILE\.ssh\azure_task2.pub",
    [string]$AdminUsername = "azureuser"
)
# Validate SSH public key
if (-not (Test-Path -LiteralPath $SshPublicKeyPath)) {
    throw "SSH public key not found: $SshPublicKeyPath. Specify the path using -SshPublicKeyPath."
}

$sshKeyPublicKey = (Get-Content -LiteralPath $SshPublicKeyPath -Raw).Trim()

if ([string]::IsNullOrWhiteSpace($sshKeyPublicKey)) {
    throw "SSH public key file is empty: $SshPublicKeyPath"
}

$location = "denmarkeast"
$resourceGroupName = "mate-azure-task-9"
$networkSecurityGroupName = "defaultnsg"
$virtualNetworkName = "vnet"
$subnetName = "default"
$vnetAddressPrefix = "10.0.0.0/16"
$subnetAddressPrefix = "10.0.0.0/24"
$publicIpAddressName = "linuxboxpip"
$sshKeyName = "linuxboxsshkey"
$vmName = "matebox"
$vmImage = "Ubuntu2204"
$vmSize = "Standard_B1s"

Write-Host "Creating resource group $resourceGroupName ..."
New-AzResourceGroup -Name $resourceGroupName -Location $location

Write-Host "Creating network security group $networkSecurityGroupName ..."
$nsgRuleSSH = New-AzNetworkSecurityRuleConfig `
    -Name "SSH" `
    -Protocol Tcp `
    -Direction Inbound `
    -Priority 1001 `
    -SourceAddressPrefix "*" `
    -SourcePortRange "*" `
    -DestinationAddressPrefix "*" `
    -DestinationPortRange 22 `
    -Access Allow

$nsgRuleHTTP = New-AzNetworkSecurityRuleConfig `
    -Name "HTTP" `
    -Protocol Tcp `
    -Direction Inbound `
    -Priority 1002 `
    -SourceAddressPrefix "*" `
    -SourcePortRange "*" `
    -DestinationAddressPrefix "*" `
    -DestinationPortRange 8080 `
    -Access Allow

New-AzNetworkSecurityGroup `
    -Name $networkSecurityGroupName `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -SecurityRules $nsgRuleSSH, $nsgRuleHTTP

Write-Host "Creating virtual network $virtualNetworkName ..."

$subnet = New-AzVirtualNetworkSubnetConfig `
    -Name $subnetName `
    -AddressPrefix $subnetAddressPrefix

New-AzVirtualNetwork `
    -Name $virtualNetworkName `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -AddressPrefix $vnetAddressPrefix `
    -Subnet $subnet

Write-Host "Creating public IP $publicIpAddressName ..."

$dnsLabel = "matebox-$((Get-Random -Maximum 999999))"

New-AzPublicIpAddress `
    -Name $publicIpAddressName `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -AllocationMethod Static `
    -Sku Standard `
    -DomainNameLabel $dnsLabel

Write-Host "Creating SSH key resource $sshKeyName ..."

New-AzSshKey `
    -Name $sshKeyName `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -PublicKey $sshKeyPublicKey

Write-Host "Creating credentials for $AdminUsername ..."

$temporaryPassword = ConvertTo-SecureString `
    "$([guid]::NewGuid().ToString())Aa1!" `
    -AsPlainText `
    -Force

$credential = [System.Management.Automation.PSCredential]::new(
    $AdminUsername,
    $temporaryPassword
)

Write-Host "Creating virtual machine $vmName ..."

New-AzVM `
    -Name $vmName `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -VirtualNetworkName $virtualNetworkName `
    -SubnetName $subnetName `
    -PublicIpAddressName $publicIpAddressName `
    -DomainNameLabel $dnsLabel `
    -SecurityGroupName $networkSecurityGroupName `
    -SshKeyName $sshKeyName `
    -Credential $credential `
    -Image $vmImage `
    -Size $vmSize `
    -ErrorAction Stop

Write-Host "Virtual machine deployment completed."
Write-Host "Waiting for public DNS propagation..."

$publicIp = Get-AzPublicIpAddress `
    -Name $publicIpAddressName `
    -ResourceGroupName $resourceGroupName

$fqdn = $publicIp.DnsSettings.Fqdn

if ([string]::IsNullOrWhiteSpace($fqdn)) {
    throw "Public IP FQDN was not configured."
}

Write-Host "VM public FQDN: $fqdn"

$dnsResolved = $false

for ($attempt = 1; $attempt -le 12; $attempt++) {
    try {
        Resolve-DnsName -Name $fqdn -Type A -ErrorAction Stop
        $dnsResolved = $true
        break
    }
    catch {
        Write-Host "DNS not propagated yet. Attempt $attempt of 12..."
        Start-Sleep -Seconds 10
    }
}

if (-not $dnsResolved) {
    throw "Unable to resolve VM public FQDN: $fqdn"
}

Write-Host "Public DNS resolution successful."