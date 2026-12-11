$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$work = 'C:\minecraft-build'
New-Item -Path $work -ItemType Directory -Force | Out-Null

$manifest  = Invoke-RestMethod -Uri 'https://piston-meta.mojang.com/mc/game/version_manifest_v2.json'
$mcVersion = $manifest.latest.release
$entry     = $manifest.versions | Where-Object { $_.id -eq $mcVersion } | Select-Object -First 1
Invoke-WebRequest -Uri $entry.url -OutFile "$work\version.json" -UseBasicParsing
$versionJson = Get-Content -Path "$work\version.json" -Raw | ConvertFrom-Json
$javaMajor   = $versionJson.javaVersion.majorVersion
Write-Host "Minecraft $mcVersion requires Java $javaMajor"

$adoptium = "https://api.adoptium.net/v3/assets/latest/$javaMajor/hotspot?architecture=x64&image_type=jdk&os=windows&vendor=eclipse"
$assets   = Invoke-RestMethod -Uri $adoptium
$jdk      = $assets | Select-Object -First 1
if (-not $jdk) { throw "Temurin JDK $javaMajor for Windows x64 not found" }
Write-Host "Temurin release: $($jdk.release_name)"

$zip = "$work\jdk.zip"
Invoke-WebRequest -Uri $jdk.binary.package.link -OutFile $zip -UseBasicParsing
$hash = (Get-FileHash -Path $zip -Algorithm SHA256).Hash
if ($hash -ne $jdk.binary.package.checksum) { throw 'JDK SHA256 mismatch' }
Write-Host 'JDK SHA256 checksum OK'

$javaDir = "C:\Java\temurin-$javaMajor"
if (Test-Path $javaDir) { Remove-Item -Path $javaDir -Recurse -Force }
New-Item -Path 'C:\Java' -ItemType Directory -Force | Out-Null
Expand-Archive -Path $zip -DestinationPath "$work\jdk" -Force
$inner = Get-ChildItem -Path "$work\jdk" -Directory | Select-Object -First 1
Move-Item -Path $inner.FullName -Destination $javaDir

[Environment]::SetEnvironmentVariable('JAVA_HOME', $javaDir, 'Machine')
$machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
if ($machinePath -notlike "*$javaDir\bin*") {
    [Environment]::SetEnvironmentVariable('Path', "$machinePath;$javaDir\bin", 'Machine')
}

cmd /c "$javaDir\bin\java.exe -version 2>&1"

@{
    mcVersion  = $mcVersion
    javaMajor  = $javaMajor
    jdkRelease = $jdk.release_name
    javaExe    = "$javaDir\bin\java.exe"
} | ConvertTo-Json | Set-Content -Path "$work\build.json" -Encoding ASCII
