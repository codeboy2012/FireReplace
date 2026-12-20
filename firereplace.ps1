# FireReplace - Fire TV customization over ADB.
# Windows runner. Works with Windows PowerShell 5.1 and PowerShell 7.
# macOS and Linux use firereplace.sh.
#
# The script never bypasses Android ADB authorization and never bypasses Fire OS
# package protection. Every change is shown (current value -> new value and the exact
# adb command) and needs confirmation before it runs.

$ErrorActionPreference = 'Continue'
$script:Version = '0.2.0'
$script:ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }

# Thrown to stop the current action with exit code 1. The menu catches it and stays open.
class FireReplaceAbort : System.Exception {
    FireReplaceAbort([string]$message) : base($message) { }
}

# ---------------------------------------------------------------------------
# Catalog
# ---------------------------------------------------------------------------

$script:VerifiedDebloat = @(
    'com.amazon.bueller.photos',
    'com.amazon.shoptv.firetv.client',
    'com.android.nfc',
    'com.amazon.perfc',
    'com.amazon.tv.democontent.provider',
    'com.amazon.sneakpeek',
    'com.amazon.storm.lightning.tutorial',
    'com.amazon.wirelessmetrics.service',
    'com.amazon.tmm.tutorial',
    'com.amazon.audiohome',
    'com.amazon.tv.support',
    'com.amazon.kso.blackbird',
    'com.amazon.shoptv.client',
    'com.amazon.tv.releasenotes',
    'com.amazon.gamehub',
    'com.amazon.perfcollection',
    'com.amazon.bueller.music',
    'com.amazon.media.recommendations'
)

$script:CoreProtected = @(
    'com.amazon.tv.launcher',
    'com.amazon.airplaydaemon',
    'com.amazon.connectivitycontroller',
    'com.amazon.device.messaging',
    'com.amazon.whisperlink.core.android',
    'com.amazon.whisperjoin.middleware.np',
    'com.amazon.firehomestarter',
    'com.amazon.device.software.ota',
    'com.amazon.vizzini',
    'com.amazon.aria',
    'com.amazon.hedwig',
    'com.amazon.dp.logger',
    'com.amazon.tv.settings',
    'com.amazon.tv.settings.v2',
    'com.amazon.tv.oobe',
    'com.amazon.venezia',
    'com.amazon.tv.ime',
    'com.amazon.firebat',
    'com.amazon.logan',
    'com.amazon.client.metrics.api',
    'com.amazon.metrics.api',
    'com.amazon.wifilocker',
    'com.amazon.tv.livetv',
    'com.amazon.application.compatibility.enforcer',
    'com.amazon.tv.settings.core',
    'com.amazon.device.settings'
)

$script:FireOsProtected = @(
    'com.amazon.ftvads.deeplinking',
    'com.amazon.client.metrics',
    'com.amazon.device.metrics',
    'com.amazon.device.sync'
)

# Extra packages that are safe to disable (no feature you use disappears).
$script:ExtraSafe = @(
    @{ Package = 'com.amazon.tv.acr'; Note = 'Automatic Content Recognition: tracks what is playing on screen' }
    @{ Package = 'com.amazon.hybridadidservice'; Note = 'Advertising ID service' }
    @{ Package = 'com.amazon.tv.easyupgrade'; Note = "'Upgrade your Fire TV' promo prompts" }
    @{ Package = 'com.amazon.systemnotices'; Note = 'System notice prompts' }
    @{ Package = 'com.amazon.tv.notificationcenter'; Note = 'Promo notifications' }
    @{ Package = 'com.amazon.mShop.android.shopping'; Note = 'Amazon Shopping app' }
    @{ Package = 'com.amazon.advertising.identitymanagement'; Note = 'Advertising identity manager' }
    @{ Package = 'com.amazon.avod.thirdpartyclient.trailer'; Note = 'Prime Video autoplay trailers' }
    @{ Package = 'com.android.printspooler'; Note = 'Printing service (a TV has no printer)' }
    @{ Package = 'com.android.bips'; Note = 'Built-in print service (a TV has no printer)' }
    @{ Package = 'com.amazon.tv.ftvambient'; Note = 'Ambient mode (art and widgets when idle)' }
    @{ Package = 'com.amazon.recess'; Note = 'Casual games hub' }
    @{ Package = 'com.amazon.minitv.android.app'; Note = 'Amazon MiniTV (India)' }
    @{ Package = 'com.amazon.naatyam'; Note = 'Amazon content stub (India)' }
    @{ Package = 'com.amazon.mp3'; Note = 'Amazon Music (older package)' }
    @{ Package = 'com.amazon.photos'; Note = 'Amazon Photos (older package)' }
    @{ Package = 'com.amazon.agora.tablets.goodreads'; Note = 'Goodreads reading app' }
    @{ Package = 'com.amazon.ags.app'; Note = 'Amazon GameCircle achievements' }
    @{ Package = 'com.amazon.webapp'; Note = 'Amazon WebApp wrapper' }
)

# Optional packages: disabling these turns off a feature you may use.
$script:OptionalPackages = @(
    @{ Package = 'com.amazon.cloud9'; Note = 'Silk browser' }
    @{ Package = 'com.amazon.tahoe'; Note = 'Amazon Kids (FreeTime) profiles' }
    @{ Package = 'com.amazon.kindle.freetime'; Note = 'Amazon Kids (older package)' }
    @{ Package = 'com.amazon.dee.app'; Note = 'Alexa hands-free voice assistant' }
    @{ Package = 'com.amazon.imdb.tv.android.app'; Note = 'Freevee (IMDb TV) app' }
    @{ Package = 'com.amazon.contentservice'; Note = 'Sponsored content service' }
    @{ Package = 'com.amazon.tv.forcedotaupdater.v2'; Note = 'Forced OTA updater (system updates)' }
)

$script:HofPkg = 'io.github.toolicious.homeonfire'
$script:HofApkGlob = 'home-on-fire*.apk'
$script:HofAccessibility = 'io.github.toolicious.homeonfire/.HijackService'
$script:HofPermission = 'android.permission.WRITE_SECURE_SETTINGS'

$script:ProjPkg = 'com.spocky.projengmenu'
$script:ProjApkGlob = 'Projectivy*.apk'
$script:ProjAccessibility = 'com.spocky.projengmenu/.services.ProjectivyAccessibilityService'
$script:ProjNotification = 'com.spocky.projengmenu/.services.notification.NotificationListener'

# Launcher catalog.
# APKs are downloaded from the latest GitHub release of each project. Nothing is downloaded
# until the user asks for that launcher (or the APK file is missing during setup).
$script:LauncherCatalog = @(
    @{ Id = 'homeonfire'; Name = 'Home on Fire'; Package = 'io.github.toolicious.homeonfire'; Repo = 'toolicious/home-on-fire'; Asset = 'home-on-fire'; Glob = 'home-on-fire*.apk'; Accessibility = 'io.github.toolicious.homeonfire/.HijackService'; Notification = ''; Note = 'Redirects the Home button to the launcher you pick. Installed automatically with every launcher.' }
    @{ Id = 'projectivy'; Name = 'Projectivy Launcher'; Package = 'com.spocky.projengmenu'; Repo = 'spocky/miproja1'; Asset = 'Projectivy'; Glob = 'Projectivy*.apk'; Accessibility = 'com.spocky.projengmenu/.services.ProjectivyAccessibilityService'; Notification = 'com.spocky.projengmenu/.services.notification.NotificationListener'; Note = 'Feature-rich launcher with app rows, wallpapers and input control.' }
    @{ Id = 'flauncher'; Name = 'FLauncher'; Package = 'me.efesser.flauncher'; Repo = 'osrosal/flauncher'; Asset = 'flauncher'; Glob = 'flauncher*.apk'; Accessibility = ''; Notification = ''; Note = 'Fast, minimal open-source launcher with a simple app grid.' }
    @{ Id = 'ltvlauncher'; Name = 'LTvLauncher'; Package = 'com.leanbitlab.ltvL'; Repo = 'leanbitlab-org/LtvLauncher'; Asset = 'LTvLauncher'; Glob = 'LTvLauncher*.apk'; Accessibility = 'com.leanbitlab.ltvL/.LauncherAccessibilityService'; Notification = 'com.leanbitlab.ltvL/.LauncherNotificationListenerService'; Note = 'Minimal launcher with widgets, Wi-Fi data use and input switching.' }
    @{ Id = 'unitedu'; Name = 'UnitedU Launcher'; Package = 'com.uniteduone.launcher'; Repo = 'GordonWang1878/UnitedU-launcher'; Asset = 'unitedu'; Glob = 'unitedu*.apk'; Accessibility = ''; Notification = ''; Note = 'Clean app-only home screen with no recommendations.' }
    @{ Id = 'plume'; Name = 'Plume Launcher'; Package = 'dev.plume'; Repo = 'aradhyas8/Plume_Launcher'; Asset = 'Plume'; Glob = 'Plume*.apk'; Accessibility = ''; Notification = ''; Note = 'Lightweight, ad-free launcher with resume rows.' }
    @{ Id = 'luncher'; Name = 'Luncher'; Package = 'com.luncher.launcher'; Repo = 'CVasilakis/luncher'; Asset = 'luncher'; Glob = 'luncher*.apk'; Accessibility = ''; Notification = ''; Note = 'Zero-permission launcher that starts instantly.' }
    @{ Id = 'tvlauncher'; Name = 'TV Launcher'; Package = 'com.tvlauncher'; Repo = 'wiiguy/lightweight_androidtv_launcher'; Asset = 'app-release'; Glob = 'tv-launcher*.apk'; Accessibility = ''; Notification = ''; Note = 'Very light launcher for low-RAM Fire TV sticks.' }
    @{ Id = 'glassos'; Name = 'GlassOS'; Package = 'io.github.abhishekkaisar.glassos'; Repo = 'AbhishekKaisar/glassos-tv'; Asset = 'GlassOS'; Glob = 'GlassOS*.apk'; Accessibility = ''; Notification = ''; Note = 'Glass-styled launcher, still in beta.' }
)

# Setting groups. Each entry: scope, key, display name, applied value, default value, confidence.
$script:SettingGroups = [ordered]@{
    'animations'      = @(
        @{ Scope = 'global'; Key = 'window_animation_scale'; Name = 'Window animation scale'; Applied = '0'; Default = '1'; Confidence = 'verified' },
        @{ Scope = 'global'; Key = 'transition_animation_scale'; Name = 'Transition animation scale'; Applied = '0'; Default = '1'; Confidence = 'verified' },
        @{ Scope = 'global'; Key = 'animator_duration_scale'; Name = 'Animator duration scale'; Applied = '0'; Default = '1'; Confidence = 'verified' }
    )
    'privacy'         = @(
        @{ Scope = 'secure'; Key = 'USAGE_METRICS_UPLOAD_ENABLED'; Name = 'Usage metrics upload'; Applied = '0'; Default = '1'; Confidence = 'verified' },
        @{ Scope = 'secure'; Key = 'amz_limit_ad_tracking'; Name = 'Ad tracking'; Applied = '1'; Default = '0'; Confidence = 'verified' },
        @{ Scope = 'secure'; Key = 'advertisingIdApp:interestBasedAds:value'; Name = 'Interest-based advertising'; Applied = '0'; Default = '1'; Confidence = 'verified' }
    )
    'screensaver'     = @(
        @{ Scope = 'secure'; Key = 'screensaver_enabled'; Name = 'Screen saver enabled'; Applied = '0'; Default = '1'; Confidence = 'experimental' },
        @{ Scope = 'secure'; Key = 'screensaver_activate_on_sleep'; Name = 'Activate on sleep'; Applied = '0'; Default = '1'; Confidence = 'experimental' },
        @{ Scope = 'secure'; Key = 'screensaver_activate_on_dock'; Name = 'Activate on dock'; Applied = '0'; Default = '1'; Confidence = 'experimental' }
    )
    'usage-marketing' = @(
        @{ Scope = 'secure'; Key = 'pact_usage_collection_enabled'; Name = 'PACT usage collection'; Applied = '0'; Default = '1'; Confidence = 'experimental' },
        @{ Scope = 'secure'; Key = 'usage_metrics_marketing_enabled'; Name = 'Marketing usage metrics'; Applied = '0'; Default = '1'; Confidence = 'experimental' },
        @{ Scope = 'secure'; Key = 'settingsApp:appUsageData:value'; Name = 'App usage data'; Applied = '0'; Default = '1'; Confidence = 'experimental' },
        @{ Scope = 'secure'; Key = 'settingsApp:deviceUsageData:value'; Name = 'Device usage data'; Applied = '0'; Default = '1'; Confidence = 'experimental' }
    )
    # Speed keys. The revert value DELETE removes the key so Fire OS uses its own default.
    'speed'           = @(
        @{ Scope = 'global'; Key = 'activity_manager_constants'; Name = 'Background app limit'; Applied = 'max_cached_processes=2'; Default = 'DELETE'; Confidence = 'experimental' },
        @{ Scope = 'global'; Key = 'standard_background_process_limit'; Name = 'Background process limit'; Applied = '2'; Default = 'DELETE'; Confidence = 'experimental' },
        @{ Scope = 'global'; Key = 'always_finish_activities'; Name = 'Do not keep activities'; Applied = '1'; Default = '0'; Confidence = 'experimental' }
    )
    'dns'             = @(
        @{ Scope = 'global'; Key = 'private_dns_mode'; Name = 'Private DNS mode'; Applied = 'hostname'; Default = 'DELETE'; Confidence = 'experimental' },
        @{ Scope = 'global'; Key = 'private_dns_specifier'; Name = 'Private DNS server'; Applied = 'dns.adguard-dns.com'; Default = 'DELETE'; Confidence = 'experimental' }
    )
}
$script:AllGroups = @('animations', 'privacy', 'speed', 'dns', 'screensaver', 'usage-marketing')

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

if ($env:APPDATA) {
    $script:ConfigDir = Join-Path $env:APPDATA 'FireReplace'
} elseif ($env:XDG_CONFIG_HOME) {
    $script:ConfigDir = Join-Path $env:XDG_CONFIG_HOME 'FireReplace'
} else {
    $script:ConfigDir = Join-Path $HOME '.config/FireReplace'
}
$script:ConfigFile = Join-Path $script:ConfigDir 'settings.conf'
$script:BackupDir = Join-Path $script:ScriptDir 'backups'

$script:Config = @{
    platform_tools_dir = ''
    apk_dir            = ''
    dry_run            = '0'
    port               = '5555'
    connect_timeout    = '8'
    command_timeout    = '30'
    last_ip            = ''
    last_serial        = ''
    refused_packages   = ''
    known_ips          = ''
}

# Adds an IP to the saved list (newest first, at most 8).
function Remember-Ip {
    param([string]$Ip)
    if (-not $Ip) { return }
    $old = @(([string]$script:Config['known_ips']) -split ',' | Where-Object { $_ })
    $out = @($Ip)
    foreach ($item in $old) {
        if ($item -eq $Ip) { continue }
        if ($out.Count -ge 8) { break }
        $out += $item
    }
    $script:Config['known_ips'] = ($out -join ',')
}

# True when Fire OS refused to disable this package on this TV.
function Test-Refused {
    param([string]$Package)
    $list = @(([string]$script:Config['refused_packages']) -split '\s+' | Where-Object { $_ })
    return ($list -contains $Package)
}

# Remembers a package that Fire OS protects, so later plans skip it.
function Add-RefusedPackage {
    param([string]$Package)
    if (Test-Refused $Package) { return }
    $list = @(([string]$script:Config['refused_packages']) -split '\s+' | Where-Object { $_ })
    $list += $Package
    $script:Config['refused_packages'] = ($list -join ' ')
    try { Save-Config } catch { }
}

