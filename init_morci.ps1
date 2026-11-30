@'
Set-Location "$env:USERPROFILE\dev\Morci"
$secure = Get-Content "$env:USERPROFILE\.morci-token" | ConvertTo-SecureString
$env:GH_TOKEN = [Net.NetworkCredential]::new('', $secure).Password
try { opencode --standalone } finally { Remove-Item Env:GH_TOKEN }
'@ | Set-Content "$env:USERPROFILE\morci.ps1"