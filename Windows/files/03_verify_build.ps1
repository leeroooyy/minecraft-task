$ErrorActionPreference = 'Stop'

$work       = 'C:\minecraft-build'
$mcDir      = 'C:\minecraft'
$consoleLog = "$work\console.log"
$build      = Get-Content -Path "$work\build.json" -Raw | ConvertFrom-Json

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName               = 'cmd.exe'
$psi.Arguments              = "/c $($build.javaExe) -Xms512M -XX:MaxRAMPercentage=50.0 -jar server.jar nogui > $consoleLog 2>&1"
$psi.WorkingDirectory       = $mcDir
$psi.UseShellExecute        = $false
$psi.RedirectStandardInput  = $true
$proc = [System.Diagnostics.Process]::Start($psi)

$ready = $false
for ($i = 1; $i -le 120; $i++) {
    Start-Sleep -Seconds 5
    if ((Test-Path $consoleLog) -and (Select-String -Path $consoleLog -Pattern 'Done \(' -Quiet)) { $ready = $true; break }
    if ($proc.HasExited) { Write-Host 'Server process exited'; break }
    Write-Host "Waiting for server... ($i/120)"
}
Get-Content -Path $consoleLog | Write-Host
if (-not $ready) { throw 'Minecraft server did not start' }

$listen = Get-NetTCPConnection -LocalPort 25565 -State Listen -ErrorAction SilentlyContinue
$listen | Format-Table LocalAddress, LocalPort, State -AutoSize | Out-String | Write-Host
if (-not $listen) { throw 'Port 25565 is not listening' }

$proc.StandardInput.WriteLine('list')
Start-Sleep -Seconds 3
$proc.StandardInput.WriteLine('stop')
$proc.StandardInput.Close()
if (-not $proc.WaitForExit(180000)) { $proc.Kill(); throw 'Server did not stop in 3 minutes' }

Select-String -Path $consoleLog -Pattern 'players online', 'Stopping server', 'Saving' | ForEach-Object { $_.Line } | Write-Host
if (-not (Test-Path "$mcDir\world\level.dat")) { throw 'World was not generated' }
Get-ChildItem -Path "$mcDir\world" | Format-Table Name, Length -AutoSize | Out-String | Write-Host

Write-Host "BUILD_SUMMARY minecraft=$($build.mcVersion) java=$($build.jdkRelease)"
