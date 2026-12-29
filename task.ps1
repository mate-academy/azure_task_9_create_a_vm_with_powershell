param(
    [string]$sshKeyPath = "$HOME/.ssh/id_ed25519.pub"
)
$ErrorActionPreference = "Stop"
$location = "denmarkeast" # any region that is available in your Azure subscription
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

Write-Host "Creating a resource group $resourceGroupName ..."
New-AzResourceGroup -Name $resourceGroupName -Location $location

Write-Host "Creating a network security group $networkSecurityGroupName ..."
$nsgRuleSSH = New-AzNetworkSecurityRuleConfig -Name SSH  -Protocol Tcp -Direction Inbound -Priority 1001 -SourceAddressPrefix * -SourcePortRange * -DestinationAddressPrefix * -DestinationPortRange 22 -Access Allow;
$nsgRuleHTTP = New-AzNetworkSecurityRuleConfig -Name HTTP  -Protocol Tcp -Direction Inbound -Priority 1002 -SourceAddressPrefix * -SourcePortRange * -DestinationAddressPrefix * -DestinationPortRange 8080 -Access Allow;
New-AzNetworkSecurityGroup -Name $networkSecurityGroupName -ResourceGroupName $resourceGroupName -Location $location -SecurityRules $nsgRuleSSH, $nsgRuleHTTP

$subnet = New-AzVirtualNetworkSubnetConfig `
    -Name $subnetName `
    -AddressPrefix $subnetAddressPrefix

$vnet = New-AzVirtualNetwork `
    -Name $virtualNetworkName `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -AddressPrefix $vnetAddressPrefix `
    -Subnet $subnet

Write-Host "Creating a public IP address ..."
$publicIp = New-AzPublicIpAddress `
    -Name $publicIpAddressName `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -AllocationMethod Static `
    -Sku Standard `
    -IpAddressVersion IPv4 `
    -DomainNameLabel "sasha-matebox-task9"

Write-Host "Creating an SSH key resource ..."
if (Test-Path -LiteralPath $sshKeyPath -PathType Leaf) {
    $sshKeyPublicKey = (Get-Content -LiteralPath $sshKeyPath -Raw).Trim()

    $sshKey = New-AzSshKey `
        -Name $sshKeyName `
        -ResourceGroupName $resourceGroupName `
        -Location $location `
        -PublicKey $sshKeyPublicKey
}
else {
    Write-Host "Generating a new SSH key pair..."

    $sshKey = New-AzSshKey `
        -Name $sshKeyName `
        -ResourceGroupName $resourceGroupName `
        -Location $location
}

Write-Host "Creating virtual machine $vmName ..."

$credential = [PSCredential]::new(
    "azureuser",
    [System.Security.SecureString]::new()
)

New-AzVM `
    -ResourceGroupName $resourceGroupName `
    -Location $location `
    -Name $vmName `
    -Image $vmImage `
    -Size $vmSize `
    -VirtualNetworkName $virtualNetworkName `
    -SubnetName $subnetName `
    -SecurityGroupName $networkSecurityGroupName `
    -PublicIpAddressName $publicIpAddressName `
    -SshKeyName $sshKeyName `
    -Credential $credential `
    -SecurityType Standard
# ↓↓↓ Write your code here ↓↓↓