function Read-Config {
    if (-not (Test-Path -LiteralPath $script:ConfigFile)) { return }
    foreach ($line in (Get-Content -LiteralPath $script:ConfigFile)) {
        if ($line -match '^\s*#' -or $line -notmatch '=') { continue }
        $index = $line.IndexOf('=')
        $key = $line.Substring(0, $index).Trim()
        $value = $line.Substring($index + 1)
        if ($script:Config.ContainsKey($key)) { $script:Config[$key] = $value }
    }
}

function Save-Config {
    try {
        if (-not (Test-Path -LiteralPath $script:ConfigDir)) {
            New-Item -ItemType Directory -Path $script:ConfigDir -Force | Out-Null
        }
        $lines = foreach ($key in $script:Config.Keys) { "$key=$($script:Config[$key])" }
        Set-Content -LiteralPath $script:ConfigFile -Value $lines -Encoding ASCII
    } catch {
        Warn "Could not write the configuration file: $($_.Exception.Message)"
        return $false
    }
    return $true
}

# ---------------------------------------------------------------------------
# Output helpers
# ---------------------------------------------------------------------------

function Info { param([string]$Message) Write-Output $Message }
function Ok { param([string]$Message) Write-Output "  ok  $Message" }
function Warn { param([string]$Message) Write-Output "warn  $Message" }
function Err { param([string]$Message) Write-Output "error  $Message" }
function Fail {
    param([string]$Message)
    Err $Message
    throw [FireReplaceAbort]::new($Message)
}

function Abort {
    param([string]$Message)
    throw [FireReplaceAbort]::new($Message)
}

# ---------------------------------------------------------------------------
# ADB helpers
# ---------------------------------------------------------------------------

$script:AdbBin = ''
$script:Serial = ''
$script:AdbOut = ''
$script:AdbRc = 0

function Find-Adb {
    $names = @('adb.exe', 'adb')

    $configured = [string]$script:Config['platform_tools_dir']
    if ($configured) {
        foreach ($name in $names) {
            $candidate = Join-Path $configured $name
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { $script:AdbBin = $candidate; return $true }
        }
    }

    $root = $script:ScriptDir
    for ($i = 0; $i -le 6; $i++) {
        foreach ($candidate in @(
                (Join-Path $root 'platform-tools\adb.exe'),
                (Join-Path $root 'platform-tools\adb'),
                (Join-Path $root 'adb.exe'),
                (Join-Path $root 'adb'))) {
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { $script:AdbBin = $candidate; return $true }
        }
        $parent = Split-Path -Parent $root
        if (-not $parent -or $parent -eq $root) { break }
        $root = $parent
    }

    $command = Get-Command 'adb' -ErrorAction SilentlyContinue
    if ($command) { $script:AdbBin = $command.Source; return $true }

    $script:AdbBin = ''
    return $false
}

function Require-Adb {
    if ($script:AdbBin -or (Find-Adb)) { return }
    Info 'adb was not found. Downloading Android Platform Tools ...'
    Download-Adb
    if (Find-Adb) {
        Ok "adb installed: $($script:AdbBin)"
        return
    }
    Err 'adb could not be downloaded.'
    Info 'Put Android Platform Tools in a platform-tools folder next to this script,'
    Info 'or install adb on your PATH, or run: .\firereplace.ps1 config set platform_tools_dir <folder>'
    Abort 'adb was not found.'
}

function Invoke-Adb {
    param([string[]]$Arguments)
    $all = @()
    if ($script:Serial) { $all += '-s'; $all += $script:Serial }
    $all += $Arguments
    try {
        $text = (& $script:AdbBin @all 2>&1 | Out-String)
        $script:AdbRc = $LASTEXITCODE
    } catch {
        $text = $_.Exception.Message
        $script:AdbRc = 1
    }
    $script:AdbOut = ($text -replace "`r", '').TrimEnd()
}

function Require-Device {
    Require-Adb
    if (-not $script:Serial) {
        Fail 'No device selected. Run: .\firereplace.ps1 connect <fire-tv-ip>   (or pass -Serial <serial>)'
    }
    Invoke-Adb @('get-state')
    $state = ($script:AdbOut -split "`n")[0].Trim()
    # The TV may have dropped the ADB connection (sleep, Wi-Fi). Try the saved IP once.
    $lastIp = [string]$script:Config['last_ip']
    if ($state -ne 'device' -and $lastIp) {
        Invoke-Adb @('connect', "$lastIp`:$($script:Config['port'])")
        Invoke-Adb @('devices')
        $state = ''
        foreach ($line in ($script:AdbOut -split "`n")) {
            $parts = $line.Trim() -split '\s+'
            if ($parts.Count -ge 2 -and $parts[0] -eq $script:Serial) { $state = $parts[1] }
        }
        if ($state -eq 'device') { Info "Reconnected to $($script:Serial) (saved IP $lastIp)" }
    }
    if ($state -ne 'device') {
        Err "Device $($script:Serial) is not ready (state: $(if ($state) { $state } else { 'unknown' }))."
        if ($lastIp) { Info "Run: .\firereplace.ps1 connect $lastIp   (or check that ADB Debugging is still on)" }
        else { Info 'Run: .\firereplace.ps1 connect <fire-tv-ip>' }
        Abort 'Device is not ready.'
    }
}

function Get-Setting {
    param([string]$Scope, [string]$Key)
    Invoke-Adb @('shell', 'settings', 'get', $Scope, $Key)
    $value = ($script:AdbOut -split "`n")[0].Trim()
    if (-not $value -or $value -eq 'null') { return '' }
    return $value
}

function Set-Setting {
    param([string]$Scope, [string]$Key, [string]$Value)
    Invoke-Adb @('shell', 'settings', 'put', $Scope, $Key, $Value)
}

function Get-Packages {
    param([string]$Filter = '')
    if ($Filter) {
        Invoke-Adb @('shell', 'pm', 'list', 'packages', $Filter)
    } else {
        Invoke-Adb @('shell', 'pm', 'list', 'packages')
    }
    $result = @()
    foreach ($line in ($script:AdbOut -split "`n")) {
        $trimmed = $line.Trim()
        if (-not $trimmed.StartsWith('package:')) { continue }
        $value = $trimmed.Substring(8)
        $equals = $value.LastIndexOf('=')
        if ($equals -ge 0) { $value = $value.Substring($equals + 1).Trim() }
        if ($value) { $result += $value }
    }
    return @($result | Sort-Object -Unique)
}

function Test-Guarded {
    param([string]$Package)
    if (Test-Refused $Package) { return $true }
    if ($script:CoreProtected -contains $Package) { return $true }
    if ($script:FireOsProtected -contains $Package) { return $true }
    return $false
}

# Package entries of a catalog tier: verified, extra or optional.
function Get-TierEntries {
    param([string]$Tier)
    switch ($Tier) {
        'verified' { return @($script:VerifiedDebloat | ForEach-Object { @{ Package = $_; Note = '' } }) }
        'extra' { return @($script:ExtraSafe) }
        'optional' { return @($script:OptionalPackages) }
    }
    return @()
}

function Get-TierList {
    param($Entries)
    return @($Entries | ForEach-Object { $_.Package })
}

function Get-Installed { return @(Get-Packages) }
function Get-Disabled { return @(Get-Packages '-d') }

function Get-ApkDir {
    $configured = [string]$script:Config['apk_dir']
    if ($configured -and (Test-Path -LiteralPath $configured -PathType Container)) { return $configured }
    $root = $script:ScriptDir
    for ($i = 0; $i -le 6; $i++) {
        $candidate = Join-Path $root 'apks'
        if (Test-Path -LiteralPath $candidate -PathType Container) { return $candidate }
        $parent = Split-Path -Parent $root
        if (-not $parent -or $parent -eq $root) { break }
        $root = $parent
    }
    return ''
}

function Find-Apk {
    param([string]$Dir, [string]$Pattern)
    if (-not $Dir) { return '' }
    if (-not (Test-Path -LiteralPath $Dir -PathType Container)) { return '' }
    $match = Get-ChildItem -LiteralPath $Dir -Filter $Pattern -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($match) { return $match.FullName }
    return ''
}

# ---------------------------------------------------------------------------
# Downloads (adb and launcher APKs)
# ---------------------------------------------------------------------------

function Get-WriteApkDir {
    $configured = [string]$script:Config['apk_dir']
    if ($configured) {
        try { New-Item -ItemType Directory -Path $configured -Force | Out-Null } catch { }
        return $configured
    }
    $dir = Join-Path $script:ScriptDir 'apks'
    try { New-Item -ItemType Directory -Path $dir -Force | Out-Null } catch { }
    return $dir
}

function Get-CatalogEntry {
    param([string]$Id)
    foreach ($entry in $script:LauncherCatalog) {
        if ($entry.Id -eq $Id) { return $entry }
    }
    return $null
}

# Downloads a file. Returns $true on success. Prints nothing.
function Download-File {
    param([string]$Url, [string]$Destination)
    $part = "$Destination.part"
    try {
        if (Test-Path -LiteralPath $part) { Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue }
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -Uri $Url -OutFile $part -UseBasicParsing
        if (Test-Path -LiteralPath $Destination) { Remove-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue }
        Move-Item -LiteralPath $part -Destination $Destination
        return $true
    } catch {
        Write-Host "error  Download failed: $Url ($($_.Exception.Message))" -ForegroundColor Red
        if (Test-Path -LiteralPath $part) { Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue }
        return $false
    }
}

# Downloads Android Platform Tools for this OS and unpacks them into .\platform-tools.
function Download-Adb {
    $zipUrl = 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip'
    try {
        if ($PSVersionTable.PSVersion.Major -ge 6 -and -not $IsWindows) {
            $kernel = (& uname -s)
            if ($kernel -eq 'Darwin') { $zipUrl = 'https://dl.google.com/android/repository/platform-tools-latest-darwin.zip' }
            elseif ($kernel -eq 'Linux') { $zipUrl = 'https://dl.google.com/android/repository/platform-tools-latest-linux.zip' }
        }
    } catch { }

    $tmpZip = Join-Path ([System.IO.Path]::GetTempPath()) ('firereplace-platform-tools-' + [guid]::NewGuid().ToString('N') + '.zip')
    Info 'Downloading Android Platform Tools ...'
    if (-not (Download-File -Url $zipUrl -Destination $tmpZip)) { return }
    Info "Extracting into $(Join-Path $script:ScriptDir 'platform-tools') ..."
    try {
        Expand-Archive -LiteralPath $tmpZip -DestinationPath $script:ScriptDir -Force
    } catch {
        Err "Could not extract the Platform Tools archive: $($_.Exception.Message)"
    } finally {
        Remove-Item -LiteralPath $tmpZip -Force -ErrorAction SilentlyContinue
    }
}

# Lists the release assets of a GitHub repo. Tries the API first, then the release pages.
function Get-GitHubAssets {
    param([string]$Repo)
    $result = @()

    foreach ($api in @("https://api.github.com/repos/$Repo/releases/latest", "https://api.github.com/repos/$Repo/releases?per_page=1")) {
        try {
            $data = Invoke-RestMethod -Uri $api -Headers @{ 'User-Agent' = 'FireReplace' } -ErrorAction Stop
            $release = @($data)[0]
            foreach ($asset in @($release.assets)) {
                if ($asset.name -and $asset.browser_download_url) {
                    $result += [pscustomobject]@{ Name = [string]$asset.name; Url = [string]$asset.browser_download_url }
                }
            }
            if ($result.Count -gt 0) { return $result }
        } catch { }
    }

    try {
        $response = Invoke-WebRequest -Uri "https://github.com/$Repo/releases/latest" -UseBasicParsing
        $final = $response.BaseResponse.ResponseUri
        if (-not $final) { $final = $response.BaseResponse.RequestMessage.RequestUri }
        $tag = ($final.ToString().TrimEnd('/') -split '/')[-1]
        if ($tag -and $tag -ne 'releases') {
            $html = (Invoke-WebRequest -Uri "https://github.com/$Repo/releases/expanded_assets/$tag" -UseBasicParsing).Content
            foreach ($m in [regex]::Matches($html, 'href="([^"]+\.apk)"')) {
                $href = $m.Groups[1].Value
                if ($href -match '^http') { $url = $href } elseif ($href.StartsWith('/')) { $url = "https://github.com$href" } else { $url = "https://github.com/$href" }
                $result += [pscustomobject]@{ Name = ($url -split '/')[-1]; Url = $url }
            }
            if ($result.Count -gt 0) { return $result }
        }
    } catch { }

    # Last resort: the releases page itself (used when every release is a pre-release).
    try {
        $html = (Invoke-WebRequest -Uri "https://github.com/$Repo/releases" -UseBasicParsing).Content
        $seen = @{}
        foreach ($m in [regex]::Matches($html, '/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/releases/download/[^"'']+\.apk')) {
            $href = $m.Value
            if ($seen.ContainsKey($href)) { continue }
            $seen[$href] = $true
            $url = "https://github.com$href"
            $result += [pscustomobject]@{ Name = ($url -split '/')[-1]; Url = $url }
        }
    } catch { }

    return $result
}

# Device CPU type, used to pick the right APK from a release. Empty when unknown.
function Get-DeviceAbi {
    if (-not $script:AdbBin -or -not $script:Serial) { return '' }
    Invoke-Adb @('shell', 'getprop', 'ro.product.cpu.abi')
    return ($script:AdbOut -split "`n")[0].Trim()
}

# Picks the best matching APK asset URL for a repo. Empty when none matches.
function Select-GitHubAsset {
    param([string]$Repo, [string]$Match)
    $abi = Get-DeviceAbi
    $best = ''
    $bestScore = -1000
    foreach ($asset in (Get-GitHubAssets -Repo $Repo)) {
        $low = $asset.Name.ToLowerInvariant()
        if (-not $low.EndsWith('.apk')) { continue }
        if ($Match -and ($low.IndexOf($Match.ToLowerInvariant()) -lt 0)) { continue }
        $score = 1
        if ($abi -and ($low.IndexOf($abi.ToLowerInvariant()) -ge 0)) { $score += 100 }
        if ($low.IndexOf('universal') -ge 0) { $score += 50 }
        if (-not $abi -and ($low.IndexOf('armeabi-v7a') -ge 0)) { $score += 40 }
        if ($low.IndexOf('armeabi') -ge 0) { $score += 10 }
        if ($low -match 'x86|mips|riscv') { $score -= 5 }
        if ($score -gt $bestScore) { $bestScore = $score; $best = $asset.Url }
    }
    return $best
}

# Returns the path of the APK for a catalog id. Downloads it when it is missing.
function Ensure-LauncherApk {
    param([string]$Id)
    $entry = Get-CatalogEntry -Id $Id
    if (-not $entry) { return '' }
    $dir = Get-WriteApkDir
    $found = Find-Apk -Dir $dir -Pattern $entry.Glob
    if (-not $found) {
        $candidate = Join-Path $dir "$Id.apk"
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { $found = $candidate }
    }
    if ($found) { return $found }

    Write-Host "Downloading $($entry.Name) ..."
    $url = Select-GitHubAsset -Repo $entry.Repo -Match $entry.Asset
    if (-not $url) {
        Write-Host "error  No APK download found for $($entry.Name) ($($entry.Repo))." -ForegroundColor Red
        return ''
    }
    $dest = Join-Path $dir "$Id.apk"
    if (Download-File -Url $url -Destination $dest) {
        Write-Host "  ok  Downloaded $($entry.Name) -> $dest" -ForegroundColor Green
        return $dest
    }
    return ''
}

