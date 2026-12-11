$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$work        = 'C:\minecraft-build'
$mcDir       = 'C:\minecraft'
$build       = Get-Content -Path "$work\build.json" -Raw | ConvertFrom-Json
$versionJson = Get-Content -Path "$work\version.json" -Raw | ConvertFrom-Json

New-Item -Path $mcDir -ItemType Directory -Force | Out-Null

$jar = "$mcDir\server.jar"
Invoke-WebRequest -Uri $versionJson.downloads.server.url -OutFile $jar -UseBasicParsing
$sha1 = (Get-FileHash -Path $jar -Algorithm SHA1).Hash
if ($sha1 -ne $versionJson.downloads.server.sha1) { throw 'server.jar SHA1 mismatch' }
Write-Host 'server.jar SHA1 checksum OK'

Set-Content -Path "$mcDir\eula.txt" -Value 'eula=true' -Encoding ASCII

@(
    'server-port=25565'
    'motd=Minecraft server built by Packer'
    'max-players=10'
    'online-mode=true'
    'view-distance=8'
    'simulation-distance=8'
) | Set-Content -Path "$mcDir\server.properties" -Encoding ASCII

@(
    "MINECRAFT_VERSION=$($build.mcVersion)"
    "JAVA_VERSION=$($build.jdkRelease)"
) | Set-Content -Path "$mcDir\VERSION" -Encoding ASCII

@(
    '@echo off'
    'cd /d C:\minecraft'
    "`"$($build.javaExe)`" -Xms512M -XX:MaxRAMPercentage=50.0 -jar server.jar nogui"
) | Set-Content -Path "$mcDir\start.cmd" -Encoding ASCII

icacls $mcDir /grant '*S-1-5-20:(OI)(CI)M' | Out-Null

$action    = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument '/c C:\minecraft\start.cmd' -WorkingDirectory $mcDir
$trigger   = New-ScheduledTaskTrigger -AtStartup
$principal = New-ScheduledTaskPrincipal -UserId 'NT AUTHORITY\NETWORK SERVICE' -LogonType ServiceAccount
$settings  = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 3 `
                 -RestartInterval (New-TimeSpan -Minutes 1) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName 'MinecraftServer' -Action $action -Trigger $trigger `
    -Principal $principal -Settings $settings -Force | Out-Null
Get-ScheduledTask -TaskName 'MinecraftServer' | Format-Table TaskName, State -AutoSize | Out-String | Write-Host

if (-not (Get-NetFirewallRule -DisplayName 'Minecraft 25565' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName 'Minecraft 25565' -Direction Inbound -Protocol TCP -LocalPort 25565 -Action Allow | Out-Null
}

Get-ChildItem -Path $mcDir | Format-Table Name, Length -AutoSize | Out-String | Write-Host
