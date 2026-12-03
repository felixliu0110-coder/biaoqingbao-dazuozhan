# ENG-00A Windows PC preflight
# Read-only inventory. Does not install, modify, delete, or launch any editor project.
$ErrorActionPreference = "SilentlyContinue"

function Get-CommandInfo([string]$Name) {
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $cmd) { return [pscustomobject]@{ command=$Name; found=$false; version=$null; path=$null } }
    $version = $null
    try {
        if ($Name -eq "git") { $version = (& git --version 2>&1 | Select-Object -First 1) }
        elseif ($Name -eq "godot" -or $Name -eq "godot4") { $version = (& $cmd.Source --version 2>&1 | Select-Object -First 1) }
        elseif ($Name -eq "adb") { $version = (& adb version 2>&1 | Select-Object -First 1) }
        elseif ($Name -eq "java") { $version = (& java -version 2>&1 | Select-Object -First 1) }
        elseif ($Name -eq "gradle") { $version = (& gradle --version 2>&1 | Select-Object -First 1) }
    } catch {}
    $path = $cmd.Source
    if ($path -and $env:USERPROFILE) { $path = $path.Replace($env:USERPROFILE, "<USERPROFILE>") }
    [pscustomobject]@{ command=$Name; found=$true; version=[string]$version; path=$path }
}

$os = Get-CimInstance Win32_OperatingSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$computer = Get-CimInstance Win32_ComputerSystem
$gpu = @(Get-CimInstance Win32_VideoController | ForEach-Object {
    [pscustomobject]@{ name=$_.Name; driverVersion=$_.DriverVersion; adapterRAM_GB=[math]::Round(($_.AdapterRAM / 1GB),2) }
})
$drive = Get-PSDrive -Name (Get-Location).Path.Substring(0,1) -ErrorAction SilentlyContinue
$repoRoot = (Get-Location).Path
$gitStatus = $null
$gitBranch = $null
$gitCommit = $null
if (Test-Path (Join-Path $repoRoot ".git")) {
    $gitStatus = (& git status --short --branch 2>&1 | Out-String).Trim()
    $gitBranch = (& git branch --show-current 2>&1 | Out-String).Trim()
    $gitCommit = (& git rev-parse HEAD 2>&1 | Out-String).Trim()
}

$godotCandidates = @(
    (Get-Command godot -ErrorAction SilentlyContinue).Source,
    (Get-Command godot4 -ErrorAction SilentlyContinue).Source,
    "$env:ProgramFiles\Godot\Godot.exe",
    "$env:LOCALAPPDATA\Programs\Godot\Godot.exe"
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique

$unityRoots = @(
    "$env:ProgramFiles\Unity\Hub\Editor",
    "$env:ProgramFiles\Unity\Hub\Editor",
    "$env:LOCALAPPDATA\Programs\Unity Hub"
)
$unityEditors = @()
foreach ($root in ($unityRoots | Select-Object -Unique)) {
    if (Test-Path $root) {
        Get-ChildItem $root -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            $exe = Join-Path $_.FullName "Editor\Unity.exe"
            if (Test-Path $exe) {
                $item = Get-Item $exe
                $unityEditors += [pscustomobject]@{
                    version=$item.VersionInfo.ProductVersion
                    path=$exe.Replace($env:USERPROFILE,"<USERPROFILE>")
                    androidPlayerModule=(Test-Path (Join-Path $_.FullName "Editor\\Data\\PlaybackEngines\\AndroidPlayer"))
                }
            }
        }
    }
}

$sdkCandidates = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, "$env:LOCALAPPDATA\Android\Sdk") |
    Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique
$sdkInfo = @()
foreach ($sdk in $sdkCandidates) {
    $sdkInfo += [pscustomobject]@{
        path=$sdk.Replace($env:USERPROFILE,"<USERPROFILE>")
        platformTools=(Test-Path (Join-Path $sdk "platform-tools\adb.exe"))
        platforms=(Test-Path (Join-Path $sdk "platforms"))
        buildTools=(Test-Path (Join-Path $sdk "build-tools"))
        ndk=(Test-Path (Join-Path $sdk "ndk"))
    }
}

$tools = @("git","godot","godot4","adb","java","gradle","code","dotnet") | ForEach-Object { Get-CommandInfo $_ }
$hubCandidates = @(
    "$env:ProgramFiles\Unity Hub\Unity Hub.exe",
    "$env:LOCALAPPDATA\Programs\Unity Hub\Unity Hub.exe"
) | Where-Object { Test-Path $_ } | ForEach-Object {
    $item=Get-Item $_
    [pscustomobject]@{ version=$item.VersionInfo.ProductVersion; path=$_.Replace($env:USERPROFILE,"<USERPROFILE>") }
}

$result = [ordered]@{
    report="ENG-00A Windows PC read-only preflight"
    collectedAt=(Get-Date).ToString("yyyy-MM-dd HH:mm:ss zzz")
    operatingSystem=[ordered]@{ caption=$os.Caption; version=$os.Version; build=$os.BuildNumber; architecture=$os.OSArchitecture }
    hardware=[ordered]@{
        cpu=$cpu.Name
        logicalProcessors=$cpu.NumberOfLogicalProcessors
        physicalMemory_GB=[math]::Round(($computer.TotalPhysicalMemory/1GB),2)
        gpu=$gpu
    }
    currentDirectory=$repoRoot.Replace($env:USERPROFILE,"<USERPROFILE>")
    currentDriveFree_GB=if($drive){[math]::Round(($drive.Free/1GB),2)}else{$null}
    git=[ordered]@{ branch=$gitBranch; commit=$gitCommit; status=$gitStatus }
    tools=$tools
    godotExecutableCandidates=@($godotCandidates | ForEach-Object {
        $item=Get-Item $_
        [pscustomobject]@{ version=$item.VersionInfo.ProductVersion; path=$_.Replace($env:USERPROFILE,"<USERPROFILE>") }
    })
    unityHub=$hubCandidates
    unityEditors=$unityEditors
    androidSdk=$sdkInfo
    environmentFlags=[ordered]@{
        ANDROID_HOME_present=[bool]$env:ANDROID_HOME
        ANDROID_SDK_ROOT_present=[bool]$env:ANDROID_SDK_ROOT
        JAVA_HOME_present=[bool]$env:JAVA_HOME
    }
}
$result | ConvertTo-Json -Depth 7