function Show-LauncherCatalog {
    Info 'Available launchers'
    foreach ($entry in $script:LauncherCatalog) {
        if ($entry.Id -eq 'homeonfire') { continue }
        Info ("  {0,-13} {1}" -f $entry.Id, $entry.Name)
        Info ("                {0}" -f $entry.Note)
    }
    Info ''
    Info 'Install one with: .\firereplace.ps1 launcher pick <id>'
}

function Get-PackageState {
    param([string]$Package, [string[]]$Installed, [string[]]$Disabled)
    if ($Disabled -contains $Package) { return 'disabled' }
    if ($Installed -contains $Package) {
        if (Test-Refused $Package) { return 'protected (Fire OS)' }
        return 'enabled'
    }
    return 'not installed'
}

# ---------------------------------------------------------------------------
# Plan (review, confirm, execute)
# ---------------------------------------------------------------------------

$script:Plan = @()
$script:PlanFailed = 0
$script:DryRun = $false
$script:AssumeYes = $false

function Reset-Plan { $script:Plan = @() }

function Add-Plan {
    param([string]$Kind, [string]$Target, [string]$Current, [string]$New, [string]$Detail = '')
    $script:Plan += [pscustomobject]@{
        Kind = $Kind; Target = $Target; Current = $Current; New = $New; Detail = $Detail
    }
}

