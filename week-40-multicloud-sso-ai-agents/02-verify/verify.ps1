<#
  02-verify: READ-ONLY checks for the amosw -> SEIR_MultiCloud_Users -> Arc -> GCP path.
  Changes nothing. Needs: az (signed in as the Owner), gcloud.
  Usage:  .\verify.ps1            (default user amosw)
          .\verify.ps1 -Upn hanw@seir75.com
#>
param(
  [string]$Upn       = "amosw@seir75.com",
  [string]$GroupName = "SEIR_MultiCloud_Users",
  [string]$Rg        = "SEIR-ARC-RG",
  [string]$Machine   = "seir-crosscloud-01",
  [string]$GcpZone   = "us-central1-a",
  [string]$FwRule    = "seir-allow-rdp"
)

$script:fail = 0
function Test-Check([string]$Name, [bool]$Ok, [string]$Detail = "") {
  if ($Ok) { Write-Host ("[PASS] {0} {1}" -f $Name, $Detail) -ForegroundColor Green }
  else     { Write-Host ("[FAIL] {0} {1}" -f $Name, $Detail) -ForegroundColor Red; $script:fail++ }
}
function Get-Graph([string]$Path) {
  az rest --method GET --url "https://graph.microsoft.com/v1.0/$Path" -o json 2>$null | ConvertFrom-Json
}

Write-Host "`n== Identity ==" -ForegroundColor Cyan
$user = Get-Graph ("users/{0}?`$select=id,userPrincipalName,accountEnabled,userType,usageLocation,licenseAssignmentStates" -f $Upn)
Test-Check "User exists"            ($null -ne $user) $Upn
Test-Check "User enabled Member"    ($user.accountEnabled -and $user.userType -eq "Member")
Test-Check "Usage location GB"      ($user.usageLocation -eq "GB")

$group = (Get-Graph ("groups?`$filter=displayName eq '{0}'&`$select=id,securityEnabled" -f $GroupName)).value | Select-Object -First 1
Test-Check "Group exists"           ($null -ne $group) $GroupName
$members = (Get-Graph ("groups/{0}/members?`$select=id" -f $group.id)).value.id
Test-Check "User is group member"   ($members -contains $user.id)

$lic = $user.licenseAssignmentStates | Where-Object { $_.assignedByGroup -eq $group.id }
Test-Check "P2 licence via group"   ($lic -and $lic.state -eq "Active" -and $lic.error -eq "None") ($lic.skuId)

Write-Host "`n== Authorization (Azure RBAC on the Arc machine) ==" -ForegroundColor Cyan
$arcId = az connectedmachine show -g $Rg -n $Machine --query id -o tsv
$ras = az role assignment list --scope $arcId --query "[].{p:principalId,t:principalType,r:roleDefinitionName}" -o json | ConvertFrom-Json
Test-Check "Group has VM User Login"  ([bool]($ras | Where-Object { $_.p -eq $group.id -and $_.r -eq "Virtual Machine User Login" }))
Test-Check "No direct role for user"  (-not ($ras | Where-Object { $_.p -eq $user.id }))

Write-Host "`n== Conditional Access ==" -ForegroundColor Cyan
$ca = (Get-Graph "identity/conditionalAccess/policies").value
$p1 = $ca | Where-Object displayName -eq "SEIR - Require MFA - SEIR_MultiCloud_Users"
Test-Check "Policy 1 exists"          ($null -ne $p1) ("state=" + $p1.state)
Test-Check "Policy 1 targets group"   (($p1.conditions.users.includeGroups -contains $group.id) -and -not $p1.conditions.users.includeUsers)
Test-Check "Policy 1 grants MFA"      ($p1.grantControls.builtInControls -contains "mfa")
$p2 = $ca | Where-Object displayName -eq "SEIR - Require MFA - Admin roles"
Test-Check "Policy 2 enforced"        ($p2.state -eq "enabled")

Write-Host "`n== Arc / device ==" -ForegroundColor Cyan
$arc = az connectedmachine show -g $Rg -n $Machine --query "{s:status}" -o json | ConvertFrom-Json
Test-Check "Arc Connected"            ($arc.s -eq "Connected") $arc.s
$ext = az connectedmachine extension show -g $Rg --machine-name $Machine -n AADLoginForWindows --query "properties.provisioningState" -o tsv
Test-Check "AADLoginForWindows"       ($ext -eq "Succeeded") $ext

Write-Host "`n== GCP network ==" -ForegroundColor Cyan
$vm = gcloud compute instances describe $Machine --zone $GcpZone --format="value(status,networkInterfaces[0].accessConfigs[0].natIP)" 2>$null
$vmStatus, $vmIp = ($vm -split "\s+")
Test-Check "GCP VM RUNNING"           ($vmStatus -eq "RUNNING") $vmIp
$src = (gcloud compute firewall-rules describe $FwRule --format="value(sourceRanges.list())" 2>$null) -split ","
Test-Check "RDP not open to Internet" (-not ($src -contains "0.0.0.0/0")) ($src -join ",")
if ($vmIp) {
  $hosts = Select-String -Path "$env:WINDIR\System32\drivers\etc\hosts" -Pattern "\s$Machine\s*$" | Select-Object -Last 1
  Test-Check "hosts file points to VM" ($hosts -and $hosts.Line -match [regex]::Escape($vmIp)) ($hosts.Line)
  $tcp = Test-NetConnection $vmIp -Port 3389 -WarningAction SilentlyContinue
  Test-Check "TCP/3389 reachable"     $tcp.TcpTestSucceeded
}

Write-Host ""
if ($script:fail -eq 0) { Write-Host "ALL CHECKS PASSED" -ForegroundColor Green } else { Write-Host "$script:fail CHECK(S) FAILED" -ForegroundColor Red }
exit $script:fail