function Get-PlanPreview {
    param($Item)
    switch ($Item.Kind) {
        'setting'       { return "adb -s $($script:Serial) shell settings put $($Item.Target) $($Item.New)" }
        'setting_delete' { return "adb -s $($script:Serial) shell settings delete $($Item.Target)" }
        'killall'       { return "adb -s $($script:Serial) shell am kill-all" }
        'trimcache'     { return "adb -s $($script:Serial) shell pm trim-caches 999999999999" }
        'accessibility' { return "adb -s $($script:Serial) shell settings put secure enabled_accessibility_services `"$($Item.New)`"" }
        'disable'       { return "adb -s $($script:Serial) shell pm disable-user --user 0 $($Item.Target)" }
        'enable'        { return "adb -s $($script:Serial) shell pm enable $($Item.Target)" }
        'install'       { return "adb -s $($script:Serial) install -r `"$($Item.Target)`"" }
        'grant'         { return "adb -s $($script:Serial) shell pm grant $($Item.Target) $($Item.New)" }
        'notify'        { return "adb -s $($script:Serial) shell cmd notification allow_listener $($Item.Target)" }
        'reboot'        { return "adb -s $($script:Serial) reboot" }
    }
    return ''
}

function Confirm-Action {
    param([string]$Prompt)
    if ($script:AssumeYes) { return $true }
    try {
        $answer = Read-Host "$Prompt [y/N]"
    } catch {
        return $false
    }
    return ($answer -match '^(y|yes)$')
}

function Invoke-Change {
    param($Item)
    $kind = $Item.Kind
    $target = $Item.Target
    $value = $Item.New
    $text = ''
    $succeeded = $false

    switch ($kind) {
        'setting' {
            $parts = $target.Split(' ', 2)
            Set-Setting -Scope $parts[0] -Key $parts[1] -Value $value
            $text = $script:AdbOut
            $succeeded = ($script:AdbRc -eq 0)
        }
        'setting_delete' {
            $parts = $target.Split(' ', 2)
            Invoke-Adb @('shell', 'settings', 'delete', $parts[0], $parts[1])
            $text = $script:AdbOut
            $succeeded = ($script:AdbRc -eq 0)
        }
        'killall' {
            Invoke-Adb @('shell', 'am', 'kill-all')
            $text = $script:AdbOut
            $succeeded = ($script:AdbRc -eq 0)
        }
        'trimcache' {
            Invoke-Adb @('shell', 'pm', 'trim-caches', '999999999999')
            $text = $script:AdbOut
            $succeeded = ($script:AdbRc -eq 0)
        }
        'accessibility' {
            Set-Setting -Scope 'secure' -Key 'enabled_accessibility_services' -Value $value
            $text = $script:AdbOut
            $succeeded = ($script:AdbRc -eq 0)
        }
        'disable' {
            Invoke-Adb @('shell', 'pm', 'disable-user', '--user', '0', $target)
            $text = $script:AdbOut
            $succeeded = ($script:AdbRc -eq 0)
            if (-not $succeeded -and ($text -match 'protected package')) {
                Add-RefusedPackage $target
                return [pscustomobject]@{ Succeeded = $false; Text = 'Fire OS protects this package on this TV. FireReplace saved it and will skip it from now on.' }
            }
        }
        'enable' {
            Invoke-Adb @('shell', 'pm', 'enable', $target)
            $text = $script:AdbOut
            $succeeded = ($script:AdbRc -eq 0)
        }
        'install' {
            Invoke-Adb @('install', '-r', $target)
            $text = $script:AdbOut
            $succeeded = ($text -match 'Success')
        }
        'grant' {
            Invoke-Adb @('shell', 'pm', 'grant', $target, $value)
            $text = $script:AdbOut
            $succeeded = ($script:AdbRc -eq 0)
        }
        'notify' {
            Invoke-Adb @('shell', 'cmd', 'notification', 'allow_listener', $target)
            $text = $script:AdbOut
            $succeeded = ($script:AdbRc -eq 0)
        }
        'reboot' {
            Invoke-Adb @('reboot')
            $text = $script:AdbOut
            $succeeded = ($script:AdbRc -eq 0)
        }
    }

    if ($succeeded) {
        if ($kind -eq 'disable' -or $kind -eq 'enable') {
            if ($text -match 'Unknown package' -or $text -match 'Error:') { $succeeded = $false }
        }
        if ($kind -eq 'grant' -or $kind -eq 'notify') {
            if ($text -match 'Exception' -or $text -match 'Error:') { $succeeded = $false }
        }
    }
    if ($succeeded) {
        if ($text -match 'SecurityException' -or $text -match 'Permission Denial' -or $text -match 'not allowed to disable') {
            $succeeded = $false
        }
    }

    return [pscustomobject]@{ Succeeded = $succeeded; Text = $text }
}

# Shows the plan, asks, and runs it. Returns $true when changes were applied.
function Invoke-Plan {
    param([string]$Title, [string]$Description)
    $script:PlanFailed = 0
    $count = @($script:Plan).Count

    if ($count -eq 0) {
        Info "$Title`: already up to date, nothing to change."
        return $false
    }

    Info ''
    Info $Title
    Info $Description
    Info ''
    for ($i = 0; $i -lt $count; $i++) {
        $item = $script:Plan[$i]
        Info "  $($i + 1). $($item.Kind) $($item.Target)"
        Info "     current: $($item.Current)"
        Info "     new:     $($item.New)"
        if ($item.Detail) { Info "     note:    $($item.Detail)" }
        Info "     command: $(Get-PlanPreview $item)"
    }
    Info ''

    if ($script:DryRun -or $script:Config['dry_run'] -eq '1') {
        Info "Dry run: $count change(s) would be applied. Nothing was sent to the device."
        return $false
    }

    if (-not (Confirm-Action "Apply $count change(s)?")) {
        Info 'Cancelled. Nothing was changed.'
        return $false
    }

    $applied = 0
    $failed = 0
    foreach ($item in $script:Plan) {
        $result = Invoke-Change $item
        if ($result.Succeeded) {
            $applied++
            Ok "$($item.Kind) $($item.Target)"
        } else {
            $failed++
            $detail = $result.Text
            if ($detail) { $detail = (($detail -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -First 1)) }
            if (-not $detail) { $detail = 'unknown error' }
            Err "$($item.Kind) $($item.Target) failed: $detail"
        }
    }

    $script:PlanFailed = $failed
    Info ''
    if ($failed -eq 0) {
        Info "$applied change(s) applied."
        return $true
    }
    Warn "$applied applied, $failed failed."
    return $true
}

# ---------------------------------------------------------------------------
# Commands
# ---------------------------------------------------------------------------

function Show-Usage {
    $text = @"
FireReplace $($script:Version) - Fire TV customization over ADB

Usage:
  .\firereplace.ps1 <command> [options]

Connection:
  connect <ip> [port]        Connect to the Fire TV and check authorization
  connect                    Reconnect to the saved Fire TV IP
  disconnect                 Disconnect from the Fire TV
  devices                    List ADB devices
  known                      List saved Fire TV IPs
  status                     Device summary

Tools:
  preset list                Show the pre-made presets
  preset apply <name>        Apply a preset (speed-safe, speed-max, privacy, full)
  speed report               Running processes, memory and what is still enabled
  speed boost [max]          Max speed: safe packages + speed settings + stop background apps
  speed free                 Stop background apps now (am kill-all)
  dns show                   Show Private DNS mode and server
  dns set <host>             Use a Private DNS server (blocks ads, for example AdGuard)
  dns off                    Return to the network DNS
  cache clear                Clear app caches (keeps app data)
  debloat list               Show verified, extra safe, optional and protected packages
  debloat disable [pkg...]   Disable the verified packages present on the TV (or the given ones)
  debloat extra              Disable extra safe packages (no feature is lost)
  debloat optional           Disable optional packages (Alexa, Kids, Silk, Live TV...)
  debloat all-safe           Disable verified and extra safe packages
  debloat enable [pkg...]    Re-enable disabled verified packages (or the given ones)
  debloat enable-all         Re-enable every disabled package in the lists
  launcher list              List the launchers FireReplace can download and install
  launcher pick <id>         Download, install and set up one launcher (with Home on Fire)
  launcher status            Show launcher apps, APK files and accessibility state
  launcher setup             Install Home on Fire and Projectivy Launcher
  launcher notify            Allow notification access for Projectivy Launcher
  settings list [group]      Show settings and their current values
  settings apply <group>     Apply a setting group
  settings revert <group>    Return a setting group to Fire OS defaults
  packages [filter] [text]   List packages (filter: all, enabled, disabled, protected)
  disable <package>          Disable one package
  enable <package>           Enable one package
  install <apk-file>         Install an APK file
  backup create              Save settings and package states
  backup list                List local backups
  backup restore [name]      Restore a backup (newest when no name is given)
  reboot                     Reboot the Fire TV

Setup:
  download-adb               Download Android Platform Tools for this computer
  doctor                     Check adb, the device connection and the APK files
  config show                Show the configuration
  config set <key> <value>   Change one configuration value
                             keys: platform_tools_dir, apk_dir, dry_run, port,
                                   connect_timeout, command_timeout, last_ip
  version                    Show the version
  menu                       Open the interactive menu (also: run with no arguments)

Setting groups:
  animations       window/transition/animator scales set to 0 (verified)
  privacy          usage metrics upload and ad limits (verified)
  speed            background app/process limits and do-not-keep-activities (experimental)
  screensaver      system screen saver keys (experimental)
  dns              Private DNS ad blocking server (experimental)
  usage-marketing  extra usage and marketing keys (experimental)

Options:
  -Serial <serial>     Target a specific device
  --dry-run            Show what would run and change nothing
  -Yes                 Do not ask for confirmation
  -Help                Show this help
"@
    Write-Output $text
}

function Show-Version { Info "FireReplace $($script:Version)" }

function Show-Devices {
    Require-Adb
    Invoke-Adb @('devices')
    foreach ($line in ($script:AdbOut -split "`n")) {
        $trimmed = $line.Trim()
        if (-not $trimmed) { continue }
        if ($trimmed -match '^List of devices') { continue }
        if ($trimmed -match '^\* daemon') { continue }
        if ($trimmed -match '^adb server') { continue }
        Info $trimmed
    }
    if ($script:AdbOut -notmatch '(?m)^[^ ]+[ \t]+device') {
        Info 'No authorized device is listed yet.'
    }
}

function Connect-Device {
    param([string]$Ip, [string]$Port)
    Require-Adb
    if (-not $Ip) {
        $Ip = [string]$script:Config['last_ip']
        if (-not $Ip) { Fail 'Usage: .\firereplace.ps1 connect <ip> [port]   (no saved TV yet)' }
        Info "Using the saved Fire TV IP: $Ip"
    }
    if (-not $Port) { $Port = $script:Config['port'] }
    if ($Ip -notmatch '^\d{1,3}(\.\d{1,3}){3}$') {
        Fail "'$Ip' is not an IPv4 address. Find it under Settings > My Fire TV > About > Network."
    }

    $endpoint = "$Ip`:$Port"
    Info "Connecting to $endpoint ..."
    Invoke-Adb @('connect', $endpoint)
    if ($script:AdbRc -ne 0 -or $script:AdbOut -match 'unable to connect|cannot connect|failed to connect|No route') {
        Err "Could not connect to $endpoint."
        Info 'Check that ADB Debugging is on and that the TV is on the same network.'
        Info "Detail: $($script:AdbOut)"
        Abort 'Could not connect.'
    }

    Invoke-Adb @('devices')
    $state = ''
    foreach ($line in ($script:AdbOut -split "`n")) {
        $parts = $line.Trim() -split '\s+'
        if ($parts.Count -ge 2 -and $parts[0] -eq $endpoint) { $state = $parts[1] }
    }

    if ($state -eq 'device') {
        $script:Serial = $endpoint
        $script:Config['last_ip'] = $Ip
        $script:Config['last_serial'] = $endpoint
        Remember-Ip $Ip
        Save-Config | Out-Null
        Ok "Connected to $endpoint"
    } elseif ($state -eq 'unauthorized' -or $state -eq 'authorizing') {
        $script:Serial = $endpoint
        $script:Config['last_ip'] = $Ip
        $script:Config['last_serial'] = $endpoint
        Remember-Ip $Ip
        Save-Config | Out-Null
        Warn 'The Fire TV has not authorized this computer yet.'
        Info "Look at your TV and select Allow, then run: .\firereplace.ps1 connect $Ip"
        Abort 'The Fire TV has not authorized this computer yet.'
    } else {
        Err "The TV did not appear as authorized (state: $(if ($state) { $state } else { 'missing' }))."
        Info "Detail: $($script:AdbOut)"
        Abort 'The TV did not appear as authorized.'
    }
}

function Disconnect-Device {
    Require-Adb
    $target = $script:Serial
    if (-not $target) { $target = $script:Config['last_serial'] }
    if (-not $target) { Info 'Not connected.'; return }
    Invoke-Adb @('disconnect', $target)
    Info $script:AdbOut
    if ($script:Config['last_serial'] -eq $target) {
        $script:Config['last_serial'] = ''
        Save-Config | Out-Null
    }
}

function Show-Doctor {
    Info "FireReplace $($script:Version) - setup check"
    Info ''
    if (Find-Adb) {
        Ok "adb: $($script:AdbBin)"
        Invoke-Adb @('version')
        $first = ($script:AdbOut -split "`n")[0]
        Info "     $first"
    } else {
        Err 'adb: not found (put platform-tools next to this script or on PATH)'
    }
    Info ''
    if ($script:AdbBin) {
        Invoke-Adb @('devices')
        $found = @()
        foreach ($line in ($script:AdbOut -split "`n")) {
            if ($line.Trim() -match '^[^ ]+\s+(device|unauthorized|offline|authorizing)') { $found += $line.Trim() }
        }
        Info "ADB devices: $($found.Count)"
        foreach ($line in $found) { Info "  $line" }
        if ($script:Config['last_serial']) {
            Info "Selected device: $($script:Config['last_serial'])"
        } else {
            Info 'Selected device: none (run: .\firereplace.ps1 connect <ip>)'
        }
    }
    Info ''
    $dir = Get-ApkDir
    if ($dir) {
        Ok "APK folder: $dir"
        $apk = Find-Apk -Dir $dir -Pattern $script:HofApkGlob
        if ($apk) { Ok "Home on Fire: $(Split-Path -Leaf $apk)" } else { Warn "Home on Fire: no file matching $($script:HofApkGlob)" }
        $apk = Find-Apk -Dir $dir -Pattern $script:ProjApkGlob
        if ($apk) { Ok "Projectivy Launcher: $(Split-Path -Leaf $apk)" } else { Warn "Projectivy Launcher: no file matching $($script:ProjApkGlob)" }
    } else {
        Warn 'APK folder: not found (create an apks folder next to this script)'
    }
    Info ''
    Info "Config file: $($script:ConfigFile)"
    Info "Backups:     $($script:BackupDir)"
    if ($script:Config['dry_run'] -eq '1') { Info 'Dry run:     on' } else { Info 'Dry run:     off' }
}

function Get-Prop {
    param([hashtable]$Props, [string]$Key)
    if ($Props.ContainsKey($Key)) { return [string]$Props[$Key] }
    return ''
}

function Get-ProcessCount {
    Invoke-Adb @('shell', 'ps', '-A')
    $out = $script:AdbOut
    if ($script:AdbRc -ne 0 -or -not $out) {
        Invoke-Adb @('shell', 'ps')
        $out = $script:AdbOut
    }
    $count = @($out -split "`r?`n" | Where-Object { $_.Trim() -and ($_ -notmatch '^\s*(USER|user)\s') }).Count
    return $count
}

function Get-MemKb {
    param([string]$Key)
    Invoke-Adb @('shell', 'cat', '/proc/meminfo')
    $pattern = '^\s*' + $Key + ':\s+(\d+)'
    foreach ($line in ($script:AdbOut -split "`r?`n")) {
        if ($line -match $pattern) { return [int64]$Matches[1] }
    }
    return [int64]0
}

function Show-SpeedReport {
    Require-Device
    $model = Get-PropLine 'ro.product.model'
    $fireos = Get-PropLine 'ro.build.version.name'
    $procs = Get-ProcessCount
    $memTotal = Get-MemKb 'MemTotal'
    $memAvail = Get-MemKb 'MemAvailable'
    if ($memAvail -eq 0) { $memAvail = Get-MemKb 'MemFree' }
    $installed = Get-Installed
    $disabled = Get-Disabled

    Info 'Speed report'
    Info "  Device: $(if ($model) { $model } else { 'unknown' }) ($(if ($fireos) { $fireos } else { 'unknown' }))"
    Info "  Running processes: $procs"
    if ($memTotal -gt 0 -and $memAvail -gt 0) {
        Info "  Memory: $([int]($memAvail / 1024)) MB available of $([int]($memTotal / 1024)) MB"
    }
    Info ''
    Info '  Packages from the FireReplace lists'
    $tiers = @(
        @{ Tier = 'verified'; Label = 'Verified'; Text = 'safe, verified' }
        @{ Tier = 'extra'; Label = 'Extra safe'; Text = 'safe, no feature lost' }
        @{ Tier = 'optional'; Label = 'Optional'; Text = 'turns off a feature' }
    )
    foreach ($t in $tiers) {
        $total = 0; $off = 0
        foreach ($pkg in (Get-TierList (Get-TierEntries $t.Tier))) {
            if ($installed -contains $pkg) {
                $total++
                if ($disabled -contains $pkg) { $off++ }
            }
        }
        Info ("    {0,-12} {1} of {2} disabled  ({3})" -f $t.Label, $off, $total, $t.Text)
    }
    Info ''
    Info '  Speed settings'
    foreach ($group in @('animations', 'speed')) {
        $nApplied = 0; $nTotal = 0
        foreach ($setting in $script:SettingGroups[$group]) {
            $nTotal++
            $current = Get-Setting -Scope $setting.Scope -Key $setting.Key
            if ($current -eq $setting.Applied) { $nApplied++ }
        }
        if ($nApplied -eq $nTotal) { $state = 'applied' }
        elseif ($nApplied -eq 0) { $state = 'default' }
        else { $state = "partly applied ($nApplied of $nTotal)" }
        Info ("    {0,-12} {1}" -f $group, $state)
    }
    Info ''
    Info "  Run 'speed boost' to disable the safe packages and apply the speed settings."
    Info "  Run 'speed boost max' to also turn off optional apps."
    Info "  A restart frees the most memory. 'speed free' stops background apps now."
}

function Get-PropLine {
    param([string]$Key)
    Invoke-Adb @('shell', 'getprop', $Key)
    return $script:AdbOut.Trim()
}

function Invoke-SpeedFree {
    Require-Device
    Reset-Plan
    Add-Plan 'killall' 'background processes' 'running' 'stopped' 'Stops background apps now. They start again as you use the TV.'
    Invoke-Plan 'Free memory now' 'Asks Android to stop background processes. No app is uninstalled or disabled.' | Out-Null
}

function Invoke-SpeedBoost {
    param([string]$Profile = 'safe')
    if ($Profile -notin @('safe', 'max')) { Fail "Unknown profile: $Profile (use safe or max)" }
    Require-Device
    $installed = Get-Installed
    $disabled = Get-Disabled
    Reset-Plan

    $tiers = @('verified', 'extra')
    if ($Profile -eq 'max') { $tiers += 'optional' }
    foreach ($tier in $tiers) {
        foreach ($entry in (Get-TierEntries $tier)) {
            $pkg = $entry.Package
            if (($installed -contains $pkg) -and ($disabled -notcontains $pkg) -and (-not (Test-Guarded $pkg))) {
                $note = $entry.Note
                if ($tier -eq 'optional') { $note = "Turns off: $note" }
                Add-Plan 'disable' $pkg 'enabled' 'disabled' $note
            }
        }
    }
    foreach ($group in @('animations', 'speed')) {
        foreach ($setting in $script:SettingGroups[$group]) {
            $current = Get-Setting -Scope $setting.Scope -Key $setting.Key
            if ($current -eq $setting.Applied) { continue }
            $shown = if ($current) { $current } else { 'not set' }
            Add-Plan 'setting' "$($setting.Scope) $($setting.Key)" $shown $setting.Applied "$($setting.Name). Experimental setting, not confirmed on the reference device."
        }
    }
    Add-Plan 'killall' 'background processes' 'running' 'stopped' 'Stops background apps now. They start again as you use the TV.'

    if ($Profile -eq 'max') {
        Invoke-Plan 'Max speed boost (with optional apps)' 'Disables all safe and optional packages, applies the animation and process-limit settings, and stops background apps now.' | Out-Null
    } else {
        Invoke-Plan 'Max speed boost (safe)' 'Disables verified and extra safe packages, applies the animation and process-limit settings, and stops background apps now.' | Out-Null
    }
}

function Invoke-Speed {
    param([string]$Action = 'report', [string]$Profile = 'safe')
    if (-not $Action) { $Action = 'report' }
    if (-not $Profile) { $Profile = 'safe' }
    switch ($Action) {
        { $_ -in @('report', 'status') } { Show-SpeedReport }
        'free' { Invoke-SpeedFree }
        'kill' { Invoke-SpeedFree }
        'boost' { Invoke-SpeedBoost -Profile $Profile }
        default { Fail "Unknown speed action: $Action (use report, boost [max] or free)" }
    }
}

# ---------------------------------------------------------------------------
# Private DNS, cache and saved TVs
# ---------------------------------------------------------------------------

function Invoke-Dns {
    param([string]$Action = 'show', [string]$HostName = '')
    if (-not $Action) { $Action = 'show' }
    Require-Device
    switch ($Action) {
        'show' {
            $mode = Get-Setting -Scope 'global' -Key 'private_dns_mode'
            $spec = Get-Setting -Scope 'global' -Key 'private_dns_specifier'
            Info 'Private DNS'
            Info "  Mode:   $(if ($mode) { $mode } else { 'not set (Fire OS default)' })"
            Info "  Server: $(if ($spec) { $spec } else { 'not set' })"
            Info ''
            Info '  Known filter hosts:'
            Info '    dns.adguard-dns.com          AdGuard DNS (blocks ads and trackers)'
            Info '    family.adguard-dns.com       AdGuard Family DNS (also blocks adult content)'
            Info '    dns.quad9.net                Quad9 (blocks malware)'
        }
        'set' {
            if (-not $HostName) { Fail 'Usage: .\firereplace.ps1 dns set <host>  (for example dns.adguard-dns.com)' }
            if ($HostName -notmatch '^[A-Za-z0-9.-]+$') { Fail "'$HostName' is not a host name." }
            Reset-Plan
            $mCur = Get-Setting -Scope 'global' -Key 'private_dns_mode'
            $sCur = Get-Setting -Scope 'global' -Key 'private_dns_specifier'
            if ($mCur -ne 'hostname') {
                $shown = if ($mCur) { $mCur } else { 'not set' }
                Add-Plan 'setting' 'global private_dns_mode' $shown 'hostname' 'Private DNS uses DNS over TLS.'
            }
            if ($sCur -ne $HostName) {
                $shown = if ($sCur) { $sCur } else { 'not set' }
                Add-Plan 'setting' 'global private_dns_specifier' $shown $HostName 'Every DNS lookup goes to this server.'
            }
            Invoke-Plan "Private DNS: $HostName" "Ad and tracker domains are blocked for the whole TV. Apps and the Appstore still work. Turn it off with: .\firereplace.ps1 dns off" | Out-Null
        }
        { $_ -in @('off', 'auto') } {
            Reset-Plan
            $mCur = Get-Setting -Scope 'global' -Key 'private_dns_mode'
            $sCur = Get-Setting -Scope 'global' -Key 'private_dns_specifier'
            if ($mCur) { Add-Plan 'setting_delete' 'global private_dns_mode' $mCur '(removed)' 'Fire OS uses its default again.' }
            if ($sCur) { Add-Plan 'setting_delete' 'global private_dns_specifier' $sCur '(removed)' 'Fire OS uses its default again.' }
            Invoke-Plan 'Private DNS off' 'Deletes the Private DNS keys so Fire OS uses the network DNS again.' | Out-Null
        }
        default { Fail "Unknown dns action: $Action (use show, set <host> or off)" }
    }
}

function Invoke-Cache {
    param([string]$Action = 'clear')
    if (-not $Action) { $Action = 'clear' }
    if ($Action -ne 'clear') { Fail "Unknown cache action: $Action (use clear)" }
    Require-Device
    Reset-Plan
    Add-Plan 'trimcache' 'app caches' 'used' 'cleared' 'Frees cached files only. No app is removed and no login or setting is lost.'
    Invoke-Plan 'Clear app caches' 'Runs pm trim-caches. Android removes cache files and keeps app data.' | Out-Null
}

function Show-KnownIps {
    $list = @(([string]$script:Config['known_ips']) -split ',' | Where-Object { $_ })
    if ($list.Count -eq 0) {
        Info 'No saved Fire TV IPs yet. Connect once with: .\firereplace.ps1 connect <ip>'
        return
    }
    Info 'Saved Fire TV IPs (newest first)'
    for ($i = 0; $i -lt $list.Count; $i++) {
        if ($list[$i] -eq $script:Config['last_ip']) {
            Info ("  [{0}] {1,-18} last connected" -f ($i + 1), $list[$i])
        } else {
            Info ("  [{0}] {1}" -f ($i + 1), $list[$i])
        }
    }
}

# ---------------------------------------------------------------------------
# Presets (pre-made bundles)
# ---------------------------------------------------------------------------

$script:PresetNames = @('speed-safe', 'speed-max', 'privacy', 'full')

function Get-PresetInfo {
    param([string]$Name)
    switch ($Name) {
        'speed-safe' { return @{ Packages = @('verified', 'extra'); Groups = @('animations', 'speed'); Kill = $true; Description = 'Disable verified and extra safe packages, set animations to 0, apply the speed limits and stop background apps.' } }
        'speed-max'  { return @{ Packages = @('verified', 'extra', 'optional'); Groups = @('animations', 'speed'); Kill = $true; Description = 'Same as Speed (safe), and also disable optional apps (Alexa, Kids, Silk, Live TV, updates).' } }
        'privacy'    { return @{ Packages = @('verified', 'extra'); Groups = @('privacy'); Kill = $false; Description = 'Apply the privacy settings and disable telemetry and ad packages.' } }
        'full'       { return @{ Packages = @('verified', 'extra', 'optional'); Groups = @('animations', 'privacy', 'speed', 'screensaver', 'usage-marketing'); Kill = $true; Description = 'All listed packages, all setting groups and stop background apps.' } }
    }
    return $null
}

function Show-Presets {
    Info 'Presets'
    foreach ($name in $script:PresetNames) {
        $p = Get-PresetInfo $name
        Info ("  {0,-12} {1}" -f $name, $p.Description)
    }
    Info ''
    Info 'Apply one with: .\firereplace.ps1 preset apply <name>'
}

function Invoke-Preset {
    param([string]$Action = 'list', [string]$Name = '')
    if (-not $Action) { $Action = 'list' }
    switch ($Action) {
        'list' { Show-Presets }
        'apply' {
            if (-not $Name) { Fail 'Usage: .\firereplace.ps1 preset apply <name>  (see: .\firereplace.ps1 preset list)' }
            $p = Get-PresetInfo $Name
            if (-not $p) { Fail "Unknown preset: $Name (see: .\firereplace.ps1 preset list)" }
            Require-Device
            $installed = Get-Installed
            $disabled = Get-Disabled
            Reset-Plan
            foreach ($tier in $p.Packages) {
                foreach ($entry in (Get-TierEntries $tier)) {
                    $pkg = $entry.Package
                    if (($installed -contains $pkg) -and ($disabled -notcontains $pkg) -and (-not (Test-Guarded $pkg))) {
                        $note = $entry.Note
                        if ($tier -eq 'optional') { $note = "Turns off: $note" }
                        Add-Plan 'disable' $pkg 'enabled' 'disabled' $note
                    }
                }
            }
            foreach ($group in $p.Groups) {
                foreach ($setting in $script:SettingGroups[$group]) {
                    $current = Get-Setting -Scope $setting.Scope -Key $setting.Key
                    if ($current -eq $setting.Applied) { continue }
                    $shown = if ($current) { $current } else { 'not set' }
                    $note = "$($setting.Name)."
                    if ($setting.Confidence -eq 'experimental') { $note = "$($setting.Name). Experimental setting, not confirmed on the reference device." }
                    Add-Plan 'setting' "$($setting.Scope) $($setting.Key)" $shown $setting.Applied $note
                }
            }
            if ($p.Kill) {
                Add-Plan 'killall' 'background processes' 'running' 'stopped' 'Stops background apps now. They start again as you use the TV.'
            }
            $label = switch ($Name) { 'speed-safe' { 'Speed (safe)' } 'speed-max' { 'Speed (max)' } 'privacy' { 'Privacy' } 'full' { 'Full clean' } default { $Name } }
            Invoke-Plan "Preset: $label" $p.Description | Out-Null
        }
        default { Fail "Unknown preset action: $Action (use list or apply <name>)" }
    }
}

function Show-Status {
    Require-Device
    Invoke-Adb @('shell', 'getprop')
    $props = @{}
    foreach ($line in ($script:AdbOut -split "`n")) {
        $trimmed = $line.Trim()
        if ($trimmed -match '^\[([^\]]+)\]: \[(.*)\]$') {
            $props[$Matches[1]] = $Matches[2].Trim()
        }
    }

    $model = Get-Prop $props 'ro.product.model'
    $product = Get-Prop $props 'ro.build.product'
    if (-not $product) { $product = Get-Prop $props 'ro.product.device' }
    $manufacturer = Get-Prop $props 'ro.product.manufacturer'
    if (-not $manufacturer) { $manufacturer = Get-Prop $props 'ro.product.brand' }
    $android = Get-Prop $props 'ro.build.version.release'
    $sdk = Get-Prop $props 'ro.build.version.sdk'
    $build = Get-Prop $props 'ro.build.version.incremental'
    $fireos = Get-Prop $props 'ro.build.version.name'
    if (-not $fireos) { $fireos = Get-Prop $props 'ro.build.version.fireos' }
    $abi = Get-Prop $props 'ro.product.cpu.abi'
    $marketing = Get-Prop $props 'ro.product.vendor.model'

    Info "FireReplace $($script:Version) - device status"
    Info ''
    Info 'Device'
    Info "  Serial:      $($script:Serial)"
    Info "  Model:       $(if ($model) { $model } else { 'unknown' })"
    if ($marketing) { Info "  Name:        $marketing" }
    Info "  Product:     $(if ($product) { $product } else { 'unknown' })"
    Info "  Maker:       $(if ($manufacturer) { $manufacturer } else { 'unknown' })"
    Info "  Android:     $(if ($android) { $android } else { 'unknown' }) (SDK $(if ($sdk) { $sdk } else { 'unknown' }))"
    Info "  Build:       $(if ($build) { $build } else { 'unknown' })"
    Info "  Fire OS:     $(if ($fireos) { $fireos } else { 'unknown' })"
    Info "  CPU ABI:     $(if ($abi) { $abi } else { 'unknown' })"
    Info ''

    Info 'Settings'
    foreach ($group in $script:AllGroups) {
        Info "  [$group]"
        foreach ($setting in $script:SettingGroups[$group]) {
            $current = Get-Setting -Scope $setting.Scope -Key $setting.Key
            if ($current -eq $setting.Applied) { $state = 'applied' } else { $state = 'default/other' }
            $shown = if ($current) { $current } else { 'not set' }
            Info "    $($setting.Name): $shown ($state)"
        }
    }
    Info ''

    $installed = Get-Installed
    $disabled = Get-Disabled
    $present = 0
    $off = 0
    foreach ($pkg in $script:VerifiedDebloat) {
        if ($installed -contains $pkg) {
            $present++
            if ($disabled -contains $pkg) { $off++ }
        }
    }
    Info 'Speed'
    Info "  Running processes: $(Get-ProcessCount)"
    $memTotal = Get-MemKb 'MemTotal'
    $memAvail = Get-MemKb 'MemAvailable'
    if (-not $memAvail) { $memAvail = Get-MemKb 'MemFree' }
    if ($memTotal -and $memAvail) {
        Info "  Memory available: $([int]($memAvail / 1024)) MB of $([int]($memTotal / 1024)) MB"
    }
    Info ''
    Info 'Debloat'
    Info "  $off of $present verified packages disabled"
    Info "  Installed packages: $($installed.Count)"
    Info "  Disabled packages:  $($disabled.Count)"
    Info ''

    Info 'Launcher'
    if ($installed -contains $script:ProjPkg) {
        if ($installed -contains $script:HofPkg) {
            $acc = Get-Setting -Scope 'secure' -Key 'enabled_accessibility_services'
            if (":$acc:" -like "*:$($script:HofAccessibility):*") {
                Info '  Projectivy installed, Home on Fire active (Home button redirected)'
            } else {
                Info '  Projectivy installed, Home on Fire installed but accessibility service off'
            }
        } else {
            Info '  Projectivy installed'
        }
    } elseif ($installed -contains $script:HofPkg) {
        Info '  Home on Fire installed, Projectivy not installed'
    } else {
        Info '  Stock Fire TV launcher'
    }
    Info ''

    $backups = 0
    if (Test-Path -LiteralPath $script:BackupDir -PathType Container) {
        $backups = @(Get-ChildItem -LiteralPath $script:BackupDir -Directory -ErrorAction SilentlyContinue).Count
    }
    if ($backups -eq 0) {
        Warn 'No backup yet. Run: .\firereplace.ps1 backup create'
    } else {
        Info "Backups: $backups"
    }
}

function Invoke-Debloat {
    param([string]$Action = 'list', [string[]]$Names = @())
    if (-not $Action) { $Action = 'list' }
    Require-Device
    $installed = Get-Installed
    $disabled = Get-Disabled

    switch ($Action) {
        'list' {
            Info 'Verified debloat packages (safe)'
            foreach ($pkg in $script:VerifiedDebloat) {
                $state = Get-PackageState -Package $pkg -Installed $installed -Disabled $disabled
                Info ("  {0,-42} {1}" -f $pkg, $state)
            }
            Info ''
            Info 'Extra safe packages (no feature is lost)'
            foreach ($entry in $script:ExtraSafe) {
                $state = Get-PackageState -Package $entry.Package -Installed $installed -Disabled $disabled
                Info ("  {0,-42} {1,-13} {2}" -f $entry.Package, $state, $entry.Note)
            }
            Info ''
            Info 'Optional packages (each one turns off a feature)'
            foreach ($entry in $script:OptionalPackages) {
                $state = Get-PackageState -Package $entry.Package -Installed $installed -Disabled $disabled
                Info ("  {0,-42} {1,-13} turns off: {2}" -f $entry.Package, $state, $entry.Note)
            }
            Info ''
            Info 'Protected (never disabled by FireReplace)'
            foreach ($pkg in @($script:CoreProtected) + @($script:FireOsProtected)) {
                $state = Get-PackageState -Package $pkg -Installed $installed -Disabled $disabled
                Info ("  {0,-42} {1}  PROTECTED" -f $pkg, $state)
            }
        }
        'disable' {
            Reset-Plan
            if ($Names.Count -gt 0) {
                foreach ($pkg in $Names) {
                    if (Test-Guarded $pkg) {
                        Warn "Refused: $pkg is a protected package."
                    } elseif ($installed -notcontains $pkg) {
                        Warn "Skipped: $pkg is not installed on this TV."
                    } elseif ($disabled -contains $pkg) {
                        Info "Already disabled: $pkg"
                    } else {
                        Add-Plan 'disable' $pkg 'enabled' 'disabled' 'Disabled for user 0. Stays installed and can be re-enabled.'
                    }
                }
            } else {
                foreach ($pkg in $script:VerifiedDebloat) {
                    if (($installed -contains $pkg) -and ($disabled -notcontains $pkg)) {
                        Add-Plan 'disable' $pkg 'enabled' 'disabled' 'Disabled for user 0. Stays installed and can be re-enabled.'
                    }
                }
            }
            Invoke-Plan 'Disable packages' 'Each package is disabled for user 0 with pm disable-user. Nothing is uninstalled.' | Out-Null
        }
        'enable' {
            Reset-Plan
            if ($Names.Count -gt 0) {
                foreach ($pkg in $Names) {
                    if (Test-Guarded $pkg) {
                        Warn "Refused: $pkg is a protected package."
                    } elseif ($installed -notcontains $pkg) {
                        Warn "Skipped: $pkg is not installed on this TV."
                    } elseif ($disabled -notcontains $pkg) {
                        Info "Already enabled: $pkg"
                    } else {
                        Add-Plan 'enable' $pkg 'disabled' 'enabled' 'Re-enabled with pm enable.'
                    }
                }
            } else {
                foreach ($pkg in $script:VerifiedDebloat) {
                    if ($disabled -contains $pkg) {
                        Add-Plan 'enable' $pkg 'disabled' 'enabled' 'Re-enabled with pm enable.'
                    }
                }
            }
            Invoke-Plan 'Enable packages' 'Each package is re-enabled with pm enable.' | Out-Null
        }
        'extra' {
            Reset-Plan
            foreach ($entry in $script:ExtraSafe) {
                $pkg = $entry.Package
                if (($installed -contains $pkg) -and ($disabled -notcontains $pkg) -and (-not (Test-Guarded $pkg))) {
                    Add-Plan 'disable' $pkg 'enabled' 'disabled' $entry.Note
                }
            }
            Invoke-Plan 'Disable extra safe packages' 'These packages have no feature you use. Each package stays installed and can be re-enabled.' | Out-Null
        }
        'optional' {
            Reset-Plan
            foreach ($entry in $script:OptionalPackages) {
                $pkg = $entry.Package
                if (($installed -contains $pkg) -and ($disabled -notcontains $pkg) -and (-not (Test-Guarded $pkg))) {
                    Add-Plan 'disable' $pkg 'enabled' 'disabled' "Turns off: $($entry.Note)"
                }
            }
            Invoke-Plan 'Disable optional packages' 'Each of these turns off a feature (browser, Alexa, Kids, Live TV or updates). You can enable them again at any time.' | Out-Null
        }
        'all-safe' {
            Reset-Plan
            foreach ($tier in @('verified', 'extra')) {
                foreach ($entry in (Get-TierEntries $tier)) {
                    $pkg = $entry.Package
                    if (($installed -contains $pkg) -and ($disabled -notcontains $pkg) -and (-not (Test-Guarded $pkg))) {
                        Add-Plan 'disable' $pkg 'enabled' 'disabled' $entry.Note
                    }
                }
            }
            Invoke-Plan 'Disable all safe packages' 'Verified and extra safe packages. Each package stays installed and can be re-enabled.' | Out-Null
        }
        'enable-all' {
            Reset-Plan
            foreach ($tier in @('verified', 'extra', 'optional')) {
                foreach ($entry in (Get-TierEntries $tier)) {
                    $pkg = $entry.Package
                    if ($disabled -contains $pkg) {
                        Add-Plan 'enable' $pkg 'disabled' 'enabled' 'Re-enabled with pm enable.'
                    }
                }
            }
            Invoke-Plan 'Enable all disabled packages' 'Re-enables every disabled package in the FireReplace lists.' | Out-Null
        }
        default { Fail "Unknown debloat action: $Action (use list, disable, enable, extra, optional, all-safe or enable-all)" }
    }
}

function Show-Packages {
    param([string]$Filter = 'all', [string]$Search = '')
    if (-not $Filter) { $Filter = 'all' }
    Require-Device
    if (@('all', 'enabled', 'disabled', 'protected') -notcontains $Filter) {
        Fail "Unknown filter: $Filter (use all, enabled, disabled or protected)"
    }
    $installed = Get-Installed
    $disabled = Get-Disabled
    $guards = @($script:CoreProtected) + @($script:FireOsProtected)
    $shown = 0
    $total = $installed.Count

    foreach ($pkg in $installed) {
        if ($Search -and ($pkg -notlike "*$Search*")) { continue }
        $state = Get-PackageState -Package $pkg -Installed $installed -Disabled $disabled
        switch ($Filter) {
            'enabled' { if ($state -ne 'enabled') { continue } }
            'disabled' { if ($state -ne 'disabled') { continue } }
            'protected' { if ($guards -notcontains $pkg) { continue } }
        }
        $shown++
        if (Test-Guarded $pkg) {
            Info ("  {0,-46} {1,-10} PROTECTED" -f $pkg, $state)
        } else {
            Info ("  {0,-46} {1}" -f $pkg, $state)
        }
    }
    Info "$shown shown of $total installed"
}

function Disable-One {
    param([string]$Package)
    if (-not $Package) { Fail 'Usage: .\firereplace.ps1 disable <package>' }
    Require-Device
    if (Test-Guarded $Package) { Fail "Refused: $Package is on FireReplace's protected list and will not be disabled." }
    $installed = Get-Installed
    if ($installed -notcontains $Package) { Fail "$Package is not installed on this TV." }
    $disabled = Get-Disabled
    if ($disabled -contains $Package) { Info "$Package is already disabled."; return }
    Reset-Plan
    Add-Plan 'disable' $Package 'enabled' 'disabled' 'Disabled for user 0. Stays installed and can be re-enabled.'
    Invoke-Plan 'Disable package' 'The package is disabled for user 0 with pm disable-user.' | Out-Null
}

function Enable-One {
    param([string]$Package)
    if (-not $Package) { Fail 'Usage: .\firereplace.ps1 enable <package>' }
    Require-Device
    $installed = Get-Installed
    if ($installed -notcontains $Package) { Fail "$Package is not installed on this TV." }
    $disabled = Get-Disabled
    if ($disabled -notcontains $Package) { Info "$Package is already enabled."; return }
    Reset-Plan
    Add-Plan 'enable' $Package 'disabled' 'enabled' 'Re-enabled with pm enable.'
    Invoke-Plan 'Enable package' 'The package is re-enabled with pm enable.' | Out-Null
}

function Install-Apk {
    param([string]$File)
    if (-not $File) { Fail 'Usage: .\firereplace.ps1 install <apk-file>' }
    Require-Device
    if (-not (Test-Path -LiteralPath $File -PathType Leaf)) { Fail "APK file not found: $File" }
    if ($File -notmatch '\.apk$') { Fail "Not an .apk file: $File" }
    $full = (Resolve-Path -LiteralPath $File).Path
    Reset-Plan
    Add-Plan 'install' $full 'not installed or update' 'installed' 'Installed with adb install -r.'
    Invoke-Plan 'Install APK' 'The APK file is installed or updated in place.' | Out-Null
}

function Invoke-Launcher {
    param([string]$Action = 'status', [string]$PickId = '')
    if (-not $Action) { $Action = 'status' }
    if ($Action -eq 'list') {
        Show-LauncherCatalog
        return
    }
    if ($Action -eq 'pick') {
        Invoke-LauncherPick -Id $PickId
        return
    }
    Require-Device
    $dir = Get-ApkDir
    $installed = Get-Installed
    $disabled = Get-Disabled
    $acc = Get-Setting -Scope 'secure' -Key 'enabled_accessibility_services'
    $accEnabled = Get-Setting -Scope 'secure' -Key 'accessibility_enabled'

    switch ($Action) {
        'status' {
            Info 'Launcher apps'
            foreach ($pkg in @($script:HofPkg, $script:ProjPkg)) {
                $state = Get-PackageState -Package $pkg -Installed $installed -Disabled $disabled
                Info "  $pkg`: $state"
            }
            Info ''
            Info 'APK files'
            if ($dir) {
                $apkHof = Find-Apk -Dir $dir -Pattern $script:HofApkGlob
                $apkProj = Find-Apk -Dir $dir -Pattern $script:ProjApkGlob
                if ($apkHof) { $hofName = Split-Path -Leaf $apkHof } else { $hofName = "missing (expected $($script:HofApkGlob))" }
                if ($apkProj) { $projName = Split-Path -Leaf $apkProj } else { $projName = "missing (expected $($script:ProjApkGlob))" }
                Info "  Home on Fire:        $hofName"
                Info "  Projectivy Launcher: $projName"
                Info "  Folder: $dir"
            } else {
                Info '  No apks folder found. Create an apks folder next to this script.'
            }
            Info ''
            Info 'Accessibility'
            if ($acc) { Info "  Enabled services: $acc" } else { Info '  Enabled services: none' }
            if (":$acc:" -like "*:$($script:HofAccessibility):*") { Ok 'Home on Fire accessibility service' } else { Warn 'Home on Fire accessibility service not enabled' }
            if (":$acc:" -like "*:$($script:ProjAccessibility):*") { Ok 'Projectivy accessibility service' } else { Warn 'Projectivy accessibility service not enabled' }
            if ($accEnabled) { Info "  Master switch: $accEnabled" } else { Info '  Master switch: not set' }
            Info ''
            Info 'Notification access'
            $listeners = Get-Setting -Scope 'secure' -Key 'enabled_notification_listeners'
            if (":$listeners:" -like "*:$($script:ProjNotification):*") {
                Ok 'Projectivy notification listener enabled'
            } else {
                Info '  Projectivy notification listener not enabled'
            }
        }
        'setup' {
            Reset-Plan
            $apkHof = Ensure-LauncherApk -Id 'homeonfire'
            $apkProj = Ensure-LauncherApk -Id 'projectivy'
            if ($apkHof) {
                if ($installed -contains $script:HofPkg) {
                    Add-Plan 'install' $apkHof 'installed (will be updated)' 'installed' "Package $($script:HofPkg)."
                } else {
                    Add-Plan 'install' $apkHof 'not installed' 'installed' "Package $($script:HofPkg)."
                }
            } else {
                Warn "No APK for Home on Fire ($($script:HofApkGlob)). The install step is skipped."
            }
            if ($apkProj) {
                if ($installed -contains $script:ProjPkg) {
                    Add-Plan 'install' $apkProj 'installed (will be updated)' 'installed' "Package $($script:ProjPkg)."
                } else {
                    Add-Plan 'install' $apkProj 'not installed' 'installed' "Package $($script:ProjPkg)."
                }
            } else {
                Warn "No APK for Projectivy Launcher ($($script:ProjApkGlob)). The install step is skipped."
            }
            Add-Plan 'grant' $script:HofPkg 'not granted' $script:HofPermission 'Home on Fire needs this to redirect the Home button.'

            $currentRaw = $acc
            $proposed = $currentRaw
            $added = $false
            foreach ($comp in @($script:HofAccessibility, $script:ProjAccessibility)) {
                if (":$proposed:" -like "*:$comp`:*") { continue }
                if ($proposed) { $proposed = "$proposed`:$comp" } else { $proposed = $comp }
                $added = $true
            }
            if ($added) {
                if ($currentRaw) { $shownCurrent = $currentRaw } else { $shownCurrent = 'none' }
                Add-Plan 'accessibility' 'secure enabled_accessibility_services' $shownCurrent $proposed 'Existing services are kept. Only missing ones are added.'
            }
            if ($accEnabled -ne '1') {
                if ($accEnabled) { $shownAcc = $accEnabled } else { $shownAcc = 'not set' }
                Add-Plan 'setting' 'secure accessibility_enabled' $shownAcc '1' 'Accessibility only runs when this switch is on.'
            }
            Invoke-Plan 'Launcher setup' 'Installs the launcher APKs, grants WRITE_SECURE_SETTINGS and adds the accessibility services.' | Out-Null
        }
        'notify' {
            Reset-Plan
            $listeners = Get-Setting -Scope 'secure' -Key 'enabled_notification_listeners'
            if (":$listeners:" -like "*:$($script:ProjNotification):*") {
                Info 'Notification access is already enabled for Projectivy Launcher.'
                return
            }
            Add-Plan 'notify' $script:ProjNotification 'not enabled' 'enabled' 'Lets Projectivy read notifications. Only enable this if you want that.'
            Invoke-Plan 'Enable notification access' 'Some Fire OS builds refuse this command. If so, enable it by hand on the TV.' | Out-Null
        }
        default { Fail "Unknown launcher action: $Action (use list, pick, status, setup or notify)" }
    }
}

# Downloads (when missing) and sets up one launcher from the catalog:
# the launcher APK, Home on Fire, the permission, and the accessibility services.
function Invoke-LauncherPick {
    param([string]$Id)
    if (-not $Id) { Fail 'Usage: .\firereplace.ps1 launcher pick <id>   (see: .\firereplace.ps1 launcher list)' }
    $entry = Get-CatalogEntry -Id $Id
    if (-not $entry -or $Id -eq 'homeonfire') { Fail "Unknown launcher: $Id (see: .\firereplace.ps1 launcher list)" }
    Require-Device

    $apk = Ensure-LauncherApk -Id $Id
    if (-not $apk) { Fail "Could not get the APK for $($entry.Name)." }
    $hof = Ensure-LauncherApk -Id 'homeonfire'
    $installed = Get-Installed
    $disabled = Get-Disabled
    $acc = Get-Setting -Scope 'secure' -Key 'enabled_accessibility_services'
    $accEnabled = Get-Setting -Scope 'secure' -Key 'accessibility_enabled'

    Reset-Plan
    if ($installed -contains $entry.Package) {
        Add-Plan 'install' $apk 'installed (will be updated)' 'installed' "Package $($entry.Package)."
    } else {
        Add-Plan 'install' $apk 'not installed' 'installed' "Package $($entry.Package)."
    }

    if ($hof) {
        if ($installed -contains $script:HofPkg) {
            Add-Plan 'install' $hof 'installed (will be updated)' 'installed' "Package $($script:HofPkg)."
        } else {
            Add-Plan 'install' $hof 'not installed' 'installed' "Package $($script:HofPkg)."
        }
        Add-Plan 'grant' $script:HofPkg 'not granted' $script:HofPermission 'Home on Fire needs this to redirect the Home button.'
    } else {
        Warn 'Home on Fire could not be downloaded. The Home button redirect is skipped.'
    }

    # Additive accessibility merge: keep every existing service and add the missing ones.
    $currentRaw = $acc
    $proposed = $currentRaw
    $added = $false
    foreach ($comp in @($script:HofAccessibility, [string]$entry.Accessibility)) {
        if (-not $comp) { continue }
        if (":$proposed:" -like "*:$comp`:*") { continue }
        if ($proposed) { $proposed = "$proposed`:$comp" } else { $proposed = $comp }
        $added = $true
    }
    if ($added) {
        if ($currentRaw) { $shownCurrent = $currentRaw } else { $shownCurrent = 'none' }
        Add-Plan 'accessibility' 'secure enabled_accessibility_services' $shownCurrent $proposed 'Existing services are kept. Only missing ones are added.'
    }
    if ($accEnabled -ne '1') {
        if ($accEnabled) { $shownAcc = $accEnabled } else { $shownAcc = 'not set' }
        Add-Plan 'setting' 'secure accessibility_enabled' $shownAcc '1' 'Accessibility only runs when this switch is on.'
    }

    $serviceNote = ''
    if ($entry.Accessibility) { $serviceNote = " and $($entry.Name)'s own accessibility service" }
    Invoke-Plan "Set up $($entry.Name)" "Installs $($entry.Name) and Home on Fire, grants the Home button permission and adds the accessibility services$serviceNote." | Out-Null
    if ($script:PlanFailed -eq 0 -and -not $script:DryRun -and $script:Config['dry_run'] -ne '1') {
        Info ''
        Info "Next on the TV: open $($entry.Name) once, then set Home on Fire to open it when the Home button is pressed."
    }
}

function Invoke-DownloadAdb {
    if (Find-Adb) {
        Info "adb is already available: $($script:AdbBin)"
        return
    }
    Info 'Downloading Android Platform Tools ...'
    Download-Adb
    if (Find-Adb) {
        Ok "adb installed: $($script:AdbBin)"
        return
    }
    Fail 'adb could not be downloaded. Download Platform Tools from Google and put them in a platform-tools folder next to this script.'
}

function Invoke-Settings {
    param([string]$Action = 'list', [string]$Group = '')
    if (-not $Action) { $Action = 'list' }
    Require-Device

    switch ($Action) {
        'list' {
            $groups = $script:AllGroups
            if ($Group) { $groups = @($Group) }
            foreach ($name in $groups) {
                if (-not $script:SettingGroups.Contains($name)) {
                    Fail "Unknown group: $name (use animations, privacy, speed, dns, screensaver or usage-marketing)"
                }
                Info "[$name]"
                foreach ($setting in $script:SettingGroups[$name]) {
                    $current = Get-Setting -Scope $setting.Scope -Key $setting.Key
                    if ($current -eq $setting.Applied) { $state = 'applied' } else { $state = 'default/other' }
                    $shown = if ($current) { $current } else { 'not set' }
                    $revertShown = if ($setting.Default -eq 'DELETE') { '(delete)' } else { $setting.Default }
                    Info ("  {0,-32} {1,-10} now={2,-12} apply={3} revert={4} ({5})" -f $setting.Name, $state, $shown, $setting.Applied, $revertShown, $setting.Confidence)
                }
            }
        }
        'apply' {
            if (-not $Group) { Fail 'Usage: .\firereplace.ps1 settings apply <group>' }
            if (-not $script:SettingGroups.Contains($Group)) {
                Fail "Unknown group: $Group (use animations, privacy, speed, dns, screensaver or usage-marketing)"
            }
            Reset-Plan
            foreach ($setting in $script:SettingGroups[$Group]) {
                $target = $setting.Applied
                $current = Get-Setting -Scope $setting.Scope -Key $setting.Key
                if ($current -eq $target) { continue }
                $note = ''
                if ($setting.Confidence -eq 'experimental') { $note = 'Experimental setting. Not confirmed on the reference device.' }
                $shown = if ($current) { $current } else { 'not set' }
                Add-Plan 'setting' "$($setting.Scope) $($setting.Key)" $shown $target $note
            }
            Invoke-Plan "Apply: $Group" 'Writes the applied value of every setting in the group.' | Out-Null
        }
        'revert' {
            if (-not $Group) { Fail 'Usage: .\firereplace.ps1 settings revert <group>' }
            if (-not $script:SettingGroups.Contains($Group)) {
                Fail "Unknown group: $Group (use animations, privacy, speed, dns, screensaver or usage-marketing)"
            }
            Reset-Plan
            foreach ($setting in $script:SettingGroups[$Group]) {
                $target = $setting.Default
                $current = Get-Setting -Scope $setting.Scope -Key $setting.Key
                $shown = if ($current) { $current } else { 'not set' }
                if ($target -eq 'DELETE') {
                    if (-not $current) { continue }
                    Add-Plan 'setting_delete' "$($setting.Scope) $($setting.Key)" $shown '(removed)' 'Deletes the key. Fire OS uses its own default again.'
                    continue
                }
                if ($current -eq $target) { continue }
                Add-Plan 'setting' "$($setting.Scope) $($setting.Key)" $shown $target ''
            }
            Invoke-Plan "Revert: $Group" 'Returns every setting in the group to its Fire OS default.' | Out-Null
        }
        default { Fail "Unknown settings action: $Action (use list, apply or revert)" }
    }
}

function Invoke-Backup {
    param([string]$Action = 'list', [string]$Name = '')
    if (-not $Action) { $Action = 'list' }

    switch ($Action) {
        'create' {
            Require-Device
            $id = Get-Date -Format 'yyyy-MM-dd_HHmmss'
            $dir = Join-Path $script:BackupDir $id
            try {
                New-Item -ItemType Directory -Path $dir -Force | Out-Null
            } catch {
                Fail "Could not create $dir"
            }

            Invoke-Adb @('shell', 'getprop')
            $props = @{}
            foreach ($line in ($script:AdbOut -split "`n")) {
                $trimmed = $line.Trim()
                if ($trimmed -match '^\[([^\]]+)\]: \[(.*)\]$') { $props[$Matches[1]] = $Matches[2].Trim() }
            }
            $deviceLines = @(
                "serial=$($script:Serial)",
                "created=$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
                "model=$(Get-Prop $props 'ro.product.model')",
                "android=$(Get-Prop $props 'ro.build.version.release')",
                "fireos=$(Get-Prop $props 'ro.build.version.name')",
                "build=$(Get-Prop $props 'ro.build.version.incremental')"
            )
            [System.IO.File]::WriteAllLines((Join-Path $dir 'device.conf'), [string[]]$deviceLines)

            $settingLines = @()
            foreach ($group in $script:AllGroups) {
                foreach ($setting in $script:SettingGroups[$group]) {
                    $value = Get-Setting -Scope $setting.Scope -Key $setting.Key
                    if ($value) { $settingLines += "$($setting.Scope) $($setting.Key) $value" }
                }
            }
            [System.IO.File]::WriteAllLines((Join-Path $dir 'settings.conf'), [string[]]$settingLines)

            $installed = Get-Installed
            $disabled = Get-Disabled
            $packageLines = @()
            $catalogPkgs = @($script:VerifiedDebloat) + @(Get-TierList $script:ExtraSafe) + @(Get-TierList $script:OptionalPackages)
            foreach ($pkg in $catalogPkgs + @($script:CoreProtected) + @($script:FireOsProtected)) {
                $state = Get-PackageState -Package $pkg -Installed $installed -Disabled $disabled
                if ($state -eq 'disabled') { $packageLines += "$pkg disabled" }
                elseif ($state -eq 'enabled') { $packageLines += "$pkg enabled" }
            }
            [System.IO.File]::WriteAllLines((Join-Path $dir 'packages.conf'), [string[]]$packageLines)

            Ok "Backup saved to $dir"
            Info "Saved $($settingLines.Count) setting(s) and $($packageLines.Count) package state(s)."
        }
        'list' {
            $dirs = @()
            if (Test-Path -LiteralPath $script:BackupDir -PathType Container) {
                $dirs = @(Get-ChildItem -LiteralPath $script:BackupDir -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
            }
            if ($dirs.Count -eq 0) { Info 'No backups yet.'; return }
            foreach ($d in $dirs) {
                $model = ''
                $deviceFile = Join-Path $d.FullName 'device.conf'
                if (Test-Path -LiteralPath $deviceFile) {
                    foreach ($line in (Get-Content -LiteralPath $deviceFile)) {
                        if ($line -match '^model=(.*)$') { $model = $Matches[1] }
                    }
                }
                if (-not $model) { $model = 'unknown device' }
                $settingsCount = 0
                $packagesCount = 0
                $settingsFile = Join-Path $d.FullName 'settings.conf'
                $packagesFile = Join-Path $d.FullName 'packages.conf'
                if (Test-Path -LiteralPath $settingsFile) { $settingsCount = @(Get-Content -LiteralPath $settingsFile | Where-Object { $_ }).Count }
                if (Test-Path -LiteralPath $packagesFile) { $packagesCount = @(Get-Content -LiteralPath $packagesFile | Where-Object { $_ }).Count }
                Info "  $($d.Name)  $model  $settingsCount settings, $packagesCount packages"
            }
        }
        'restore' {
            Require-Device
            if (-not (Test-Path -LiteralPath $script:BackupDir -PathType Container)) { Fail "No backups found in $($script:BackupDir)" }
            if (-not $Name) {
                $newest = Get-ChildItem -LiteralPath $script:BackupDir -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
                if (-not $newest) { Fail "No backups found in $($script:BackupDir)" }
                $Name = $newest.Name
            }
            $dir = Join-Path $script:BackupDir $Name
            if (-not (Test-Path -LiteralPath $dir -PathType Container)) { Fail "Backup not found: $Name" }

            Reset-Plan
            $installed = Get-Installed
            $disabled = Get-Disabled
            $settingsFile = Join-Path $dir 'settings.conf'
            if (Test-Path -LiteralPath $settingsFile) {
                foreach ($line in (Get-Content -LiteralPath $settingsFile)) {
                    if ($line -notmatch '^(\S+) (\S+) (.+)$') { continue }
                    $scope = $Matches[1]; $key = $Matches[2]; $value = $Matches[3]
                    $current = Get-Setting -Scope $scope -Key $key
                    if ($current -eq $value) { continue }
                    $shown = if ($current) { $current } else { 'not set' }
                    Add-Plan 'setting' "$scope $key" $shown $value "Restored from backup $Name."
                }
            }
            $packagesFile = Join-Path $dir 'packages.conf'
            if (Test-Path -LiteralPath $packagesFile) {
                foreach ($line in (Get-Content -LiteralPath $packagesFile)) {
                    if ($line -notmatch '^(\S+) (\S+)$') { continue }
                    $pkg = $Matches[1]; $state = $Matches[2]
                    $current = Get-PackageState -Package $pkg -Installed $installed -Disabled $disabled
                    if ($state -eq 'enabled' -and $current -eq 'disabled') {
                        Add-Plan 'enable' $pkg 'disabled' 'enabled' "Restored from backup $Name."
                    } elseif ($state -eq 'disabled' -and $current -eq 'enabled') {
                        if (Test-Guarded $pkg) {
                            Warn "Skipped protected package $pkg from the backup."
                        } else {
                            Add-Plan 'disable' $pkg 'enabled' 'disabled' "Restored from backup $Name."
                        }
                    }
                }
            }
            Invoke-Plan "Restore backup $Name" 'Returns the settings and package states recorded in the backup.' | Out-Null
        }
        default { Fail "Unknown backup action: $Action (use create, list or restore)" }
    }
}

function Invoke-Reboot {
    Require-Device
    Reset-Plan
    Add-Plan 'reboot' $script:Serial 'running' 'rebooting' 'The TV restarts immediately.'
    Invoke-Plan 'Reboot the Fire TV' 'The TV restarts and FireReplace disconnects.' | Out-Null
    if ($script:PlanFailed -eq 0 -and -not $script:DryRun -and $script:Config['dry_run'] -ne '1') {
        $script:Config['last_serial'] = ''
        Save-Config | Out-Null
    }
}

function Invoke-Config {
    param([string]$Action = 'show', [string]$Key = '', [string]$Value = '')
    if (-not $Action) { $Action = 'show' }
    switch ($Action) {
        'show' {
            Info "Config file: $($script:ConfigFile)"
            Info "platform_tools_dir=$($script:Config['platform_tools_dir'])"
            Info "apk_dir=$($script:Config['apk_dir'])"
            Info "dry_run=$($script:Config['dry_run'])"
            Info "port=$($script:Config['port'])"
            Info "connect_timeout=$($script:Config['connect_timeout'])"
            Info "command_timeout=$($script:Config['command_timeout'])"
            Info "last_ip=$($script:Config['last_ip'])"
            Info "last_serial=$($script:Config['last_serial'])"
            Info "refused_packages=$($script:Config['refused_packages'])"
            Info "known_ips=$($script:Config['known_ips'])"
        }
        'set' {
            if (-not $Key) { Fail 'Usage: .\firereplace.ps1 config set <key> <value>' }
            if (-not $script:Config.ContainsKey($Key)) { Fail "Unknown config key: $Key" }
            if ($Key -eq 'dry_run') {
                if ($Value -match '^(1|on|true|yes)$') { $Value = '1' }
                elseif ($Value -match '^(0|off|false|no)$') { $Value = '0' }
                else { Fail 'dry_run takes 0 or 1' }
            }
            if ($Key -eq 'port' -and $Value -notmatch '^\d+$') { Fail 'port must be a number' }
            $script:Config[$Key] = $Value
            if (-not (Save-Config)) { Abort 'Could not save the configuration.' }
            Ok "Saved $Key=$Value"
        }
        default { Fail "Unknown config action: $Action (use show or set)" }
    }
}

# ---------------------------------------------------------------------------
# Interactive menu
# ---------------------------------------------------------------------------

function Write-MenuRule {
    Write-Host ('-' * 62) -ForegroundColor Cyan
}

function Show-MenuHeader {
    $device = $script:Config['last_serial']
    if (-not $device) { $device = 'not connected' }
    if ($script:Config['dry_run'] -eq '1') { $dry = 'ON - nothing is sent to the TV' } else { $dry = 'off' }
    Write-MenuRule
    Write-Host "  FireReplace $($script:Version)" -ForegroundColor White -NoNewline
    Write-Host '  -  Fire TV over ADB' -ForegroundColor DarkGray
    Write-Host '  Device: ' -ForegroundColor DarkGray -NoNewline
    Write-Host ('{0,-26}' -f $device) -NoNewline
    Write-Host ' Dry run: ' -ForegroundColor DarkGray -NoNewline
    Write-Host $dry
    Write-MenuRule
}

function Show-MenuItem {
    param([string]$Key, [string]$Label, [string]$Description)
    Write-Host '  [' -ForegroundColor Cyan -NoNewline
    Write-Host $Key -ForegroundColor Cyan -NoNewline
    Write-Host '] ' -ForegroundColor Cyan -NoNewline
    Write-Host ('{0,-20}' -f $Label) -ForegroundColor White -NoNewline
    Write-Host " $Description" -ForegroundColor DarkGray
}

function Read-MenuChoice {
    Write-Host ''
    Write-Host 'Select: ' -ForegroundColor White -NoNewline
    try { return (Read-Host).Trim() } catch { return '' }
}

function Wait-MenuPause {
    Write-Host ''
    Write-Host 'press Enter to go back' -ForegroundColor DarkGray
    try { Read-Host | Out-Null } catch { }
}

function Invoke-MenuAction {
    param([scriptblock]$Action)
    try {
        & $Action
    } catch [FireReplaceAbort] {
        # The action already printed the reason. Stay in the menu.
    } catch {
        Err $_.Exception.Message
    }
    Read-Config
    $script:PlanFailed = 0
}

function Read-InputLine {
    param([string]$Prompt)
    Write-Host ''
    Write-Host "  $Prompt" -ForegroundColor White -NoNewline
    try { return (Read-Host).Trim() } catch { return '' }
}

function Show-ConnectionMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Connection' -ForegroundColor White
        Write-Host ''
        Show-MenuItem '1' 'Connect' 'Connect to a Fire TV by IP address'
        Show-MenuItem '2' 'Disconnect' 'Disconnect from the current Fire TV'
        Show-MenuItem '3' 'Devices' 'List ADB devices'
        Show-MenuItem '4' 'Setup check' 'Check adb, the device and the APK files'
        Show-MenuItem '5' 'Download adb' 'Download Android Platform Tools for this computer'
        Show-MenuItem '6' 'Saved TVs' 'Connect to a Fire TV IP you used before'
        Show-MenuItem '0' 'Back' 'Return to the main menu'
        $choice = Read-MenuChoice
        switch ($choice) {
            '1' {
                $savedIp = [string]$script:Config['last_ip']
                $prompt = if ($savedIp) { "Fire TV IP address (Enter = saved $savedIp):" } else { 'Fire TV IP address:' }
                $ip = Read-InputLine $prompt
                if ($ip) { Invoke-MenuAction { Connect-Device -Ip $ip -Port '' } }
                elseif ($savedIp) { Invoke-MenuAction { Connect-Device -Ip '' -Port '' } }
                else { Warn 'No IP address entered.' }
            }
            '2' { Invoke-MenuAction { Disconnect-Device } }
            '3' { Invoke-MenuAction { Show-Devices } }
            '4' { Invoke-MenuAction { Show-Doctor } }
            '5' { Invoke-MenuAction { Invoke-DownloadAdb } }
            '6' { Show-KnownMenu }
            '0' { return }
            default { continue }
        }
        Wait-MenuPause
    }
}

function Show-DebloatMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Debloat  -  packages are disabled for user 0, never uninstalled' -ForegroundColor White
        Write-Host ''
        Show-MenuItem '1' 'Show list' 'Verified, extra safe, optional and protected packages'
        Show-MenuItem '2' 'Disable verified' 'Disable every verified package present and enabled'
        Show-MenuItem '3' 'Disable extra safe' 'Disable extra packages that lose no feature'
        Show-MenuItem '4' 'Disable optional' 'Turn off optional apps (Alexa, Kids, Silk, Live TV...)'
        Show-MenuItem '5' 'Enable all' 'Re-enable every disabled package in the lists'
        Show-MenuItem '6' 'Disable one' 'Disable one package by name'
        Show-MenuItem '7' 'Enable one' 'Enable one package by name'
        Show-MenuItem '0' 'Back' 'Return to the main menu'
        $choice = Read-MenuChoice
        switch ($choice) {
            '1' { Invoke-MenuAction { Invoke-Debloat -Action 'list' -Names @() } }
            '2' { Invoke-MenuAction { Invoke-Debloat -Action 'disable' -Names @() } }
            '3' { Invoke-MenuAction { Invoke-Debloat -Action 'extra' -Names @() } }
            '4' { Invoke-MenuAction { Invoke-Debloat -Action 'optional' -Names @() } }
            '5' { Invoke-MenuAction { Invoke-Debloat -Action 'enable-all' -Names @() } }
            '6' {
                $pkg = Read-InputLine 'Package name:'
                if ($pkg) { Invoke-MenuAction { Disable-One -Package $pkg } } else { Warn 'No package name entered.' }
            }
            '7' {
                $pkg = Read-InputLine 'Package name:'
                if ($pkg) { Invoke-MenuAction { Enable-One -Package $pkg } } else { Warn 'No package name entered.' }
            }
            '0' { return }
            default { continue }
        }
        Wait-MenuPause
    }
}

function Show-LauncherPickerMenu {
    $launchers = @($script:LauncherCatalog | Where-Object { $_.Id -ne 'homeonfire' })
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Pick your launcher  -  the APK is downloaded, installed and set up for you' -ForegroundColor White
        Write-Host ''
        for ($i = 0; $i -lt $launchers.Count; $i++) {
            Show-MenuItem "$($i + 1)" $launchers[$i].Name $launchers[$i].Note
        }
        Show-MenuItem '0' 'Back' 'Return to the Launcher menu'
        $choice = Read-MenuChoice
        if ($choice -eq '0') { return }
        $number = 0
        if (-not [int]::TryParse($choice, [ref]$number)) { continue }
        if ($number -lt 1 -or $number -gt $launchers.Count) { continue }
        $pickId = $launchers[$number - 1].Id
        Clear-Host
        Show-MenuHeader
        Info ''
        Invoke-MenuAction { Invoke-LauncherPick -Id $pickId }
        Wait-MenuPause
    }
}

function Show-LauncherMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Launcher  -  replace the Fire TV home screen' -ForegroundColor White
        Write-Host ''
        Show-MenuItem '1' 'Pick your launcher' 'Choose from known launchers. Download and setup is automatic'
        Show-MenuItem '2' 'Show status' 'Apps, APK files, accessibility and notification access'
        Show-MenuItem '3' 'Run setup' 'Home on Fire + Projectivy Launcher (downloads if missing)'
        Show-MenuItem '4' 'Notification access' 'Allow Projectivy to read notifications'
        Show-MenuItem '0' 'Back' 'Return to the main menu'
        $choice = Read-MenuChoice
        switch ($choice) {
            '1' { Show-LauncherPickerMenu }
            '2' { Invoke-MenuAction { Invoke-Launcher -Action 'status' } }
            '3' { Invoke-MenuAction { Invoke-Launcher -Action 'setup' } }
            '4' { Invoke-MenuAction { Invoke-Launcher -Action 'notify' } }
            '0' { return }
            default { continue }
        }
        Wait-MenuPause
    }
}

function Show-TuningMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Performance and privacy' -ForegroundColor White
        Write-Host ''
        Show-MenuItem '1' 'Show settings' 'All settings with their current values'
        Show-MenuItem '2' 'Animations on' 'Set the three animation scales to 0 (verified)'
        Show-MenuItem '3' 'Animations off' 'Return the animation scales to 1'
        Show-MenuItem '4' 'Privacy on' 'Apply the verified privacy and ads settings'
        Show-MenuItem '5' 'Privacy off' 'Return the privacy settings to defaults'
        Write-Host ''
        Write-Host '  Experimental (not confirmed on the reference device)' -ForegroundColor DarkGray
        Write-Host ''
        Show-MenuItem '6' 'Screensaver off' 'Disable the system screen saver keys'
        Show-MenuItem '7' 'Screensaver on' 'Return the screen saver keys to defaults'
        Show-MenuItem '8' 'Usage off' 'Disable extra usage and marketing keys'
        Show-MenuItem '9' 'Usage on' 'Return extra usage and marketing keys to defaults'
        Show-MenuItem '10' 'Process limits on' 'Cap cached background apps and do not keep activities'
        Show-MenuItem '11' 'Process limits off' 'Delete the speed keys so Fire OS uses its defaults'
        Show-MenuItem '0' 'Back' 'Return to the main menu'
        $choice = Read-MenuChoice
        switch ($choice) {
            '1' { Invoke-MenuAction { Invoke-Settings -Action 'list' -Group '' } }
            '2' { Invoke-MenuAction { Invoke-Settings -Action 'apply' -Group 'animations' } }
            '3' { Invoke-MenuAction { Invoke-Settings -Action 'revert' -Group 'animations' } }
            '4' { Invoke-MenuAction { Invoke-Settings -Action 'apply' -Group 'privacy' } }
            '5' { Invoke-MenuAction { Invoke-Settings -Action 'revert' -Group 'privacy' } }
            '6' { Invoke-MenuAction { Invoke-Settings -Action 'apply' -Group 'screensaver' } }
            '7' { Invoke-MenuAction { Invoke-Settings -Action 'revert' -Group 'screensaver' } }
            '8' { Invoke-MenuAction { Invoke-Settings -Action 'apply' -Group 'usage-marketing' } }
            '9' { Invoke-MenuAction { Invoke-Settings -Action 'revert' -Group 'usage-marketing' } }
            '10' { Invoke-MenuAction { Invoke-Settings -Action 'apply' -Group 'speed' } }
            '11' { Invoke-MenuAction { Invoke-Settings -Action 'revert' -Group 'speed' } }
            '0' { return }
            default { continue }
        }
        Wait-MenuPause
    }
}

function Show-PackagesMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Packages' -ForegroundColor White
        Write-Host ''
        Show-MenuItem '1' 'List installed' 'All installed packages'
        Show-MenuItem '2' 'List disabled' 'Only disabled packages'
        Show-MenuItem '3' 'Search' 'Find packages by name text'
        Show-MenuItem '4' 'Install APK' 'Install an APK from the apks folder or a path'
        Show-MenuItem '5' 'Disable one' 'Disable one package by name'
        Show-MenuItem '6' 'Enable one' 'Enable one package by name'
        Show-MenuItem '0' 'Back' 'Return to the main menu'
        $choice = Read-MenuChoice
        switch ($choice) {
            '1' { Invoke-MenuAction { Show-Packages -Filter 'all' -Search '' } }
            '2' { Invoke-MenuAction { Show-Packages -Filter 'disabled' -Search '' } }
            '3' {
                $search = Read-InputLine 'Name contains:'
                Invoke-MenuAction { Show-Packages -Filter 'all' -Search $search }
            }
            '4' {
                $apkDir = Get-ApkDir
                if ($apkDir) {
                    Info ''
                    Info "  APK files in $apkDir`:"
                    foreach ($f in @(Get-ChildItem -LiteralPath $apkDir -Filter '*.apk' -File -ErrorAction SilentlyContinue)) {
                        Info "    $($f.Name)"
                    }
                } else {
                    Warn 'No apks folder found. Create an apks folder next to this script.'
                }
                $file = Read-InputLine 'APK file name or path:'
                if (-not $file) {
                    Warn 'No file entered.'
                } elseif (Test-Path -LiteralPath $file -PathType Leaf) {
                    Invoke-MenuAction { Install-Apk -File $file }
                } elseif ($apkDir -and (Test-Path -LiteralPath (Join-Path $apkDir $file) -PathType Leaf)) {
                    $full = Join-Path $apkDir $file
                    Invoke-MenuAction { Install-Apk -File $full }
                } else {
                    Warn "File not found: $file"
                }
            }
            '5' {
                $pkg = Read-InputLine 'Package name:'
                if ($pkg) { Invoke-MenuAction { Disable-One -Package $pkg } } else { Warn 'No package name entered.' }
            }
            '6' {
                $pkg = Read-InputLine 'Package name:'
                if ($pkg) { Invoke-MenuAction { Enable-One -Package $pkg } } else { Warn 'No package name entered.' }
            }
            '0' { return }
            default { continue }
        }
        Wait-MenuPause
    }
}

function Show-BackupsMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Backups  -  settings and package states saved next to this script' -ForegroundColor White
        Write-Host ''
        Show-MenuItem '1' 'Create backup' 'Save the current settings and package states'
        Show-MenuItem '2' 'List backups' 'Show saved backups, newest first'
        Show-MenuItem '3' 'Restore backup' 'Return the TV to a saved backup'
        Show-MenuItem '0' 'Back' 'Return to the main menu'
        $choice = Read-MenuChoice
        switch ($choice) {
            '1' { Invoke-MenuAction { Invoke-Backup -Action 'create' -Name '' } }
            '2' { Invoke-MenuAction { Invoke-Backup -Action 'list' -Name '' } }
            '3' {
                Info ''
                Info '  Saved backups:'
                if (Test-Path -LiteralPath $script:BackupDir -PathType Container) {
                    foreach ($d in @(Get-ChildItem -LiteralPath $script:BackupDir -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)) {
                        Info "    $($d.Name)"
                    }
                }
                $name = Read-InputLine 'Backup name (empty = newest):'
                Invoke-MenuAction { Invoke-Backup -Action 'restore' -Name $name }
            }
            '0' { return }
            default { continue }
        }
        Wait-MenuPause
    }
}

function Show-ConfigMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Settings  -  FireReplace preferences, nothing here changes the TV' -ForegroundColor White
        Write-Host ''
        Show-MenuItem '1' 'Show config' 'Show all saved preferences'
        Show-MenuItem '2' 'Platform tools' 'Set the folder that holds adb'
        Show-MenuItem '3' 'APK folder' 'Set the folder that holds the launcher APKs'
        if ($script:Config['dry_run'] -eq '1') {
            Show-MenuItem '4' 'Dry run: ON' 'Turn dry run off'
        } else {
            Show-MenuItem '4' 'Dry run: off' 'Turn dry run on'
        }
        Show-MenuItem '5' 'ADB port' 'Set the default ADB port (normally 5555)'
        Show-MenuItem '0' 'Back' 'Return to the main menu'
        $choice = Read-MenuChoice
        switch ($choice) {
            '1' { Invoke-MenuAction { Invoke-Config -Action 'show' -Key '' -Value '' } }
            '2' {
                $value = Read-InputLine 'Folder:'
                if ($value) { Invoke-MenuAction { Invoke-Config -Action 'set' -Key 'platform_tools_dir' -Value $value } } else { Warn 'Nothing entered.' }
            }
            '3' {
                $value = Read-InputLine 'Folder:'
                if ($value) { Invoke-MenuAction { Invoke-Config -Action 'set' -Key 'apk_dir' -Value $value } } else { Warn 'Nothing entered.' }
            }
            '4' {
                if ($script:Config['dry_run'] -eq '1') {
                    Invoke-MenuAction { Invoke-Config -Action 'set' -Key 'dry_run' -Value '0' }
                } else {
                    Invoke-MenuAction { Invoke-Config -Action 'set' -Key 'dry_run' -Value '1' }
                }
            }
            '5' {
                $value = Read-InputLine 'Port:'
                if ($value) { Invoke-MenuAction { Invoke-Config -Action 'set' -Key 'port' -Value $value } } else { Warn 'Nothing entered.' }
            }
            '0' { return }
            default { continue }
        }
        Wait-MenuPause
    }
}

function Show-KnownMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Saved TVs  -  the IPs FireReplace remembers' -ForegroundColor White
        Write-Host ''
        $list = @(([string]$script:Config['known_ips']) -split ',' | Where-Object { $_ })
        if ($list.Count -eq 0) {
            Info '  No saved IPs yet. Connect once and it is remembered.'
            Wait-MenuPause
            return
        }
        for ($i = 0; $i -lt $list.Count; $i++) {
            $label = 'Connect'
            if ($list[$i] -eq $script:Config['last_ip']) { $label = 'Connect (last connected)' }
            Show-MenuItem ([string]($i + 1)) $list[$i] $label
        }
        Show-MenuItem '0' 'Back' 'Return to the Connection menu'
        $choice = Read-MenuChoice
        if ($choice -eq '0') { return }
        $number = 0
        if (-not [int]::TryParse($choice, [ref]$number)) { continue }
        if ($number -lt 1 -or $number -gt $list.Count) { continue }
        $pick = $list[$number - 1]
        Clear-Host; Show-MenuHeader; Info ''
        Invoke-MenuAction { Connect-Device -Ip $pick -Port '' }
        Wait-MenuPause
    }
}

function Show-DnsMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Private DNS  -  blocks ad and tracker domains for the whole TV' -ForegroundColor White
        Write-Host ''
        Show-MenuItem '1' 'Show status' 'Current Private DNS mode and server'
        Show-MenuItem '2' 'AdGuard DNS' 'Blocks ads and trackers (dns.adguard-dns.com)'
        Show-MenuItem '3' 'AdGuard Family' 'Also blocks adult content (family.adguard-dns.com)'
        Show-MenuItem '4' 'Quad9' 'Blocks malware (dns.quad9.net)'
        Show-MenuItem '5' 'Custom host' 'Enter your own DNS-over-TLS host name'
        Show-MenuItem '6' 'Turn off' 'Use the network DNS again'
        Show-MenuItem '0' 'Back' 'Return to the Speed menu'
        $choice = Read-MenuChoice
        switch ($choice) {
            '1' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Dns -Action 'show' -HostName '' } }
            '2' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Dns -Action 'set' -HostName 'dns.adguard-dns.com' } }
            '3' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Dns -Action 'set' -HostName 'family.adguard-dns.com' } }
            '4' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Dns -Action 'set' -HostName 'dns.quad9.net' } }
            '5' {
                $hostName = Read-InputLine 'DNS-over-TLS host:'
                if ($hostName) { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Dns -Action 'set' -HostName $hostName } }
                else { Warn 'Nothing entered.' }
            }
            '6' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Dns -Action 'off' -HostName '' } }
            '0' { return }
            default { continue }
        }
        Wait-MenuPause
    }
}

function Show-SpeedMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Speed  -  fewer background apps, fewer processes' -ForegroundColor White
        Write-Host ''
        Show-MenuItem '1' 'Speed report' 'Running processes, memory and what is still enabled'
        Show-MenuItem '2' 'Max speed (safe)' 'Safe packages, animations, process limits, stop background apps'
        Show-MenuItem '3' 'Max speed + apps' 'Same, and also turn off optional apps (Alexa, Kids, Silk, Live TV)'
        Show-MenuItem '4' 'Free memory now' 'Stop background apps now (am kill-all)'
        Show-MenuItem '5' 'Pick packages' 'Open the Debloat menu to choose single packages'
        Show-MenuItem '6' 'Private DNS' 'Block ads and trackers for the whole TV (AdGuard, Quad9 or custom)'
        Show-MenuItem '7' 'Clear app caches' 'Free cached files without touching app data'
        Show-MenuItem '0' 'Back' 'Return to the main menu'
        $choice = Read-MenuChoice
        switch ($choice) {
            '1' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Speed -Action 'report' -Profile '' } }
            '2' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Speed -Action 'boost' -Profile 'safe' } }
            '3' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Speed -Action 'boost' -Profile 'max' } }
            '4' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Speed -Action 'free' -Profile '' } }
            '5' { Show-DebloatMenu }
            '6' { Show-DnsMenu }
            '7' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Cache -Action 'clear' } }
            '0' { return }
            default { continue }
        }
        Wait-MenuPause
    }
}

function Show-PresetsMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Write-Host '  Presets  -  pre-made bundles. Every change is shown first, then you confirm' -ForegroundColor White
        Write-Host ''
        for ($i = 0; $i -lt $script:PresetNames.Count; $i++) {
            $name = $script:PresetNames[$i]
            $p = Get-PresetInfo $name
            Show-MenuItem ([string]($i + 1)) $name $p.Description
        }
        Show-MenuItem '0' 'Back' 'Return to the main menu'
        $choice = Read-MenuChoice
        if ($choice -eq '0') { return }
        $number = 0
        if (-not [int]::TryParse($choice, [ref]$number)) { continue }
        if ($number -lt 1 -or $number -gt $script:PresetNames.Count) { continue }
        $pick = $script:PresetNames[$number - 1]
        Clear-Host; Show-MenuHeader; Info ''
        Invoke-MenuAction { Invoke-Preset -Action 'apply' -Name $pick }
        Wait-MenuPause
    }
}

function Show-InteractiveMenu {
    while ($true) {
        Clear-Host
        Show-MenuHeader
        Write-Host ''
        Show-MenuItem '1' 'Dashboard' 'Device, speed, settings and launcher summary'
        Show-MenuItem '2' 'Connection' 'Connect, disconnect, devices, setup check'
        Show-MenuItem '3' 'Speed' 'Speed report, max speed boost, free memory now'
        Show-MenuItem '4' 'Presets' 'Pre-made bundles: speed, privacy, full clean'
        Show-MenuItem '5' 'Debloat' 'Show, disable and enable Amazon packages'
        Show-MenuItem '6' 'Launcher' 'Pick a launcher, Home on Fire and Projectivy'
        Show-MenuItem '7' 'Performance/Privacy' 'Animations, privacy and experimental keys'
        Show-MenuItem '8' 'Packages' 'List, search, install, disable and enable'
        Show-MenuItem '9' 'Backups' 'Create, list and restore backups'
        Show-MenuItem '10' 'Settings' 'Folders, dry run and ADB port'
        Show-MenuItem '11' 'Reboot' 'Restart the Fire TV'
        Show-MenuItem '0' 'Quit' 'Leave FireReplace'
        $choice = Read-MenuChoice
        switch ($choice) {
            '1' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Show-Status }; Wait-MenuPause }
            '2' { Show-ConnectionMenu }
            '3' { Show-SpeedMenu }
            '4' { Show-PresetsMenu }
            '5' { Show-DebloatMenu }
            '6' { Show-LauncherMenu }
            '7' { Show-TuningMenu }
            '8' { Show-PackagesMenu }
            '9' { Show-BackupsMenu }
            '10' { Show-ConfigMenu }
            '11' { Clear-Host; Show-MenuHeader; Info ''; Invoke-MenuAction { Invoke-Reboot }; Wait-MenuPause }
            '0' { Info ''; Ok 'Goodbye.'; return }
            default { continue }
        }
    }
}

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------

function Invoke-Main {
    param([string[]]$RawArgs)

    $positional = @()
    $serialOption = ''
    $index = 0
    while ($index -lt $RawArgs.Count) {
        $arg = $RawArgs[$index]
        switch -Regex ($arg) {
            '^(-h|-Help|--help)$' { Show-Usage; exit 0 }
            '^--dry-run$' { $script:DryRun = $true }
            '^(-y|-Yes|--yes)$' { $script:AssumeYes = $true }
            '^(-s|-Serial|--serial)$' {
                $index++
                if ($index -ge $RawArgs.Count) { Fail '-Serial needs a value' }
                $serialOption = $RawArgs[$index]
            }
            '^(--serial=)(.+)$' { $serialOption = $Matches[2] }
            default { $positional += $arg }
        }
        $index++
    }

    Read-Config
    if ($serialOption) {
        $script:Serial = $serialOption
    } elseif ($script:Config['last_serial']) {
        $script:Serial = $script:Config['last_serial']
    }

    if ($positional.Count -eq 0) {
        $interactive = [Environment]::UserInteractive
        try { if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { $interactive = $false } } catch { }
        if ($interactive) { Show-InteractiveMenu; exit 0 }
        Show-Usage
        exit 0
    }

    $cmd = $positional[0].ToLowerInvariant()
    $rest = @()
    if ($positional.Count -gt 1) { $rest = @($positional[1..($positional.Count - 1)]) }

    switch ($cmd) {
        'help' { Show-Usage }
        { $_ -in @('menu', 'ui') } { Show-InteractiveMenu; exit 0 }
        'version' { Show-Version }
        'connect' { Connect-Device -Ip $rest[0] -Port $rest[1] }
        'disconnect' { Disconnect-Device }
        'devices' { Show-Devices }
        'doctor' { Show-Doctor }
        { $_ -in @('status', 'dashboard') } { Show-Status }
        { $_ -in @('known', 'saved') } { Show-KnownIps }
        'dns' {
            $action = if ($rest.Count -gt 0) { $rest[0] } else { 'show' }
            $hostName = if ($rest.Count -gt 1) { $rest[1] } else { '' }
            Invoke-Dns -Action $action -HostName $hostName
        }
        'cache' {
            $action = if ($rest.Count -gt 0) { $rest[0] } else { 'clear' }
            Invoke-Cache -Action $action
        }
        'preset' {
            $action = if ($rest.Count -gt 0) { $rest[0] } else { 'list' }
            $name = if ($rest.Count -gt 1) { $rest[1] } else { '' }
            Invoke-Preset -Action $action -Name $name
        }
        'speed' {
            $action = if ($rest.Count -gt 0) { $rest[0] } else { 'report' }
            $profile = if ($rest.Count -gt 1) { $rest[1] } else { 'safe' }
            Invoke-Speed -Action $action -Profile $profile
        }
        'debloat' {
            $action = if ($rest.Count -gt 0) { $rest[0] } else { 'list' }
            $names = @()
            if ($rest.Count -gt 1) { $names = @($rest[1..($rest.Count - 1)]) }
            Invoke-Debloat -Action $action -Names $names
        }
        'launcher' {
            $action = if ($rest.Count -gt 0) { $rest[0] } else { 'status' }
            $pickId = if ($rest.Count -gt 1) { $rest[1] } else { '' }
            Invoke-Launcher -Action $action -PickId $pickId
        }
        { $_ -in @('download-adb', 'get-adb') } { Invoke-DownloadAdb }
        'settings' {
            $action = if ($rest.Count -gt 0) { $rest[0] } else { 'list' }
            $group = if ($rest.Count -gt 1) { $rest[1] } else { '' }
            Invoke-Settings -Action $action -Group $group
        }
        'packages' {
            $filter = if ($rest.Count -gt 0) { $rest[0] } else { 'all' }
            $search = if ($rest.Count -gt 1) { $rest[1] } else { '' }
            Show-Packages -Filter $filter -Search $search
        }
        'disable' { Disable-One -Package $rest[0] }
        'enable' { Enable-One -Package $rest[0] }
        'install' { Install-Apk -File $rest[0] }
        'backup' {
            $action = if ($rest.Count -gt 0) { $rest[0] } else { 'list' }
            $name = if ($rest.Count -gt 1) { $rest[1] } else { '' }
            Invoke-Backup -Action $action -Name $name
        }
        'reboot' { Invoke-Reboot }
        'config' {
            $action = if ($rest.Count -gt 0) { $rest[0] } else { 'show' }
            $key = if ($rest.Count -gt 1) { $rest[1] } else { '' }
            $value = if ($rest.Count -gt 2) { $rest[2] } else { '' }
            Invoke-Config -Action $action -Key $key -Value $value
        }
        default {
            Err "Unknown command: $cmd"
            Show-Usage
            exit 1
        }
    }

    if ($script:PlanFailed -gt 0) { exit 1 }
}

try {
    Invoke-Main -RawArgs $args
} catch [FireReplaceAbort] {
    exit 1
} catch {
    Err $_.Exception.Message
    exit 1
}
