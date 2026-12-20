#!/usr/bin/env bash
# FireReplace - Fire TV customization over ADB.
# Works on macOS and Linux with bash 3.2 or newer. Windows uses firereplace.ps1.
#
# The script never bypasses Android ADB authorization and never bypasses Fire OS
# package protection. Every change is shown (current value -> new value and the exact
# adb command) and needs confirmation before it runs.

set -u

VERSION="0.2.0"
BATCH_MARKER="__FIREREPLACE__"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ---------------------------------------------------------------------------
# Catalog
# ---------------------------------------------------------------------------

VERIFIED_DEBLOAT="
com.amazon.bueller.photos
com.amazon.shoptv.firetv.client
com.android.nfc
com.amazon.perfc
com.amazon.tv.democontent.provider
com.amazon.sneakpeek
com.amazon.storm.lightning.tutorial
com.amazon.wirelessmetrics.service
com.amazon.tmm.tutorial
com.amazon.audiohome
com.amazon.tv.support
com.amazon.kso.blackbird
com.amazon.shoptv.client
com.amazon.tv.releasenotes
com.amazon.gamehub
com.amazon.perfcollection
com.amazon.bueller.music
com.amazon.media.recommendations
"

CORE_PROTECTED="
com.amazon.tv.launcher
com.amazon.airplaydaemon
com.amazon.connectivitycontroller
com.amazon.device.messaging
com.amazon.whisperlink.core.android
com.amazon.whisperjoin.middleware.np
com.amazon.firehomestarter
com.amazon.device.software.ota
com.amazon.vizzini
com.amazon.aria
com.amazon.hedwig
com.amazon.dp.logger
com.amazon.tv.settings
com.amazon.tv.settings.v2
com.amazon.tv.oobe
com.amazon.venezia
com.amazon.tv.ime
com.amazon.firebat
com.amazon.logan
com.amazon.client.metrics.api
com.amazon.metrics.api
com.amazon.wifilocker
com.amazon.tv.livetv
com.amazon.application.compatibility.enforcer
com.amazon.tv.settings.core
com.amazon.device.settings
"

FIREOS_PROTECTED="
com.amazon.ftvads.deeplinking
com.amazon.client.metrics
com.amazon.device.metrics
com.amazon.device.sync
"

# Extra packages that are safe to disable (no feature you use disappears).
# Each line: package|what it does
EXTRA_SAFE="
com.amazon.tv.acr|Automatic Content Recognition: tracks what is playing on screen
com.amazon.hybridadidservice|Advertising ID service
com.amazon.tv.easyupgrade|'Upgrade your Fire TV' promo prompts
com.amazon.systemnotices|System notice prompts
com.amazon.tv.notificationcenter|Promo notifications
com.amazon.mShop.android.shopping|Amazon Shopping app
com.amazon.advertising.identitymanagement|Advertising identity manager
com.amazon.avod.thirdpartyclient.trailer|Prime Video autoplay trailers
com.android.printspooler|Printing service (a TV has no printer)
com.android.bips|Built-in print service (a TV has no printer)
com.amazon.tv.ftvambient|Ambient mode (art and widgets when idle)
com.amazon.recess|Casual games hub
com.amazon.minitv.android.app|Amazon MiniTV (India)
com.amazon.naatyam|Amazon content stub (India)
com.amazon.mp3|Amazon Music (older package)
com.amazon.photos|Amazon Photos (older package)
com.amazon.agora.tablets.goodreads|Goodreads reading app
com.amazon.ags.app|Amazon GameCircle achievements
com.amazon.webapp|Amazon WebApp wrapper
"

# Optional packages: disabling these turns off a feature you may use.
# Each line: package|what you lose
OPTIONAL_PACKAGES="
com.amazon.cloud9|Silk browser
com.amazon.tahoe|Amazon Kids (FreeTime) profiles
com.amazon.kindle.freetime|Amazon Kids (older package)
com.amazon.dee.app|Alexa hands-free voice assistant
com.amazon.imdb.tv.android.app|Freevee (IMDb TV) app
com.amazon.contentservice|Sponsored content service
com.amazon.tv.forcedotaupdater.v2|Forced OTA updater (system updates)
"

HOF_PKG="io.github.toolicious.homeonfire"
HOF_APK_GLOB="home-on-fire*.apk"
HOF_ACCESSIBILITY="io.github.toolicious.homeonfire/.HijackService"
HOF_PERMISSION="android.permission.WRITE_SECURE_SETTINGS"

PROJ_PKG="com.spocky.projengmenu"
PROJ_APK_GLOB="Projectivy*.apk"
PROJ_ACCESSIBILITY="com.spocky.projengmenu/.services.ProjectivyAccessibilityService"
PROJ_NOTIFICATION="com.spocky.projengmenu/.services.notification.NotificationListener"

# Launcher catalog.
# Each line: id|name|package|github repo|asset name match|apk file glob|accessibility component|notification listener|description
# APKs are downloaded from the latest GitHub release of each project. Nothing is downloaded
# until the user asks for that launcher (or the APK file is missing during setup).
LAUNCHER_CATALOG="
homeonfire|Home on Fire|io.github.toolicious.homeonfire|toolicious/home-on-fire|home-on-fire|home-on-fire*.apk|io.github.toolicious.homeonfire/.HijackService||Redirects the Home button to the launcher you pick. Installed automatically with every launcher.
projectivy|Projectivy Launcher|com.spocky.projengmenu|spocky/miproja1|Projectivy|Projectivy*.apk|com.spocky.projengmenu/.services.ProjectivyAccessibilityService|com.spocky.projengmenu/.services.notification.NotificationListener|Feature-rich launcher with app rows, wallpapers and input control.
flauncher|FLauncher|me.efesser.flauncher|osrosal/flauncher|flauncher|flauncher*.apk|||Fast, minimal open-source launcher with a simple app grid.
ltvlauncher|LTvLauncher|com.leanbitlab.ltvL|leanbitlab-org/LtvLauncher|LTvLauncher|LTvLauncher*.apk|com.leanbitlab.ltvL/.LauncherAccessibilityService|com.leanbitlab.ltvL/.LauncherNotificationListenerService|Minimal launcher with widgets, Wi-Fi data use and input switching.
unitedu|UnitedU Launcher|com.uniteduone.launcher|GordonWang1878/UnitedU-launcher|unitedu|unitedu*.apk|||Clean app-only home screen with no recommendations.
plume|Plume Launcher|dev.plume|aradhyas8/Plume_Launcher|Plume|Plume*.apk|||Lightweight, ad-free launcher with resume rows.
luncher|Luncher|com.luncher.launcher|CVasilakis/luncher|luncher|luncher*.apk|||Zero-permission launcher that starts instantly.
tvlauncher|TV Launcher|com.tvlauncher|wiiguy/lightweight_androidtv_launcher|app-release|tv-launcher*.apk|||Very light launcher for low-RAM Fire TV sticks.
glassos|GlassOS|io.github.abhishekkaisar.glassos|AbhishekKaisar/glassos-tv|GlassOS|GlassOS*.apk|||Glass-styled launcher, still in beta.
"

# Setting groups. Each line: scope|key|display name|applied value|default value|confidence
SETTINGS_ANIMATIONS="
global|window_animation_scale|Window animation scale|0|1|verified
global|transition_animation_scale|Transition animation scale|0|1|verified
global|animator_duration_scale|Animator duration scale|0|1|verified
"

SETTINGS_PRIVACY="
secure|USAGE_METRICS_UPLOAD_ENABLED|Usage metrics upload|0|1|verified
secure|amz_limit_ad_tracking|Ad tracking|1|0|verified
secure|advertisingIdApp:interestBasedAds:value|Interest-based advertising|0|1|verified
"

SETTINGS_SCREENSAVER="
secure|screensaver_enabled|Screen saver enabled|0|1|experimental
secure|screensaver_activate_on_sleep|Activate on sleep|0|1|experimental
secure|screensaver_activate_on_dock|Activate on dock|0|1|experimental
"

SETTINGS_USAGE_MARKETING="
secure|pact_usage_collection_enabled|PACT usage collection|0|1|experimental
secure|usage_metrics_marketing_enabled|Marketing usage metrics|0|1|experimental
secure|settingsApp:appUsageData:value|App usage data|0|1|experimental
secure|settingsApp:deviceUsageData:value|Device usage data|0|1|experimental
"

# Speed keys. The revert value DELETE removes the key so Fire OS uses its own default.
SETTINGS_SPEED="
global|activity_manager_constants|Background app limit|max_cached_processes=2|DELETE|experimental
global|standard_background_process_limit|Background process limit|2|DELETE|experimental
global|always_finish_activities|Do not keep activities|1|0|experimental
"

SETTINGS_DNS="
global|private_dns_mode|Private DNS mode|hostname|DELETE|experimental
global|private_dns_specifier|Private DNS server|dns.adguard-dns.com|DELETE|experimental
"

ALL_GROUPS="animations privacy speed dns screensaver usage-marketing"

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

if [ -n "${APPDATA:-}" ]; then
  CONFIG_DIR="$APPDATA/FireReplace"
else
  CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/FireReplace"
fi
CONFIG_FILE="$CONFIG_DIR/settings.conf"
BACKUP_DIR="$SCRIPT_DIR/backups"

CFG_PLATFORM_TOOLS_DIR=""
CFG_APK_DIR=""
CFG_DRY_RUN="0"
CFG_PORT="5555"
CFG_CONNECT_TIMEOUT="8"
CFG_COMMAND_TIMEOUT="30"
CFG_LAST_IP=""
CFG_LAST_SERIAL=""
CFG_REFUSED=""
CFG_KNOWN_IPS=""

config_load() {
  [ -f "$CONFIG_FILE" ] || return 0
  while IFS='=' read -r key value; do
    case "$key" in
      ""|\#*) continue ;;
      platform_tools_dir) CFG_PLATFORM_TOOLS_DIR="$value" ;;
      apk_dir) CFG_APK_DIR="$value" ;;
      dry_run) CFG_DRY_RUN="$value" ;;
      port) CFG_PORT="$value" ;;
      connect_timeout) CFG_CONNECT_TIMEOUT="$value" ;;
      command_timeout) CFG_COMMAND_TIMEOUT="$value" ;;
      last_ip) CFG_LAST_IP="$value" ;;
      last_serial) CFG_LAST_SERIAL="$value" ;;
      refused_packages) CFG_REFUSED="$value" ;;
      known_ips) CFG_KNOWN_IPS="$value" ;;
    esac
  done < "$CONFIG_FILE"
}

# Adds an IP to the saved list (newest first, at most 8).
remember_ip() {
  local ip="$1" out="$1" item n=0
  local old="$CFG_KNOWN_IPS"
  local IFS=','
  for item in $old; do
    [ -z "$item" ] && continue
    [ "$item" = "$ip" ] && continue
    n=$((n + 1))
    [ "$n" -ge 7 ] && break
    out="$out,$item"
  done
  CFG_KNOWN_IPS="$out"
}

# True when Fire OS refused to disable this package on this TV.
is_refused() {
  case " $CFG_REFUSED " in *" $1 "*) return 0 ;; esac
  return 1
}

# Remembers a package that Fire OS protects, so later plans skip it.
refuse_package() {
  is_refused "$1" && return 0
  CFG_REFUSED="${CFG_REFUSED:+$CFG_REFUSED }$1"
  config_save >/dev/null 2>&1 || true
}

config_save() {
  mkdir -p "$CONFIG_DIR" 2>/dev/null || {
    warn "Could not write the configuration folder: $CONFIG_DIR"
    return 1
  }
  {
    printf 'platform_tools_dir=%s\n' "$CFG_PLATFORM_TOOLS_DIR"
    printf 'apk_dir=%s\n' "$CFG_APK_DIR"
    printf 'dry_run=%s\n' "$CFG_DRY_RUN"
    printf 'port=%s\n' "$CFG_PORT"
    printf 'connect_timeout=%s\n' "$CFG_CONNECT_TIMEOUT"
    printf 'command_timeout=%s\n' "$CFG_COMMAND_TIMEOUT"
    printf 'last_ip=%s\n' "$CFG_LAST_IP"
    printf 'last_serial=%s\n' "$CFG_LAST_SERIAL"
    printf 'refused_packages=%s\n' "$CFG_REFUSED"
    printf 'known_ips=%s\n' "$CFG_KNOWN_IPS"
  } > "$CONFIG_FILE.tmp" && mv "$CONFIG_FILE.tmp" "$CONFIG_FILE"
}

# ---------------------------------------------------------------------------
# Output helpers
# ---------------------------------------------------------------------------

# Colors are only used when writing to a terminal, so piped output stays plain text.
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  C_DIM=$'\033[2m'
  C_RED=$'\033[31m'
  C_GREEN=$'\033[32m'
  C_YELLOW=$'\033[33m'
  C_CYAN=$'\033[36m'
else
  C_RESET=""
  C_BOLD=""
  C_DIM=""
  C_RED=""
  C_GREEN=""
  C_YELLOW=""
  C_CYAN=""
fi

info() { printf '%s\n' "$*"; }
ok()   { printf '  %sok%s  %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '%swarn%s  %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
err()  { printf '%serror%s  %s\n' "$C_RED" "$C_RESET" "$*" >&2; }
fail() { err "$*"; exit 1; }

# ---------------------------------------------------------------------------
# ADB helpers
# ---------------------------------------------------------------------------

ADB_BIN=""
SERIAL=""
ADB_ARGS=()

find_adb() {
  local cand root parent i
  if [ -n "$CFG_PLATFORM_TOOLS_DIR" ]; then
    for cand in "$CFG_PLATFORM_TOOLS_DIR/adb" "$CFG_PLATFORM_TOOLS_DIR/adb.exe"; do
      if [ -f "$cand" ]; then ADB_BIN="$cand"; return 0; fi
    done
  fi
  root="$SCRIPT_DIR"
  i=0
  while [ "$i" -le 6 ]; do
    for cand in "$root/platform-tools/adb" "$root/platform-tools/adb.exe" "$root/adb" "$root/adb.exe"; do
      if [ -f "$cand" ]; then ADB_BIN="$cand"; return 0; fi
    done
    parent="$(dirname "$root")"
    [ "$parent" = "$root" ] && break
    root="$parent"
    i=$((i + 1))
  done
  if command -v adb >/dev/null 2>&1; then
    ADB_BIN="$(command -v adb)"
    return 0
  fi
  ADB_BIN=""
  return 1
}

require_adb() {
  if [ -n "$ADB_BIN" ] || find_adb; then return 0; fi
  info "adb was not found. Downloading Android Platform Tools ..."
  if download_adb && find_adb; then
    ok "adb installed: $ADB_BIN"
    return 0
  fi
  err "adb could not be downloaded."
  info "Put Android Platform Tools in a platform-tools folder next to this script,"
  info "or install adb on your PATH, or run: firereplace.sh config set platform_tools_dir <folder>"
  exit 1
}

# Runs adb and captures stdout+stderr in ADB_OUT, exit code in ADB_RC.
ADB_OUT=""
ADB_RC=0
adb_raw() {
  ADB_OUT="$("$ADB_BIN" "$@" 2>&1)"
  ADB_RC=$?
  ADB_OUT="$(printf '%s' "$ADB_OUT" | tr -d '\r')"
}

# Runs adb targeted at the current serial (when one is set).
adb_t() {
  if [ -n "$SERIAL" ]; then
    adb_raw -s "$SERIAL" "$@"
  else
    adb_raw "$@"
  fi
}

require_device() {
  require_adb
  if [ -z "$SERIAL" ]; then
    fail "No device selected. Run: firereplace.sh connect <fire-tv-ip>   (or pass -s <serial>)"
  fi
  local state
  state="$("$ADB_BIN" -s "$SERIAL" get-state 2>&1 | tr -d '\r' | head -1)"
  # The TV may have dropped the ADB connection (sleep, Wi-Fi). Try the saved IP once.
  if [ "$state" != "device" ] && [ -n "$CFG_LAST_IP" ]; then
    adb_raw connect "$CFG_LAST_IP:$CFG_PORT"
    adb_raw devices
    state="$(printf '%s\n' "$ADB_OUT" | awk -v s="$SERIAL" '$1 == s { print $2 }')"
    if [ "$state" = "device" ]; then
      info "Reconnected to $SERIAL (saved IP $CFG_LAST_IP)"
    fi
  fi
  if [ "$state" != "device" ]; then
    err "Device $SERIAL is not ready (state: ${state:-unknown})."
    if [ -n "$CFG_LAST_IP" ]; then
      info "Run: firereplace.sh connect $CFG_LAST_IP   (or check that ADB Debugging is still on)"
    else
      info "Run: firereplace.sh connect <fire-tv-ip>"
    fi
    exit 1
  fi
}

# One read-only shell command. Prints output.
shell_one() {
  adb_t shell "$@"
  printf '%s\n' "$ADB_OUT"
}

get_setting() {
  local scope="$1" key="$2" out
  adb_t shell settings get "$scope" "$key"
  out="$(printf '%s' "$ADB_OUT" | head -1 | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
  if [ -z "$out" ] || [ "$out" = "null" ]; then
    printf '%s' ""
  else
    printf '%s' "$out"
  fi
}

put_setting() {
  adb_t shell settings put "$1" "$2" "$3"
}

# Prints installed package names, one per line. Optional pm filter (-3, -s, -d, -e).
list_packages() {
  adb_t shell pm list packages ${1:+"$1"}
  printf '%s\n' "$ADB_OUT" | sed -n 's/^package://p' | sed 's/.*=//' | sed '/^$/d' | sort -u
}

installed_packages() { list_packages ""; }
disabled_packages()  { list_packages -d; }

is_installed() {
  installed_packages | grep -Fxq "$1"
}

is_disabled() {
  disabled_packages | grep -Fxq "$1"
}

is_guarded() {
  local guarded
  if is_refused "$1"; then return 0; fi
  for guarded in $CORE_PROTECTED $FIREOS_PROTECTED; do
    if [ "$guarded" = "$1" ]; then return 0; fi
  done
  return 1
}

# Setting group data lookup.
settings_data() {
  case "$1" in
    animations) printf '%s' "$SETTINGS_ANIMATIONS" ;;
    privacy) printf '%s' "$SETTINGS_PRIVACY" ;;
    speed) printf '%s' "$SETTINGS_SPEED" ;;
    dns) printf '%s' "$SETTINGS_DNS" ;;
    screensaver) printf '%s' "$SETTINGS_SCREENSAVER" ;;
    usage-marketing) printf '%s' "$SETTINGS_USAGE_MARKETING" ;;
    *) return 1 ;;
  esac
}

# Package names of a catalog tier (verified, extra, optional).
tier_packages() {
  case "$1" in
    verified) printf '%s\n' $VERIFIED_DEBLOAT ;;
    extra) printf '%s\n' "$EXTRA_SAFE" | cut -d'|' -f1 ;;
    optional) printf '%s\n' "$OPTIONAL_PACKAGES" | cut -d'|' -f1 ;;
  esac
}

# Description of an extra or optional package.
tier_note() {
  printf '%s\n' "$EXTRA_SAFE" "$OPTIONAL_PACKAGES" | awk -F'|' -v p="$1" '$1 == p { print $2; exit }'
}

# Resolves an APK glob inside the APK folder. Prints full path or nothing.
find_apk() {
  local dir="$1" pattern="$2" match
  [ -d "$dir" ] || return 0
  match="$(ls -1 "$dir"/$pattern 2>/dev/null | head -1)"
  [ -n "$match" ] && printf '%s' "$match"
}

apk_dir() {
  if [ -n "$CFG_APK_DIR" ] && [ -d "$CFG_APK_DIR" ]; then
    printf '%s' "$CFG_APK_DIR"
    return
  fi
  local root="$SCRIPT_DIR" parent i=0
  while [ "$i" -le 6 ]; do
    if [ -d "$root/apks" ]; then printf '%s' "$root/apks"; return; fi
    parent="$(dirname "$root")"
    [ "$parent" = "$root" ] && break
    root="$parent"
    i=$((i + 1))
  done
}

# Folder where downloaded APKs are written. Created on demand.
write_apk_dir() {
  if [ -n "$CFG_APK_DIR" ]; then
    mkdir -p "$CFG_APK_DIR" 2>/dev/null
    printf '%s' "$CFG_APK_DIR"
    return
  fi
  mkdir -p "$SCRIPT_DIR/apks" 2>/dev/null
  printf '%s' "$SCRIPT_DIR/apks"
}

# ---------------------------------------------------------------------------
# Downloads (adb and launcher APKs)
# ---------------------------------------------------------------------------

download_file() {
  local url="$1" dest="$2" tmp="${2}.part"
  rm -f "$tmp"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 2 -o "$tmp" "$url" || { rm -f "$tmp"; return 1; }
  elif command -v wget >/dev/null 2>&1; then
    wget -q -O "$tmp" "$url" || { rm -f "$tmp"; return 1; }
  else
    err "curl or wget is needed to download files."
    return 1
  fi
  mv "$tmp" "$dest"
}

# Downloads Android Platform Tools for this OS and unpacks them into ./platform-tools.
download_adb() {
  local os url tmp
  os="$(uname -s)"
  case "$os" in
    Darwin) url="https://dl.google.com/android/repository/platform-tools-latest-darwin.zip" ;;
    Linux) url="https://dl.google.com/android/repository/platform-tools-latest-linux.zip" ;;
    MINGW*|MSYS*|CYGWIN*) url="https://dl.google.com/android/repository/platform-tools-latest-windows.zip" ;;
    *) err "No automatic adb download for this system: $os"; return 1 ;;
  esac
  if ! command -v unzip >/dev/null 2>&1; then
    err "unzip is needed to unpack Android Platform Tools."
    return 1
  fi
  tmp="$(mktemp "${TMPDIR:-/tmp}/firereplace-platform-tools.XXXXXX")" || return 1
  info "Downloading Android Platform Tools for $os ..."
  if ! download_file "$url" "$tmp"; then
    rm -f "$tmp"
    err "Download failed: $url"
    return 1
  fi
  info "Extracting into $SCRIPT_DIR/platform-tools ..."
  if ! unzip -q -o "$tmp" -d "$SCRIPT_DIR"; then
    rm -f "$tmp"
    err "Could not extract the Platform Tools archive."
    return 1
  fi
  rm -f "$tmp"
  find_adb
}

# Lists the release assets of a GitHub repo as "name|url" lines.
# Tries the GitHub API first, then the release pages, so a rate limit or a
# pre-release-only project still works.
github_assets() {
  local repo="$1" json out api tag_url tag html href url
  for api in "https://api.github.com/repos/$repo/releases/latest" "https://api.github.com/repos/$repo/releases?per_page=1"; do
    json="$(curl -fsSL "$api" 2>/dev/null || true)"
    if [ -n "$json" ]; then
      out="$(printf '%s\n' "$json" | awk '
        /"name":/ { n=$0; sub(/^.*"name": "/, "", n); sub(/",?[[:space:]]*$/, "", n) }
        /"browser_download_url":/ { u=$0; sub(/^.*"browser_download_url": "/, "", u); sub(/".*$/, "", u); if (u != "") print n "|" u }
      ')"
      if [ -n "$out" ]; then
        printf '%s\n' "$out"
        return 0
      fi
    fi
  done
  if command -v curl >/dev/null 2>&1; then
    tag_url="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$repo/releases/latest" 2>/dev/null || true)"
    tag="${tag_url##*/}"
    if [ -n "$tag" ] && [ "$tag" != "releases" ]; then
      html="$(curl -fsSL "https://github.com/$repo/releases/expanded_assets/$tag" 2>/dev/null || true)"
      github_print_links
      if [ -n "$out" ]; then
        printf '%s\n' "$out"
        return 0
      fi
    fi
    # Last resort: the releases page itself (used when every release is a pre-release).
    html="$(curl -fsSL "https://github.com/$repo/releases" 2>/dev/null || true)"
    out="$(printf '%s\n' "$html" | grep -oE '/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/releases/download/[^"]+\.apk' | awk '!seen[$0]++' | head -30)"
    if [ -n "$out" ]; then
      printf '%s\n' "$out" | while IFS= read -r href; do
        printf '%s|%s\n' "${href##*/}" "https://github.com$href"
      done
    fi
  fi
}

# Helper for github_assets: turns an assets HTML fragment into "name|url" lines in $out.
github_print_links() {
  local href url links
  out=""
  links="$(printf '%s\n' "$html" | grep -oE 'href="[^"]+\.apk"' | sed 's/^href="//; s/"$//')"
  [ -z "$links" ] && return 0
  while IFS= read -r href; do
    [ -z "$href" ] && continue
    case "$href" in
      http*) url="$href" ;;
      /*) url="https://github.com$href" ;;
      *) url="https://github.com/$href" ;;
    esac
    if [ -z "$out" ]; then out="${url##*/}|$url"; else out="$out
${url##*/}|$url"; fi
  done <<EOF
$links
EOF
}

# Device CPU type, used to pick the right APK from a release. Empty when unknown.
device_abi() {
  if [ -z "$ADB_BIN" ] || [ -z "$SERIAL" ]; then return 0; fi
  adb_t shell getprop ro.product.cpu.abi
  printf '%s' "$(printf '%s' "$ADB_OUT" | head -1 | tr -d '[:space:]')"
}

# Picks the best matching APK asset URL for a repo.
github_pick_asset() {
  local repo="$1" match="$2" abi
  abi="$(device_abi)"
  github_assets "$repo" | awk -F'|' -v m="$match" -v abi="$abi" '
    {
      name=$1; url=$2; low=tolower(name)
      if (low !~ /\.apk$/) next
      if (m != "" && index(low, tolower(m)) == 0) next
      score=1
      if (abi != "" && index(low, tolower(abi)) > 0) score += 100
      if (index(low, "universal") > 0) score += 50
      if (abi == "" && index(low, "armeabi-v7a") > 0) score += 40
      if (index(low, "armeabi") > 0) score += 10
      if (index(low, "x86") > 0 || index(low, "mips") > 0 || index(low, "riscv") > 0) score -= 5
      if (score > best) { best = score; besturl = url }
    }
    END { if (besturl != "") print besturl }
  '
}

# Finds a catalog entry by id. Prints the full catalog line.
catalog_line() {
  local want="$1" id name pkg repo asset glob acc notif note
  while IFS='|' read -r id name pkg repo asset glob acc notif note; do
    [ -z "$id" ] && continue
    if [ "$id" = "$want" ]; then
      printf '%s|%s|%s|%s|%s|%s|%s|%s|%s' "$id" "$name" "$pkg" "$repo" "$asset" "$glob" "$acc" "$notif" "$note"
      return 0
    fi
  done <<EOF
$LAUNCHER_CATALOG
EOF
  return 1
}

# Prints the path of the APK for a catalog id. Downloads it when it is missing.
# Progress messages go to stderr so the path can be captured.
ensure_launcher_apk() {
  local id="$1" entry name pkg repo asset glob acc notif note dir found url
  entry="$(catalog_line "$id" || true)"
  if [ -z "$entry" ]; then return 1; fi
  IFS='|' read -r _cid name pkg repo asset glob acc notif note <<EOF
$entry
EOF
  dir="$(write_apk_dir)"
  found="$(find_apk "$dir" "$glob")"
  if [ -z "$found" ] && [ -f "$dir/$id.apk" ]; then found="$dir/$id.apk"; fi
  if [ -n "$found" ]; then printf '%s' "$found"; return 0; fi

  printf 'Downloading %s ...\n' "$name" >&2
  url="$(github_pick_asset "$repo" "$asset")"
  if [ -z "$url" ]; then
    printf '%s\n' "error  No APK download found for $name ($repo)." >&2
    return 1
  fi
  if download_file "$url" "$dir/$id.apk"; then
    printf '  ok  Downloaded %s -> %s\n' "$name" "$dir/$id.apk" >&2
    printf '%s' "$dir/$id.apk"
    return 0
  fi
  printf '%s\n' "error  Download failed: $url" >&2
  return 1
}

launcher_print_catalog() {
  local id name pkg repo asset glob acc notif note
  info "Available launchers"
  while IFS='|' read -r id name pkg repo asset glob acc notif note; do
    [ -z "$id" ] && continue
    [ "$id" = "homeonfire" ] && continue
    printf '  %s%-13s%s %s\n' "$C_BOLD" "$id" "$C_RESET" "$name"
    printf '                %s%s%s\n' "$C_DIM" "$note" "$C_RESET"
  done <<EOF
$LAUNCHER_CATALOG
EOF
  info ""
  info "Install one with: firereplace.sh launcher pick <id>"
}

# ---------------------------------------------------------------------------
# Plan (review, confirm, execute)
# ---------------------------------------------------------------------------

PLAN_KIND=()
PLAN_TARGET=()
PLAN_CURRENT=()
PLAN_NEW=()
PLAN_DETAIL=()

plan_reset() {
  PLAN_KIND=()
  PLAN_TARGET=()
  PLAN_CURRENT=()
  PLAN_NEW=()
  PLAN_DETAIL=()
}

plan_add() {
  PLAN_KIND[${#PLAN_KIND[@]}]="$1"
  PLAN_TARGET[${#PLAN_TARGET[@]}]="$2"
  PLAN_CURRENT[${#PLAN_CURRENT[@]}]="$3"
  PLAN_NEW[${#PLAN_NEW[@]}]="$4"
  PLAN_DETAIL[${#PLAN_DETAIL[@]}]="${5:-}"
}

plan_preview() {
  local i="$1"
  case "${PLAN_KIND[$i]}" in
    setting)       printf 'adb -s %s shell settings put %s %s' "$SERIAL" "${PLAN_TARGET[$i]}" "${PLAN_NEW[$i]}" ;;
    setting_delete) printf 'adb -s %s shell settings delete %s' "$SERIAL" "${PLAN_TARGET[$i]}" ;;
    killall)       printf 'adb -s %s shell am kill-all' "$SERIAL" ;;
    trimcache)     printf 'adb -s %s shell pm trim-caches 999999999999' "$SERIAL" ;;
    accessibility) printf 'adb -s %s shell settings put secure enabled_accessibility_services "%s"' "$SERIAL" "${PLAN_NEW[$i]}" ;;
    disable)       printf 'adb -s %s shell pm disable-user --user 0 %s' "$SERIAL" "${PLAN_TARGET[$i]}" ;;
    enable)        printf 'adb -s %s shell pm enable %s' "$SERIAL" "${PLAN_TARGET[$i]}" ;;
    install)       printf 'adb -s %s install -r "%s"' "$SERIAL" "${PLAN_TARGET[$i]}" ;;
    grant)         printf 'adb -s %s shell pm grant %s %s' "$SERIAL" "${PLAN_TARGET[$i]}" "${PLAN_NEW[$i]}" ;;
    notify)        printf 'adb -s %s shell cmd notification allow_listener %s' "$SERIAL" "${PLAN_TARGET[$i]}" ;;
    reboot)        printf 'adb -s %s reboot' "$SERIAL" ;;
  esac
}

plan_count() { printf '%s' "${#PLAN_KIND[@]}"; }

confirm() {
  if [ "$ASSUME_YES" = "1" ]; then return 0; fi
  local answer
  printf '%s [y/N] ' "$1"
  if ! read -r answer; then return 1; fi
  case "$answer" in y|Y|yes|YES|Yes) return 0 ;; *) return 1 ;; esac
}

# Runs one change. Sets CHANGE_OK=1 on success and CHANGE_ERROR on failure.
CHANGE_OK=0
CHANGE_ERROR=""
execute_change() {
  local i="$1" kind="${PLAN_KIND[$1]}" target="${PLAN_TARGET[$1]}" value="${PLAN_NEW[$1]}"
  local text="" succeeded=0
  CHANGE_OK=0
  CHANGE_ERROR=""

  case "$kind" in
    setting)
      put_setting ${target%% *} "${target#* }" "$value"
      text="$ADB_OUT"
      succeeded=1
      [ "$ADB_RC" -ne 0 ] && succeeded=0
      ;;
    setting_delete)
      adb_t shell settings delete ${target%% *} "${target#* }"
      text="$ADB_OUT"
      succeeded=1
      [ "$ADB_RC" -ne 0 ] && succeeded=0
      ;;
    killall)
      adb_t shell am kill-all
      text="$ADB_OUT"
      succeeded=1
      [ "$ADB_RC" -ne 0 ] && succeeded=0
      ;;
    accessibility)
      put_setting secure enabled_accessibility_services "$value"
      text="$ADB_OUT"
      succeeded=1
      [ "$ADB_RC" -ne 0 ] && succeeded=0
      ;;
    disable)
      adb_t shell pm disable-user --user 0 "$target"
      text="$ADB_OUT"
      succeeded=1
      [ "$ADB_RC" -ne 0 ] && succeeded=0
      ;;
    enable)
      adb_t shell pm enable "$target"
      text="$ADB_OUT"
      succeeded=1
      [ "$ADB_RC" -ne 0 ] && succeeded=0
      ;;
    install)
      adb_t install -r "$target"
      text="$ADB_OUT"
      succeeded=0
      printf '%s' "$text" | grep -qi "Success" && succeeded=1
      ;;
    trimcache)
      adb_t shell pm trim-caches 999999999999
      text="$ADB_OUT"
      succeeded=1
      [ "$ADB_RC" -ne 0 ] && succeeded=0
      ;;
    grant)
      adb_t shell pm grant "$target" "$value"
      text="$ADB_OUT"
      succeeded=1
      [ "$ADB_RC" -ne 0 ] && succeeded=0
      ;;
    notify)
      adb_t shell cmd notification allow_listener "$target"
      text="$ADB_OUT"
      succeeded=1
      [ "$ADB_RC" -ne 0 ] && succeeded=0
      ;;
    reboot)
      adb_t reboot
      text="$ADB_OUT"
      succeeded=1
      [ "$ADB_RC" -ne 0 ] && succeeded=0
      ;;
  esac

  if [ "$succeeded" = "1" ]; then
    case "$kind" in
      disable|enable)
        if printf '%s' "$text" | grep -qi "Unknown package" || printf '%s' "$text" | grep -qi "Error:"; then
          succeeded=0
        fi
        ;;
      grant|notify)
        if printf '%s' "$text" | grep -qi "Exception" || printf '%s' "$text" | grep -qi "Error:"; then
          succeeded=0
        fi
        ;;
    esac
  fi

  if [ "$succeeded" = "1" ]; then
    if printf '%s' "$text" | grep -qi "SecurityException" || printf '%s' "$text" | grep -qi "Permission Denial" || printf '%s' "$text" | grep -qi "not allowed to disable"; then
      succeeded=0
    fi
  fi

  # Fire OS itself protects some packages on some models. Remember them and skip them later.
  if [ "$succeeded" != "1" ] && [ "$kind" = "disable" ]; then
    if printf '%s' "$text" | grep -qi "protected package"; then
      refuse_package "$target"
      CHANGE_ERROR="Fire OS protects this package on this TV. FireReplace saved it and will skip it from now on."
      return 0
    fi
  fi

  if [ "$succeeded" = "1" ]; then
    CHANGE_OK=1
  else
    CHANGE_ERROR="$(printf '%s\n' "$text" | awk 'NF { print; exit }')"
  fi
}

# Shows the plan, asks, and runs it. Returns 1 when there is nothing to do or the
# user says no. Sets PLAN_FAILED to the number of failed changes.
PLAN_FAILED=0
run_plan() {
  local title="$1" description="$2"
  local count i applied=0 failed=0 answer
  count="$(plan_count)"
  PLAN_FAILED=0

  if [ "$count" = "0" ]; then
    info "$title: already up to date, nothing to change."
    return 1
  fi

  info ""
  info "$title"
  info "$description"
  info ""
  i=0
  while [ "$i" -lt "$count" ]; do
    info "  $((i + 1)). ${PLAN_KIND[$i]} ${PLAN_TARGET[$i]}"
    info "     current: ${PLAN_CURRENT[$i]}"
    info "     new:     ${PLAN_NEW[$i]}"
    [ -n "${PLAN_DETAIL[$i]}" ] && info "     note:    ${PLAN_DETAIL[$i]}"
    info "     command: $(plan_preview "$i")"
    i=$((i + 1))
  done
  info ""

  if [ "$DRY_RUN" = "1" ] || [ "$CFG_DRY_RUN" = "1" ]; then
    info "Dry run: $count change(s) would be applied. Nothing was sent to the device."
    return 1
  fi

  if ! confirm "Apply $count change(s)?"; then
    info "Cancelled. Nothing was changed."
    return 1
  fi

  i=0
  while [ "$i" -lt "$count" ]; do
    execute_change "$i"
    if [ "$CHANGE_OK" = "1" ]; then
      applied=$((applied + 1))
      ok "${PLAN_KIND[$i]} ${PLAN_TARGET[$i]}"
    else
      failed=$((failed + 1))
      err "${PLAN_KIND[$i]} ${PLAN_TARGET[$i]} failed: ${CHANGE_ERROR:-unknown error}"
    fi
    i=$((i + 1))
  done

  PLAN_FAILED="$failed"
  info ""
  if [ "$failed" = "0" ]; then
    info "$applied change(s) applied."
    return 0
  fi
  warn "$applied applied, $failed failed."
  return 0
}

# ---------------------------------------------------------------------------
# Commands
# ---------------------------------------------------------------------------

usage() {
  cat <<EOF
FireReplace $VERSION - Fire TV customization over ADB

Usage:
  firereplace.sh <command> [options]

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
  screensaver      system screen saver keys (experimental)
  usage-marketing  extra usage and marketing keys (experimental)

Options:
  -s, --serial <serial>   Target a specific device
  --dry-run               Show what would run and change nothing
  -y, --yes               Do not ask for confirmation
  -h, --help              Show this help
EOF
}

cmd_version() { info "FireReplace $VERSION"; }

cmd_devices() {
  require_adb
  adb_raw devices
  local line
  while IFS= read -r line; do
    case "$line" in
      ""|"List of devices"*|"* daemon"*|"adb server"*) continue ;;
    esac
    info "$line"
  done <<EOF
$ADB_OUT
EOF
  if ! printf '%s\n' "$ADB_OUT" | grep -qE '^[^ ]+[[:space:]]+device'; then
    info "No authorized device is listed yet."
  fi
}

cmd_connect() {
  require_adb
  local ip="${1:-}" port="${2:-$CFG_PORT}"
  if [ -z "$ip" ]; then
    ip="$CFG_LAST_IP"
    if [ -z "$ip" ]; then fail "Usage: firereplace.sh connect <ip> [port]   (no saved TV yet)"; fi
    info "Using the saved Fire TV IP: $ip"
  fi
  case "$ip" in
    *[!0-9.]*|'') fail "'$ip' is not an IPv4 address. Find it under Settings > My Fire TV > About > Network." ;;
  esac
  info "Connecting to $ip:$port ..."
  adb_raw connect "$ip:$port"
  if [ "$ADB_RC" -ne 0 ] || printf '%s' "$ADB_OUT" | grep -qiE "unable to connect|cannot connect|failed to connect|No route"; then
    err "Could not connect to $ip:$port."
    info "Check that ADB Debugging is on and that the TV is on the same network."
    info "Detail: $ADB_OUT"
    exit 1
  fi

  adb_raw devices
  local state
  state="$(printf '%s\n' "$ADB_OUT" | awk -v s="$ip:$port" '$1 == s { print $2 }')"
  case "$state" in
    device)
      SERIAL="$ip:$port"
      CFG_LAST_IP="$ip"
      CFG_LAST_SERIAL="$SERIAL"
      remember_ip "$ip"
      config_save
      ok "Connected to $SERIAL"
      ;;
    unauthorized|authorizing)
      SERIAL="$ip:$port"
      CFG_LAST_IP="$ip"
      CFG_LAST_SERIAL="$SERIAL"
      remember_ip "$ip"
      config_save
      warn "The Fire TV has not authorized this computer yet."
      info "Look at your TV and select Allow, then run: firereplace.sh connect $ip"
      exit 1
      ;;
    *)
      err "The TV did not appear as authorized (state: ${state:-missing})."
      info "Detail: $ADB_OUT"
      exit 1
      ;;
  esac
}

cmd_disconnect() {
  require_adb
  local target="${SERIAL:-$CFG_LAST_SERIAL}"
  if [ -z "$target" ]; then info "Not connected."; return 0; fi
  adb_raw disconnect "$target"
  info "$ADB_OUT"
  if [ "$CFG_LAST_SERIAL" = "$target" ]; then
    CFG_LAST_SERIAL=""
    config_save
  fi
}

cmd_doctor() {
  local adb_ok=0
  info "FireReplace $VERSION - setup check"
  info ""
  if find_adb; then
    adb_ok=1
    ok "adb: $ADB_BIN"
    adb_raw version
    info "     $(printf '%s\n' "$ADB_OUT" | head -1)"
  else
    err "adb: not found (put platform-tools next to this script or on PATH)"
  fi
  info ""
  if [ "$adb_ok" = "1" ]; then
    adb_raw devices
    local count
    count="$(printf '%s\n' "$ADB_OUT" | grep -cE '^[^ ]+[[:space:]]+(device|unauthorized|offline|authorizing)' || true)"
    info "ADB devices: $count"
    printf '%s\n' "$ADB_OUT" | grep -E '^[^ ]+[[:space:]]+(device|unauthorized|offline|authorizing)' | sed 's/^/  /' || true
    if [ -n "$CFG_LAST_SERIAL" ]; then
      info "Selected device: $CFG_LAST_SERIAL"
    else
      info "Selected device: none (run: firereplace.sh connect <ip>)"
    fi
  fi
  info ""
  local dir
  dir="$(apk_dir)"
  if [ -n "$dir" ]; then
    ok "APK folder: $dir"
    local apk
    apk="$(find_apk "$dir" "$HOF_APK_GLOB")"
    if [ -n "$apk" ]; then ok "Home on Fire: $(basename "$apk")"; else warn "Home on Fire: no file matching $HOF_APK_GLOB"; fi
    apk="$(find_apk "$dir" "$PROJ_APK_GLOB")"
    if [ -n "$apk" ]; then ok "Projectivy Launcher: $(basename "$apk")"; else warn "Projectivy Launcher: no file matching $PROJ_APK_GLOB"; fi
  else
    warn "APK folder: not found (create an apks folder next to this script)"
  fi
  info ""
  info "Config file: $CONFIG_FILE"
  info "Backups:     $BACKUP_DIR"
  info "Dry run:     $([ "$CFG_DRY_RUN" = "1" ] && echo on || echo off)"
}

cmd_status() {
  require_device
  adb_t shell getprop
  local props="$ADB_OUT"
  local serial model product manufacturer android sdk build fireos abi marketing friendly
  serial="$SERIAL"
  prop() { printf '%s\n' "$props" | sed -n "s/^\[$1\]: \[\(.*\)\]$/\1/p" | head -1; }
  model="$(prop 'ro\.product\.model')"
  product="$(prop 'ro\.build\.product')"; [ -z "$product" ] && product="$(prop 'ro\.product\.device')"
  manufacturer="$(prop 'ro\.product\.manufacturer')"; [ -z "$manufacturer" ] && manufacturer="$(prop 'ro\.product\.brand')"
  android="$(prop 'ro\.build\.version\.release')"
  sdk="$(prop 'ro\.build\.version\.sdk')"
  build="$(prop 'ro\.build\.version\.incremental')"
  fireos="$(prop 'ro\.build\.version\.name')"; [ -z "$fireos" ] && fireos="$(prop 'ro\.build\.version\.fireos')"
  abi="$(prop 'ro\.product\.cpu\.abi')"
  marketing="$(prop 'ro\.product\.vendor\.model')"

  info "FireReplace $VERSION - device status"
  info ""
  info "Device"
  info "  Serial:      $serial"
  info "  Model:       ${model:-unknown}"
  [ -n "$marketing" ] && info "  Name:        $marketing"
  info "  Product:     ${product:-unknown}"
  info "  Maker:       ${manufacturer:-unknown}"
  info "  Android:     ${android:-unknown} (SDK ${sdk:-unknown})"
  info "  Build:       ${build:-unknown}"
  info "  Fire OS:     ${fireos:-unknown}"
  info "  CPU ABI:     ${abi:-unknown}"
  info ""

  info "Settings"
  local line scope key name applied default confidence current state
  for group in $ALL_GROUPS; do
    data="$(settings_data "$group")"
    info "  [$group]"
    while IFS='|' read -r scope key name applied default confidence; do
      [ -z "$scope" ] && continue
      current="$(get_setting "$scope" "$key")"
      if [ "$current" = "$applied" ]; then state="applied"; else state="default/other"; fi
      info "    ${name}: ${current:-not set} ($state)"
    done <<EOF
$data
EOF
  done
  info ""

  local installed disabled
  installed="$(installed_packages)"
  disabled="$(disabled_packages)"
  local present=0 off=0 pkg
  for pkg in $VERIFIED_DEBLOAT; do
    if printf '%s\n' "$installed" | grep -Fxq "$pkg"; then
      present=$((present + 1))
      if printf '%s\n' "$disabled" | grep -Fxq "$pkg"; then off=$((off + 1)); fi
    fi
  done
  info "Speed"
  info "  Running processes: $(speed_process_count)"
  local _mt _ma
  _mt="$(speed_mem_kb MemTotal)"
  _ma="$(speed_mem_kb MemAvailable)"
  [ -n "$_ma" ] || _ma="$(speed_mem_kb MemFree)"
  if [ -n "$_mt" ] && [ -n "$_ma" ]; then
    info "  Memory available: $((_ma / 1024)) MB of $((_mt / 1024)) MB"
  fi
  info ""
  info "Debloat"
  info "  $off of $present verified packages disabled"
  info "  Installed packages: $(printf '%s\n' "$installed" | grep -c . || true)"
  info "  Disabled packages:  $(printf '%s\n' "$disabled" | grep -c . || true)"
  info ""

  info "Launcher"
  if printf '%s\n' "$installed" | grep -Fxq "$PROJ_PKG"; then
    if printf '%s\n' "$installed" | grep -Fxq "$HOF_PKG"; then
      local acc
      acc="$(get_setting secure enabled_accessibility_services)"
      case ":$acc:" in
        *":$HOF_ACCESSIBILITY:"*) info "  Projectivy installed, Home on Fire active (Home button redirected)" ;;
        *) info "  Projectivy installed, Home on Fire installed but accessibility service off" ;;
      esac
    else
      info "  Projectivy installed"
    fi
  elif printf '%s\n' "$installed" | grep -Fxq "$HOF_PKG"; then
    info "  Home on Fire installed, Projectivy not installed"
  else
    info "  Stock Fire TV launcher"
  fi
  info ""

  local backups
  backups="$(ls -1 "$BACKUP_DIR" 2>/dev/null | grep -c . || true)"
  if [ "$backups" = "0" ]; then
    warn "No backup yet. Run: firereplace.sh backup create"
  else
    info "Backups: $backups"
  fi
}

debloat_state_label() {
  local pkg="$1" installed="$2" disabled="$3"
  if printf '%s\n' "$disabled" | grep -Fxq "$pkg"; then
    printf 'disabled'
  elif printf '%s\n' "$installed" | grep -Fxq "$pkg"; then
    if is_refused "$pkg"; then printf 'protected (Fire OS)'; else printf 'enabled'; fi
  else
    printf 'not installed'
  fi
}

cmd_debloat() {
  require_device
  local action="${1:-list}"
  shift 2>/dev/null || true
  local installed disabled pkg state
  installed="$(installed_packages)"
  disabled="$(disabled_packages)"

  case "$action" in
    list)
      info "Verified debloat packages (safe)"
      for pkg in $VERIFIED_DEBLOAT; do
        state="$(debloat_state_label "$pkg" "$installed" "$disabled")"
        printf '  %-42s %s\n' "$pkg" "$state"
      done
      info ""
      info "Extra safe packages (no feature is lost)"
      while IFS='|' read -r pkg note; do
        [ -z "$pkg" ] && continue
        state="$(debloat_state_label "$pkg" "$installed" "$disabled")"
        printf '  %-42s %-13s %s\n' "$pkg" "$state" "$note"
      done <<EOF
$EXTRA_SAFE
EOF
      info ""
      info "Optional packages (each one turns off a feature)"
      while IFS='|' read -r pkg note; do
        [ -z "$pkg" ] && continue
        state="$(debloat_state_label "$pkg" "$installed" "$disabled")"
        printf '  %-42s %-13s turns off: %s\n' "$pkg" "$state" "$note"
      done <<EOF
$OPTIONAL_PACKAGES
EOF
      info ""
      info "Protected (never disabled by FireReplace)"
      for pkg in $CORE_PROTECTED $FIREOS_PROTECTED; do
        state="$(debloat_state_label "$pkg" "$installed" "$disabled")"
        printf '  %-42s %s  PROTECTED\n' "$pkg" "$state"
      done
      return 0
      ;;
    extra|all-safe)
      plan_reset
      local tier
      if [ "$action" = "all-safe" ]; then
        for tier in verified extra; do
          for pkg in $(tier_packages "$tier"); do
            if printf '%s\n' "$installed" | grep -Fxq "$pkg" && ! printf '%s\n' "$disabled" | grep -Fxq "$pkg" && ! is_refused "$pkg"; then
              plan_add disable "$pkg" "enabled" "disabled" "$(tier_note "$pkg")"
            fi
          done
        done
        run_plan "Disable all safe packages" "Verified and extra safe packages. Each package stays installed and can be re-enabled."
      else
        for pkg in $(tier_packages extra); do
          if printf '%s\n' "$installed" | grep -Fxq "$pkg" && ! printf '%s\n' "$disabled" | grep -Fxq "$pkg" && ! is_refused "$pkg"; then
            plan_add disable "$pkg" "enabled" "disabled" "$(tier_note "$pkg")"
          fi
        done
        run_plan "Disable extra safe packages" "These packages have no feature you use. Each package stays installed and can be re-enabled."
      fi
      ;;
    optional)
      plan_reset
      for pkg in $(tier_packages optional); do
        if printf '%s\n' "$installed" | grep -Fxq "$pkg" && ! printf '%s\n' "$disabled" | grep -Fxq "$pkg" && ! is_refused "$pkg"; then
          plan_add disable "$pkg" "enabled" "disabled" "Turns off: $(tier_note "$pkg")"
        fi
      done
      run_plan "Disable optional packages" "Each of these turns off a feature (browser, Alexa, Kids, Live TV or updates). You can enable them again at any time."
      ;;
    enable-all)
      plan_reset
      local t
      for t in verified extra optional; do
        for pkg in $(tier_packages "$t"); do
          if printf '%s\n' "$disabled" | grep -Fxq "$pkg"; then
            plan_add enable "$pkg" "disabled" "enabled" "Re-enabled with pm enable."
          fi
        done
      done
      run_plan "Enable all disabled packages" "Re-enables every disabled package in the FireReplace lists."
      ;;
    disable)
      plan_reset
      local targets=""
      if [ "$#" -gt 0 ]; then
        for pkg in "$@"; do
          if is_guarded "$pkg"; then
            warn "Refused: $pkg is a protected package."
          elif ! printf '%s\n' "$installed" | grep -Fxq "$pkg"; then
            warn "Skipped: $pkg is not installed on this TV."
          elif printf '%s\n' "$disabled" | grep -Fxq "$pkg"; then
            info "Already disabled: $pkg"
          else
            plan_add disable "$pkg" "enabled" "disabled" "Disabled for user 0. Stays installed and can be re-enabled."
          fi
        done
      else
        for pkg in $VERIFIED_DEBLOAT; do
          if printf '%s\n' "$installed" | grep -Fxq "$pkg" && ! printf '%s\n' "$disabled" | grep -Fxq "$pkg" && ! is_refused "$pkg"; then
            plan_add disable "$pkg" "enabled" "disabled" "Disabled for user 0. Stays installed and can be re-enabled."
          fi
        done
      fi
      run_plan "Disable packages" "Each package is disabled for user 0 with pm disable-user. Nothing is uninstalled."
      ;;
    enable)
      plan_reset
      if [ "$#" -gt 0 ]; then
        for pkg in "$@"; do
          if [ -z "$pkg" ]; then continue; fi
          if is_guarded "$pkg"; then
            warn "Refused: $pkg is a protected package."
          elif ! printf '%s\n' "$installed" | grep -Fxq "$pkg"; then
            warn "Skipped: $pkg is not installed on this TV."
          elif ! printf '%s\n' "$disabled" | grep -Fxq "$pkg"; then
            info "Already enabled: $pkg"
          else
            plan_add enable "$pkg" "disabled" "enabled" "Re-enabled with pm enable."
          fi
        done
      else
        for pkg in $VERIFIED_DEBLOAT; do
          if printf '%s\n' "$disabled" | grep -Fxq "$pkg"; then
            plan_add enable "$pkg" "disabled" "enabled" "Re-enabled with pm enable."
          fi
        done
      fi
      run_plan "Enable packages" "Each package is re-enabled with pm enable."
      ;;
    *)
      fail "Unknown debloat action: $action (use list, disable, enable, extra, optional, all-safe or enable-all)"
      ;;
  esac
}

cmd_packages() {
  require_device
  local filter="${1:-all}" search="${2:-}"
  local installed disabled
  installed="$(installed_packages)"
  disabled="$(disabled_packages)"
  local shown=0 total=0 pkg state
  case "$filter" in
    all|enabled|disabled|protected) ;;
    *) fail "Unknown filter: $filter (use all, enabled, disabled or protected)" ;;
  esac
  local guard_list="$CORE_PROTECTED $FIREOS_PROTECTED"
  while IFS= read -r pkg; do
    [ -z "$pkg" ] && continue
    total=$((total + 1))
    if [ -n "$search" ]; then
      case "$pkg" in *"$search"*) ;; *) continue ;; esac
    fi
    state="$(debloat_state_label "$pkg" "$installed" "$disabled")"
    if [ "$state" = "not installed" ]; then continue; fi
    case "$filter" in
      enabled) [ "$state" = "enabled" ] || continue ;;
      disabled) [ "$state" = "disabled" ] || continue ;;
      protected)
        local isp=0 g
        for g in $guard_list; do [ "$g" = "$pkg" ] && isp=1; done
        [ "$isp" = "1" ] || continue
        ;;
    esac
    shown=$((shown + 1))
    if is_guarded "$pkg"; then
      printf '  %-46s %-10s PROTECTED\n' "$pkg" "$state"
    else
      printf '  %-46s %s\n' "$pkg" "$state"
    fi
  done <<EOF
$(printf '%s\n' "$installed" | sort)
EOF
  info "$shown shown of $total installed"
}

cmd_disable_one() {
  local pkg="${1:-}"
  [ -n "$pkg" ] || fail "Usage: firereplace.sh disable <package>"
  require_device
  if is_guarded "$pkg"; then
    fail "Refused: $pkg is on FireReplace's protected list and will not be disabled."
  fi
  if ! is_installed "$pkg"; then fail "$pkg is not installed on this TV."; fi
  if is_disabled "$pkg"; then info "$pkg is already disabled."; return 0; fi
  plan_reset
  plan_add disable "$pkg" "enabled" "disabled" "Disabled for user 0. Stays installed and can be re-enabled."
  run_plan "Disable package" "The package is disabled for user 0 with pm disable-user."
}

cmd_enable_one() {
  local pkg="${1:-}"
  [ -n "$pkg" ] || fail "Usage: firereplace.sh enable <package>"
  require_device
  if ! is_installed "$pkg"; then fail "$pkg is not installed on this TV."; fi
  if ! is_disabled "$pkg"; then info "$pkg is already enabled."; return 0; fi
  plan_reset
  plan_add enable "$pkg" "disabled" "enabled" "Re-enabled with pm enable."
  run_plan "Enable package" "The package is re-enabled with pm enable."
}

cmd_install() {
  local file="${1:-}"
  [ -n "$file" ] || fail "Usage: firereplace.sh install <apk-file>"
  require_device
  if [ ! -f "$file" ]; then fail "APK file not found: $file"; fi
  case "$file" in
    *.apk) ;;
    *) fail "Not an .apk file: $file" ;;
  esac
  local full
  full="$(cd "$(dirname "$file")" && pwd)/$(basename "$file")"
  plan_reset
  plan_add install "$full" "not installed or update" "installed" "Installed with adb install -r."
  run_plan "Install APK" "The APK file is installed or updated in place."
}

cmd_launcher() {
  local action="${1:-status}"
  local pick_id="${2:-}"
  if [ "$action" = "list" ]; then
    launcher_print_catalog
    return 0
  fi
  if [ "$action" = "pick" ]; then
    cmd_launcher_pick "$pick_id"
    return $?
  fi
  require_device
  local dir apk_hof apk_proj installed disabled acc acc_enabled
  dir="$(apk_dir)"
  installed="$(installed_packages)"
  disabled="$(disabled_packages)"
  acc="$(get_setting secure enabled_accessibility_services)"
  acc_enabled="$(get_setting secure accessibility_enabled)"

  case "$action" in
    status)
      info "Launcher apps"
      local pkg state
      for pkg in "$HOF_PKG" "$PROJ_PKG"; do
        state="$(debloat_state_label "$pkg" "$installed" "$disabled")"
        info "  $pkg: $state"
      done
      info ""
      info "APK files"
      if [ -n "$dir" ]; then
        apk_hof="$(find_apk "$dir" "$HOF_APK_GLOB")"
        apk_proj="$(find_apk "$dir" "$PROJ_APK_GLOB")"
        info "  Home on Fire:        ${apk_hof:+$(basename "$apk_hof")}${apk_hof:-missing (expected $HOF_APK_GLOB)}"
        info "  Projectivy Launcher: ${apk_proj:+$(basename "$apk_proj")}${apk_proj:-missing (expected $PROJ_APK_GLOB)}"
        info "  Folder: $dir"
      else
        info "  No apks folder found. Create an apks folder next to this script."
      fi
      info ""
      info "Accessibility"
      info "  Enabled services: ${acc:-none}"
      case ":$acc:" in
        *":$HOF_ACCESSIBILITY:"*) ok "Home on Fire accessibility service" ;;
        *) warn "Home on Fire accessibility service not enabled" ;;
      esac
      case ":$acc:" in
        *":$PROJ_ACCESSIBILITY:"*) ok "Projectivy accessibility service" ;;
        *) warn "Projectivy accessibility service not enabled" ;;
      esac
      info "  Master switch: ${acc_enabled:-not set}"
      info ""
      info "Notification access"
      local listeners
      listeners="$(get_setting secure enabled_notification_listeners)"
      case ":$listeners:" in
        *":$PROJ_NOTIFICATION:"*) ok "Projectivy notification listener enabled" ;;
        *) info "  Projectivy notification listener not enabled" ;;
      esac
      ;;
    setup)
      plan_reset
      local apk
      apk_hof="$(ensure_launcher_apk homeonfire || true)"
      apk_proj="$(ensure_launcher_apk projectivy || true)"
      if [ -n "$apk_hof" ]; then
        if printf '%s\n' "$installed" | grep -Fxq "$HOF_PKG"; then
          plan_add install "$apk_hof" "installed (will be updated)" "installed" "Package $HOF_PKG."
        else
          plan_add install "$apk_hof" "not installed" "installed" "Package $HOF_PKG."
        fi
      else
        warn "No APK for Home on Fire ($HOF_APK_GLOB). The install step is skipped."
      fi
      if [ -n "$apk_proj" ]; then
        if printf '%s\n' "$installed" | grep -Fxq "$PROJ_PKG"; then
          plan_add install "$apk_proj" "installed (will be updated)" "installed" "Package $PROJ_PKG."
        else
          plan_add install "$apk_proj" "not installed" "installed" "Package $PROJ_PKG."
        fi
      else
        warn "No APK for Projectivy Launcher ($PROJ_APK_GLOB). The install step is skipped."
      fi
      plan_add grant "$HOF_PKG" "not granted" "$HOF_PERMISSION" "Home on Fire needs this to redirect the Home button."

      # Additive accessibility merge: keep every existing service.
      local current_raw proposed added=""
      current_raw="$acc"
      proposed="$current_raw"
      local comp
      for comp in "$HOF_ACCESSIBILITY" "$PROJ_ACCESSIBILITY"; do
        case ":$proposed:" in
          *":$comp:"*) ;;
          *) if [ -z "$proposed" ]; then proposed="$comp"; else proposed="$proposed:$comp"; fi; added="1" ;;
        esac
      done
      if [ "$added" = "1" ]; then
        plan_add accessibility "secure enabled_accessibility_services" "${current_raw:-none}" "$proposed" "Existing services are kept. Only missing ones are added."
      fi
      if [ "$acc_enabled" != "1" ]; then
        plan_add setting "secure accessibility_enabled" "${acc_enabled:-not set}" "1" "Accessibility only runs when this switch is on."
      fi

      run_plan "Launcher setup" "Installs the launcher APKs, grants WRITE_SECURE_SETTINGS and adds the accessibility services."
      ;;
    notify)
      plan_reset
      local listeners
      listeners="$(get_setting secure enabled_notification_listeners)"
      case ":$listeners:" in
        *":$PROJ_NOTIFICATION:"*)
          info "Notification access is already enabled for Projectivy Launcher."
          return 0
          ;;
      esac
      plan_add notify "$PROJ_NOTIFICATION" "not enabled" "enabled" "Lets Projectivy read notifications. Only enable this if you want that."
      run_plan "Enable notification access" "Some Fire OS builds refuse this command. If so, enable it by hand on the TV."
      ;;
    *)
      fail "Unknown launcher action: $action (use list, pick, status, setup or notify)"
      ;;
  esac
}

# Downloads (when missing) and sets up one launcher from the catalog:
# the launcher APK, Home on Fire, the permission, and the accessibility services.
cmd_launcher_pick() {
  local id="${1:-}"
  if [ -z "$id" ]; then
    fail "Usage: firereplace.sh launcher pick <id>   (see: firereplace.sh launcher list)"
  fi
  local entry
  entry="$(catalog_line "$id" || true)"
  if [ -z "$entry" ] || [ "$id" = "homeonfire" ]; then
    fail "Unknown launcher: $id (see: firereplace.sh launcher list)"
  fi
  require_device
  local name pkg repo asset glob svc notif note
  IFS='|' read -r _id name pkg repo asset glob svc notif note <<EOF
$entry
EOF

  local apk hof installed disabled acc acc_enabled
  apk="$(ensure_launcher_apk "$id" || true)"
  if [ -z "$apk" ]; then
    fail "Could not get the APK for $name."
  fi
  hof="$(ensure_launcher_apk homeonfire || true)"
  installed="$(installed_packages)"
  disabled="$(disabled_packages)"
  acc="$(get_setting secure enabled_accessibility_services)"
  acc_enabled="$(get_setting secure accessibility_enabled)"

  plan_reset
  if printf '%s\n' "$installed" | grep -Fxq "$pkg"; then
    plan_add install "$apk" "installed (will be updated)" "installed" "Package $pkg."
  else
    plan_add install "$apk" "not installed" "installed" "Package $pkg."
  fi

  if [ -n "$hof" ]; then
    if printf '%s\n' "$installed" | grep -Fxq "$HOF_PKG"; then
      plan_add install "$hof" "installed (will be updated)" "installed" "Package $HOF_PKG."
    else
      plan_add install "$hof" "not installed" "installed" "Package $HOF_PKG."
    fi
    plan_add grant "$HOF_PKG" "not granted" "$HOF_PERMISSION" "Home on Fire needs this to redirect the Home button."
  else
    warn "Home on Fire could not be downloaded. The Home button redirect is skipped."
  fi

  # Additive accessibility merge: keep every existing service and add the missing ones.
  local current_raw proposed added="" comp
  current_raw="$acc"
  proposed="$current_raw"
  for comp in "$HOF_ACCESSIBILITY" "$svc"; do
    [ -z "$comp" ] && continue
    case ":$proposed:" in
      *":$comp:"*) ;;
      *) if [ -z "$proposed" ]; then proposed="$comp"; else proposed="$proposed:$comp"; fi; added="1" ;;
    esac
  done
  if [ "$added" = "1" ]; then
    plan_add accessibility "secure enabled_accessibility_services" "${current_raw:-none}" "$proposed" "Existing services are kept. Only missing ones are added."
  fi
  if [ "$acc_enabled" != "1" ]; then
    plan_add setting "secure accessibility_enabled" "${acc_enabled:-not set}" "1" "Accessibility only runs when this switch is on."
  fi

  local service_note=""
  if [ -n "$svc" ]; then service_note=" and $name's own accessibility service"; fi
  run_plan "Set up $name" "Installs $name and Home on Fire, grants the Home button permission and adds the accessibility services$service_note."
  if [ "$PLAN_FAILED" = "0" ] && [ "$DRY_RUN" != "1" ] && [ "$CFG_DRY_RUN" != "1" ]; then
    info ""
    info "Next on the TV: open $name once, then set Home on Fire to open it when the Home button is pressed."
  fi
}

cmd_download_adb() {
  if find_adb; then
    info "adb is already available: $ADB_BIN"
    return 0
  fi
  info "Downloading Android Platform Tools ..."
  if download_adb && find_adb; then
    ok "adb installed: $ADB_BIN"
    return 0
  fi
  fail "adb could not be downloaded. Download Platform Tools from Google and put them in a platform-tools folder next to this script."
}

cmd_settings() {
  require_device
  local action="${1:-list}" group="${2:-}"
  case "$action" in
    list)
      local groups="$ALL_GROUPS"
      if [ -n "$group" ]; then groups="$group"; fi
      local data line scope key name applied default confidence current state
      for group in $groups; do
        data="$(settings_data "$group")" || fail "Unknown group: $group (use animations, privacy, speed, dns, screensaver or usage-marketing)"
        info "[$group]"
        while IFS='|' read -r scope key name applied default confidence; do
          [ -z "$scope" ] && continue
          current="$(get_setting "$scope" "$key")"
          if [ "$current" = "$applied" ]; then state="applied"; else state="default/other"; fi
          if [ "$default" = "DELETE" ]; then revert_show="(delete)"; else revert_show="$default"; fi
          printf '  %-32s %-10s now=%-12s apply=%s revert=%s (%s)\n' "$name" "$state" "${current:-not set}" "$applied" "$revert_show" "$confidence"
        done <<EOF
$data
EOF
      done
      ;;
    apply|revert)
      [ -n "$group" ] || fail "Usage: firereplace.sh settings $action <group>"
      local mode="apply"
      [ "$action" = "revert" ] && mode="revert"
      local data line scope key name applied default confidence target current revert_show
      data="$(settings_data "$group")" || fail "Unknown group: $group (use animations, privacy, speed, dns, screensaver or usage-marketing)"
      plan_reset
      while IFS='|' read -r scope key name applied default confidence; do
        [ -z "$scope" ] && continue
        if [ "$mode" = "apply" ]; then target="$applied"; else target="$default"; fi
        current="$(get_setting "$scope" "$key")"
        if [ "$target" = "DELETE" ]; then
          [ -z "$current" ] && continue
          plan_add setting_delete "$scope $key" "$current" "(removed)" "Deletes the key. Fire OS uses its own default again."
          continue
        fi
        [ "$current" = "$target" ] && continue
        local note=""
        [ "$confidence" = "experimental" ] && note="Experimental setting. Not confirmed on the reference device."
        plan_add setting "$scope $key" "${current:-not set}" "$target" "$note"
      done <<EOF
$data
EOF
      if [ "$mode" = "apply" ]; then
        run_plan "Apply: $group" "Writes the applied value of every setting in the group."
      else
        run_plan "Revert: $group" "Returns every setting in the group to its Fire OS default."
      fi
      ;;
    *)
      fail "Unknown settings action: $action (use list, apply or revert)"
      ;;
  esac
}

# ---------------------------------------------------------------------------
# Backups
# ---------------------------------------------------------------------------

cmd_backup() {
  local action="${1:-list}" name="${2:-}"
  case "$action" in
    create)
      require_device
      local id dir
      id="$(date +%Y-%m-%d_%H%M%S)"
      dir="$BACKUP_DIR/$id"
      mkdir -p "$dir" || fail "Could not create $dir"
      adb_t shell getprop
      local props="$ADB_OUT"
      {
        printf 'serial=%s\n' "$SERIAL"
        printf 'created=%s\n' "$(date '+%Y-%m-%d %H:%M:%S')"
        printf 'model=%s\n' "$(printf '%s\n' "$props" | sed -n 's/^\[ro\.product\.model\]: \[\(.*\)\]$/\1/p' | head -1)"
        printf 'android=%s\n' "$(printf '%s\n' "$props" | sed -n 's/^\[ro\.build\.version\.release\]: \[\(.*\)\]$/\1/p' | head -1)"
        printf 'fireos=%s\n' "$(printf '%s\n' "$props" | sed -n 's/^\[ro\.build\.version\.name\]: \[\(.*\)\]$/\1/p' | head -1)"
        printf 'build=%s\n' "$(printf '%s\n' "$props" | sed -n 's/^\[ro\.build\.version\.incremental\]: \[\(.*\)\]$/\1/p' | head -1)"
      } > "$dir/device.conf"

      : > "$dir/settings.conf"
      local group data line scope key value
      for group in $ALL_GROUPS; do
        data="$(settings_data "$group")"
        while IFS='|' read -r scope key _rest; do
          [ -z "$scope" ] && continue
          value="$(get_setting "$scope" "$key")"
          [ -n "$value" ] && printf '%s %s %s\n' "$scope" "$key" "$value" >> "$dir/settings.conf"
        done <<EOF
$data
EOF
      done

      : > "$dir/packages.conf"
      local installed disabled pkg state
      installed="$(installed_packages)"
      disabled="$(disabled_packages)"
      for pkg in $VERIFIED_DEBLOAT $(tier_packages extra) $(tier_packages optional) $CORE_PROTECTED $FIREOS_PROTECTED; do
        state="$(debloat_state_label "$pkg" "$installed" "$disabled")"
        if [ "$state" != "not installed" ]; then
          if [ "$state" = "disabled" ]; then printf '%s disabled\n' "$pkg"; else printf '%s enabled\n' "$pkg"; fi >> "$dir/packages.conf"
        fi
      done

      ok "Backup saved to $dir"
      info "Saved $(grep -c . "$dir/settings.conf" || true) setting(s) and $(grep -c . "$dir/packages.conf" || true) package state(s)."
      ;;
    list)
      if [ ! -d "$BACKUP_DIR" ] || [ -z "$(ls -1 "$BACKUP_DIR" 2>/dev/null)" ]; then
        info "No backups yet."
        return 0
      fi
      local dir
      for dir in $(ls -1 "$BACKUP_DIR" | sort -r); do
        local d="$BACKUP_DIR/$dir"
        [ -d "$d" ] || continue
        local model
        model="$(sed -n 's/^model=//p' "$d/device.conf" 2>/dev/null | head -1)"
        info "  $dir  ${model:-unknown device}  $(grep -c . "$d/settings.conf" 2>/dev/null || echo 0) settings, $(grep -c . "$d/packages.conf" 2>/dev/null || echo 0) packages"
      done
      ;;
    restore)
      require_device
      if [ ! -d "$BACKUP_DIR" ]; then fail "No backups found in $BACKUP_DIR"; fi
      if [ -z "$name" ]; then
        name="$(ls -1 "$BACKUP_DIR" | sort -r | head -1)"
        [ -n "$name" ] || fail "No backups found in $BACKUP_DIR"
      fi
      local dir="$BACKUP_DIR/$name"
      [ -d "$dir" ] || fail "Backup not found: $name"
      plan_reset
      local scope key value kind label current pkg state installed disabled
      installed="$(installed_packages)"
      disabled="$(disabled_packages)"
      if [ -f "$dir/settings.conf" ]; then
        while read -r scope key value; do
          [ -z "$scope" ] && continue
          current="$(get_setting "$scope" "$key")"
          [ "$current" = "$value" ] && continue
          plan_add setting "$scope $key" "${current:-not set}" "$value" "Restored from backup $name."
        done < "$dir/settings.conf"
      fi
      if [ -f "$dir/packages.conf" ]; then
        while read -r pkg state; do
          [ -z "$pkg" ] && continue
          local cur
          cur="$(debloat_state_label "$pkg" "$installed" "$disabled")"
          if [ "$state" = "enabled" ] && [ "$cur" = "disabled" ]; then
            plan_add enable "$pkg" "disabled" "enabled" "Restored from backup $name."
          elif [ "$state" = "disabled" ] && [ "$cur" = "enabled" ]; then
            if is_guarded "$pkg"; then
              warn "Skipped protected package $pkg from the backup."
            else
              plan_add disable "$pkg" "enabled" "disabled" "Restored from backup $name."
            fi
          fi
        done < "$dir/packages.conf"
      fi
      run_plan "Restore backup $name" "Returns the settings and package states recorded in the backup."
      ;;
    *)
      fail "Unknown backup action: $action (use create, list or restore)"
      ;;
  esac
}

cmd_reboot() {
  require_device
  plan_reset
  plan_add reboot "$SERIAL" "running" "rebooting" "The TV restarts immediately."
  run_plan "Reboot the Fire TV" "The TV restarts and FireReplace disconnects."
  if [ "$PLAN_FAILED" = "0" ] && [ "$DRY_RUN" != "1" ] && [ "$CFG_DRY_RUN" != "1" ]; then
    CFG_LAST_SERIAL=""
    config_save
  fi
}

# ---------------------------------------------------------------------------
# Speed
# ---------------------------------------------------------------------------

speed_process_count() {
  local out count
  adb_t shell ps -A
  out="$ADB_OUT"
  if [ "$ADB_RC" -ne 0 ] || [ -z "$out" ]; then
    adb_t shell ps
    out="$ADB_OUT"
  fi
  count="$(printf '%s\n' "$out" | awk 'NF > 0 && $1 != "USER" && $1 != "user"' | wc -l | tr -d ' ')"
  printf '%s' "$count"
}

speed_mem_kb() {
  adb_t shell cat /proc/meminfo
  printf '%s\n' "$ADB_OUT" | awk -v k="$1" '$1 == k":" { print $2; exit }'
}

cmd_speed_report() {
  require_device
  local procs memtotal memavail installed disabled pkg tier total off
  local model fireos
  adb_t shell getprop ro.product.model; model="$ADB_OUT"
  adb_t shell getprop ro.build.version.name; fireos="$ADB_OUT"
  procs="$(speed_process_count)"
  memtotal="$(speed_mem_kb MemTotal)"
  memavail="$(speed_mem_kb MemAvailable)"
  [ -n "$memavail" ] || memavail="$(speed_mem_kb MemFree)"

  info "Speed report"
  info "  Device: ${model:-unknown} ($(printf '%s' "${fireos:-unknown}" | sed 's/^Fire OS //'))"
  info "  Running processes: ${procs:-unknown}"
  if [ -n "$memtotal" ] && [ -n "$memavail" ]; then
    info "  Memory: $((memavail / 1024)) MB available of $((memtotal / 1024)) MB"
  fi

  installed="$(installed_packages)"
  disabled="$(disabled_packages)"
  info ""
  info "  Packages from the FireReplace lists"
  for tier in verified extra optional; do
    total=0; off=0
    for pkg in $(tier_packages "$tier"); do
      if printf '%s\n' "$installed" | grep -Fxq "$pkg"; then
        total=$((total + 1))
        if printf '%s\n' "$disabled" | grep -Fxq "$pkg"; then off=$((off + 1)); fi
      fi
    done
    case "$tier" in
      verified) printf '    %-20s %s of %s disabled  (safe, verified)\n' "Verified" "$off" "$total" ;;
      extra) printf '    %-20s %s of %s disabled  (safe, no feature lost)\n' "Extra safe" "$off" "$total" ;;
      optional) printf '    %-20s %s of %s disabled  (turns off a feature)\n' "Optional" "$off" "$total" ;;
    esac
  done

  info ""
  info "  Speed settings"
  for tier in animations speed; do
    local data scope key name applied default confidence current napplied=0 ntotal=0
    data="$(settings_data "$tier")"
    while IFS='|' read -r scope key name applied default confidence; do
      [ -z "$scope" ] && continue
      ntotal=$((ntotal + 1))
      current="$(get_setting "$scope" "$key")"
      if [ "$current" = "$applied" ]; then napplied=$((napplied + 1)); fi
    done <<EOF
$data
EOF
    if [ "$napplied" = "$ntotal" ]; then state="applied"; elif [ "$napplied" = "0" ]; then state="default"; else state="partly applied ($napplied of $ntotal)"; fi
    printf '    %-20s %s\n' "$tier" "$state"
  done

  info ""
  info "  Run 'speed boost' to disable the safe packages and apply the speed settings."
  info "  Run 'speed boost max' to also turn off optional apps."
  info "  A restart frees the most memory. 'speed free' stops background apps now."
}

cmd_speed_free() {
  require_device
  plan_reset
  plan_add killall "background processes" "running" "stopped" "Stops background apps now. They start again as you use the TV."
  run_plan "Free memory now" "Asks Android to stop background processes. No app is uninstalled or disabled."
}

cmd_speed_boost() {
  local profile="${1:-safe}"
  case "$profile" in safe|max) ;; *) fail "Unknown profile: $profile (use safe or max)" ;; esac
  require_device
  local installed disabled pkg tier group data scope key name applied default confidence current note
  installed="$(installed_packages)"
  disabled="$(disabled_packages)"
  plan_reset
  for tier in verified extra optional; do
    if [ "$tier" = "optional" ] && [ "$profile" != "max" ]; then continue; fi
    for pkg in $(tier_packages "$tier"); do
      if printf '%s\n' "$installed" | grep -Fxq "$pkg" && ! printf '%s\n' "$disabled" | grep -Fxq "$pkg" && ! is_refused "$pkg"; then
        note=""
        if [ "$tier" != "verified" ]; then note="$(tier_note "$pkg")"; fi
        if [ "$tier" = "optional" ]; then note="Turns off: $note"; fi
        plan_add disable "$pkg" "enabled" "disabled" "$note"
      fi
    done
  done
  for group in animations speed; do
    data="$(settings_data "$group")"
    while IFS='|' read -r scope key name applied default confidence; do
      [ -z "$scope" ] && continue
      current="$(get_setting "$scope" "$key")"
      [ "$current" = "$applied" ] && continue
      plan_add setting "$scope $key" "${current:-not set}" "$applied" "$name. Experimental setting, not confirmed on the reference device."
    done <<EOF
$data
EOF
  done
  plan_add killall "background processes" "running" "stopped" "Stops background apps now. They start again as you use the TV."
  if [ "$profile" = "max" ]; then
    run_plan "Max speed boost (with optional apps)" "Disables all safe and optional packages, applies the animation and process-limit settings, and stops background apps now."
  else
    run_plan "Max speed boost (safe)" "Disables verified and extra safe packages, applies the animation and process-limit settings, and stops background apps now."
  fi
}

cmd_speed() {
  local action="${1:-report}" profile="${2:-safe}"
  case "$action" in
    report|status) cmd_speed_report ;;
    boost) cmd_speed_boost "$profile" ;;
    free|kill) cmd_speed_free ;;
    *) fail "Unknown speed action: $action (use report, boost [max] or free)" ;;
  esac
}

# ---------------------------------------------------------------------------
# Private DNS and cache
# ---------------------------------------------------------------------------

cmd_dns() {
  local action="${1:-show}" host="${2:-}"
  require_device
  local mcur scur
  case "$action" in
    show)
      mcur="$(get_setting global private_dns_mode)"
      scur="$(get_setting global private_dns_specifier)"
      info "Private DNS"
      info "  Mode:   ${mcur:-not set (Fire OS default)}"
      info "  Server: ${scur:-not set}"
      info ""
      info "  Known filter hosts:"
      info "    dns.adguard-dns.com          AdGuard DNS (blocks ads and trackers)"
      info "    family.adguard-dns.com       AdGuard Family DNS (also blocks adult content)"
      info "    dns.quad9.net                Quad9 (blocks malware)"
      ;;
    set)
      if [ -z "$host" ]; then fail "Usage: firereplace.sh dns set <host>  (for example dns.adguard-dns.com)"; fi
      case "$host" in *[!A-Za-z0-9.-]*) fail "'$host' is not a host name." ;; esac
      plan_reset
      mcur="$(get_setting global private_dns_mode)"
      scur="$(get_setting global private_dns_specifier)"
      [ "$mcur" = "hostname" ] || plan_add setting "global private_dns_mode" "${mcur:-not set}" "hostname" "Private DNS uses DNS over TLS."
      [ "$scur" = "$host" ] || plan_add setting "global private_dns_specifier" "${scur:-not set}" "$host" "Every DNS lookup goes to this server."
      run_plan "Private DNS: $host" "Ad and tracker domains are blocked for the whole TV. Apps and the Appstore still work. Turn it off with: firereplace.sh dns off"
      ;;
    off|auto)
      plan_reset
      mcur="$(get_setting global private_dns_mode)"
      scur="$(get_setting global private_dns_specifier)"
      if [ -n "$mcur" ]; then plan_add setting_delete "global private_dns_mode" "$mcur" "(removed)" "Fire OS uses its default again."; fi
      if [ -n "$scur" ]; then plan_add setting_delete "global private_dns_specifier" "$scur" "(removed)" "Fire OS uses its default again."; fi
      run_plan "Private DNS off" "Deletes the Private DNS keys so Fire OS uses the network DNS again."
      ;;
    *)
      fail "Unknown dns action: $action (use show, set <host> or off)"
      ;;
  esac
}

cmd_cache() {
  local action="${1:-clear}"
  case "$action" in
    clear) ;;
    *) fail "Unknown cache action: $action (use clear)" ;;
  esac
  require_device
  plan_reset
  plan_add trimcache "app caches" "used" "cleared" "Frees cached files only. No app is removed and no login or setting is lost."
  run_plan "Clear app caches" "Runs pm trim-caches. Android removes cache files and keeps app data."
}

cmd_known() {
  if [ -z "$CFG_KNOWN_IPS" ]; then
    info "No saved Fire TV IPs yet. Connect once with: firereplace.sh connect <ip>"
    return 0
  fi
  info "Saved Fire TV IPs (newest first)"
  local i=0 item
  local IFS=','
  for item in $CFG_KNOWN_IPS; do
    i=$((i + 1))
    if [ "$item" = "$CFG_LAST_IP" ]; then
      printf '  [%s] %-18s last connected\n' "$i" "$item"
    else
      printf '  [%s] %s\n' "$i" "$item"
    fi
  done
}

# ---------------------------------------------------------------------------
# Presets (pre-made bundles)
# ---------------------------------------------------------------------------

PRESET_NAMES="speed-safe speed-max privacy full"

preset_info() {
  case "$1" in
    speed-safe) printf '%s' "Speed (safe)|Disable verified and extra safe packages, set animations to 0, apply the speed limits and stop background apps." ;;
    speed-max)  printf '%s' "Speed (max)|Same as Speed (safe), and also disable optional apps (Alexa, Kids, Silk, Live TV, updates)." ;;
    privacy)    printf '%s' "Privacy|Apply the privacy settings and disable telemetry and ad packages." ;;
    full)       printf '%s' "Full clean|All listed packages, all setting groups and stop background apps." ;;
    *) return 1 ;;
  esac
}

preset_packages() {
  case "$1" in
    speed-safe) printf '%s' "verified extra" ;;
    speed-max)  printf '%s' "verified extra optional" ;;
    privacy)    printf '%s' "verified extra" ;;
    full)       printf '%s' "verified extra optional" ;;
  esac
}

preset_groups() {
  case "$1" in
    speed-safe) printf '%s' "animations speed" ;;
    speed-max)  printf '%s' "animations speed" ;;
    privacy)    printf '%s' "privacy" ;;
    full)       printf '%s' "animations privacy speed screensaver usage-marketing" ;;
  esac
}

preset_kill() {
  case "$1" in
    speed-safe|speed-max|full) return 0 ;;
  esac
  return 1
}

cmd_preset() {
  local action="${1:-list}" name="${2:-}" n title desc title_desc
  case "$action" in
    list)
      info "Presets"
      for n in $PRESET_NAMES; do
        title_desc="$(preset_info "$n")"
        printf '  %-12s %s\n' "$n" "${title_desc#*|}"
      done
      info ""
      info "Apply one with: firereplace.sh preset apply <name>"
      ;;
    apply)
      if [ -z "$name" ]; then
        fail "Usage: firereplace.sh preset apply <name>  (see: firereplace.sh preset list)"
      fi
      title_desc="$(preset_info "$name")" || fail "Unknown preset: $name (see: firereplace.sh preset list)"
      require_device
      local installed disabled tier group data scope key sname applied default confidence current note pkg
      installed="$(installed_packages)"
      disabled="$(disabled_packages)"
      plan_reset
      for tier in $(preset_packages "$name"); do
        for pkg in $(tier_packages "$tier"); do
          if printf '%s\n' "$installed" | grep -Fxq "$pkg" && ! printf '%s\n' "$disabled" | grep -Fxq "$pkg" && ! is_refused "$pkg"; then
            note=""
            if [ "$tier" != "verified" ]; then note="$(tier_note "$pkg")"; fi
            if [ "$tier" = "optional" ]; then note="Turns off: $note"; fi
            plan_add disable "$pkg" "enabled" "disabled" "$note"
          fi
        done
      done
      for group in $(preset_groups "$name"); do
        data="$(settings_data "$group")"
        while IFS='|' read -r scope key sname applied default confidence; do
          [ -z "$scope" ] && continue
          current="$(get_setting "$scope" "$key")"
          [ "$current" = "$applied" ] && continue
          note="$sname."
          if [ "$confidence" = "experimental" ]; then note="$sname. Experimental setting, not confirmed on the reference device."; fi
          plan_add setting "$scope $key" "${current:-not set}" "$applied" "$note"
        done <<EOF
$data
EOF
      done
      if preset_kill "$name"; then
        plan_add killall "background processes" "running" "stopped" "Stops background apps now. They start again as you use the TV."
      fi
      run_plan "Preset: ${title_desc%%|*}" "${title_desc#*|}"
      ;;
    *)
      fail "Unknown preset action: $action (use list or apply <name>)"
      ;;
  esac
}

cmd_config() {
  local action="${1:-show}" key="${2:-}" value="${3:-}"
  case "$action" in
    show)
      info "Config file: $CONFIG_FILE"
      info "platform_tools_dir=$CFG_PLATFORM_TOOLS_DIR"
      info "apk_dir=$CFG_APK_DIR"
      info "dry_run=$CFG_DRY_RUN"
      info "port=$CFG_PORT"
      info "connect_timeout=$CFG_CONNECT_TIMEOUT"
      info "command_timeout=$CFG_COMMAND_TIMEOUT"
      info "last_ip=$CFG_LAST_IP"
      info "last_serial=$CFG_LAST_SERIAL"
      info "refused_packages=$CFG_REFUSED"
      info "known_ips=$CFG_KNOWN_IPS"
      ;;
    set)
      [ -n "$key" ] || fail "Usage: firereplace.sh config set <key> <value>"
      case "$key" in
        platform_tools_dir) CFG_PLATFORM_TOOLS_DIR="$value" ;;
        apk_dir) CFG_APK_DIR="$value" ;;
        dry_run)
          case "$value" in 1|on|true|yes) CFG_DRY_RUN="1" ;; 0|off|false|no) CFG_DRY_RUN="0" ;; *) fail "dry_run takes 0 or 1" ;; esac
          ;;
        port)
          case "$value" in ''|*[!0-9]*) fail "port must be a number" ;; esac
          CFG_PORT="$value"
          ;;
        connect_timeout) CFG_CONNECT_TIMEOUT="$value" ;;
        command_timeout) CFG_COMMAND_TIMEOUT="$value" ;;
        last_ip) CFG_LAST_IP="$value" ;;
        last_serial) CFG_LAST_SERIAL="$value" ;;
        refused_packages) CFG_REFUSED="$value" ;;
        known_ips) CFG_KNOWN_IPS="$value" ;;
        *) fail "Unknown config key: $key" ;;
      esac
      config_save || exit 1
      ok "Saved $key=$value"
      ;;
    *)
      fail "Unknown config action: $action (use show or set)"
      ;;
  esac
}

# ---------------------------------------------------------------------------
# Interactive menu
# ---------------------------------------------------------------------------

menu_clear() {
  if [ -t 1 ]; then
    printf '\033[2J\033[H'
  fi
}

menu_rule() {
  printf '%s--------------------------------------------------------------%s\n' "$C_CYAN" "$C_RESET"
}

menu_header() {
  local device="${CFG_LAST_SERIAL:-not connected}"
  local dry="off"
  if [ "$CFG_DRY_RUN" = "1" ]; then dry="ON - nothing is sent to the TV"; fi
  menu_rule
  printf '  %sFireReplace %s%s  -  Fire TV over ADB\n' "$C_BOLD" "$VERSION" "$C_RESET"
  printf '  %sDevice:%s %-26s %sDry run:%s %s\n' "$C_DIM" "$C_RESET" "$device" "$C_DIM" "$C_RESET" "$dry"
  menu_rule
}

menu_item() {
  printf '  %s[%s]%s %s%-20s%s %s%s%s\n' "$C_CYAN" "$1" "$C_RESET" "$C_BOLD" "$2" "$C_RESET" "$C_DIM" "$3" "$C_RESET"
}

menu_prompt() {
  printf '\n%sSelect:%s ' "$C_BOLD" "$C_RESET"
  if ! read -r MENU_CHOICE; then
    MENU_CHOICE=""
    return 1
  fi
  return 0
}

menu_pause() {
  printf '\n%spress Enter to go back%s' "$C_DIM" "$C_RESET"
  read -r _menu_dummy || true
  printf '\n'
}

# Runs one action in a sub-shell so a failure never closes the menu.
menu_do() {
  local rc=0
  ( "$@" ) || rc=$?
  config_load
  if [ -z "$SERIAL_OPT" ]; then
    SERIAL="$CFG_LAST_SERIAL"
  fi
  if [ "$rc" -ne 0 ]; then
    printf '\n%sthe last action did not finish (exit code %s).%s\n' "$C_YELLOW" "$rc" "$C_RESET"
  fi
  return 0
}

menu_connection() {
  local ip
  while :; do
    menu_clear; menu_header
    printf '\n  %sConnection%s\n\n' "$C_BOLD" "$C_RESET"
    menu_item 1 "Connect" "Connect to a Fire TV by IP address"
    menu_item 2 "Disconnect" "Disconnect from the current Fire TV"
    menu_item 3 "Devices" "List ADB devices"
    menu_item 4 "Setup check" "Check adb, the device and the APK files"
    menu_item 5 "Download adb" "Download Android Platform Tools for this computer"
    menu_item 6 "Saved TVs" "Connect to a Fire TV IP you used before"
    menu_item 0 "Back" "Return to the main menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      1) if [ -n "$CFG_LAST_IP" ]; then
           printf '\n  Fire TV IP address (Enter = saved %s): ' "$CFG_LAST_IP"
         else
           printf '\n  Fire TV IP address: '
         fi
         read -r ip || ip=""
         if [ -z "$ip" ] && [ -n "$CFG_LAST_IP" ]; then menu_do cmd_connect
         elif [ -z "$ip" ]; then warn "No IP address entered."
         else menu_do cmd_connect "$ip"; fi ;;
      2) menu_do cmd_disconnect ;;
      3) menu_do cmd_devices ;;
      4) menu_do cmd_doctor ;;
      5) menu_do cmd_download_adb ;;
      6) menu_known ;;
      0) return ;;
      *) continue ;;
    esac
    menu_pause
  done
}

menu_known() {
  local arr=() item mark i pick
  while :; do
    menu_clear; menu_header
    printf '\n  %sSaved TVs%s  -  the IPs FireReplace remembers\n\n' "$C_BOLD" "$C_RESET"
    if [ -z "$CFG_KNOWN_IPS" ]; then
      info "  No saved IPs yet. Connect once and it is remembered."
      menu_pause
      return
    fi
    i=0
    local IFS=','
    for item in $CFG_KNOWN_IPS; do
      arr[${#arr[@]}]="$item"
      i=$((i + 1))
      mark="Connect"
      [ "$item" = "$CFG_LAST_IP" ] && mark="Connect (last connected)"
      menu_item "$i" "$item" "$mark"
    done
    menu_item 0 "Back" "Return to the Connection menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      0) return ;;
      ''|*[!0-9]*) continue ;;
    esac
    if [ "$MENU_CHOICE" -ge 1 ] && [ "$MENU_CHOICE" -le "${#arr[@]}" ]; then
      pick="${arr[$((MENU_CHOICE - 1))]}"
      menu_clear; menu_header; info ""
      menu_do cmd_connect "$pick"
      menu_pause
    fi
  done
}

menu_debloat() {
  local pkg
  while :; do
    menu_clear; menu_header
    printf '\n  %sDebloat%s  -  packages are disabled for user 0, never uninstalled\n\n' "$C_BOLD" "$C_RESET"
    menu_item 1 "Show list" "Verified, extra safe, optional and protected packages"
    menu_item 2 "Disable verified" "Disable every verified package present and enabled"
    menu_item 3 "Disable extra safe" "Disable extra packages that lose no feature"
    menu_item 4 "Disable optional" "Turn off optional apps (Alexa, Kids, Silk, Live TV...)"
    menu_item 5 "Enable all" "Re-enable every disabled package in the lists"
    menu_item 6 "Disable one" "Disable one package by name"
    menu_item 7 "Enable one" "Enable one package by name"
    menu_item 0 "Back" "Return to the main menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      1) menu_do cmd_debloat list ;;
      2) menu_do cmd_debloat disable ;;
      3) menu_do cmd_debloat extra ;;
      4) menu_do cmd_debloat optional ;;
      5) menu_do cmd_debloat enable-all ;;
      6) printf '\n  Package name: '; read -r pkg || pkg=""
         if [ -n "$pkg" ]; then menu_do cmd_disable_one "$pkg"; else warn "No package name entered."; fi ;;
      7) printf '\n  Package name: '; read -r pkg || pkg=""
         if [ -n "$pkg" ]; then menu_do cmd_enable_one "$pkg"; else warn "No package name entered."; fi ;;
      0) return ;;
      *) continue ;;
    esac
    menu_pause
  done
}

menu_launcher_pick() {
  local ids=() names=() notes=() id name pkg repo asset glob acc notif note i pick total
  while IFS='|' read -r id name pkg repo asset glob acc notif note; do
    [ -z "$id" ] && continue
    [ "$id" = "homeonfire" ] && continue
    ids[${#ids[@]}]="$id"
    names[${#names[@]}]="$name"
    notes[${#notes[@]}]="$note"
  done <<EOF
$LAUNCHER_CATALOG
EOF
  total="${#ids[@]}"
  while :; do
    menu_clear; menu_header
    printf '\n  %sPick your launcher%s  -  the APK is downloaded, installed and set up for you\n\n' "$C_BOLD" "$C_RESET"
    i=0
    while [ "$i" -lt "$total" ]; do
      menu_item "$((i + 1))" "${names[$i]}" "${notes[$i]}"
      i=$((i + 1))
    done
    menu_item 0 "Back" "Return to the Launcher menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      0) return ;;
      ''|*[!0-9]*) continue ;;
    esac
    if [ "$MENU_CHOICE" -ge 1 ] && [ "$MENU_CHOICE" -le "$total" ]; then
      pick="${ids[$((MENU_CHOICE - 1))]}"
      menu_clear; menu_header; info ""
      menu_do cmd_launcher_pick "$pick"
      menu_pause
    fi
  done
}

menu_launcher() {
  while :; do
    menu_clear; menu_header
    printf '\n  %sLauncher%s  -  replace the Fire TV home screen\n\n' "$C_BOLD" "$C_RESET"
    menu_item 1 "Pick your launcher" "Choose from known launchers. Download and setup is automatic"
    menu_item 2 "Show status" "Apps, APK files, accessibility and notification access"
    menu_item 3 "Run setup" "Home on Fire + Projectivy Launcher (downloads if missing)"
    menu_item 4 "Notification access" "Allow Projectivy to read notifications"
    menu_item 0 "Back" "Return to the main menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      1) menu_launcher_pick ;;
      2) menu_do cmd_launcher status ;;
      3) menu_do cmd_launcher setup ;;
      4) menu_do cmd_launcher notify ;;
      0) return ;;
      *) continue ;;
    esac
    menu_pause
  done
}

menu_tuning() {
  while :; do
    menu_clear; menu_header
    printf '\n  %sPerformance and privacy%s\n\n' "$C_BOLD" "$C_RESET"
    menu_item 1 "Show settings" "All settings with their current values"
    menu_item 2 "Animations on" "Set the three animation scales to 0 (verified)"
    menu_item 3 "Animations off" "Return the animation scales to 1"
    menu_item 4 "Privacy on" "Apply the verified privacy and ads settings"
    menu_item 5 "Privacy off" "Return the privacy settings to defaults"
    printf '\n  %sExperimental (not confirmed on the reference device)%s\n\n' "$C_DIM" "$C_RESET"
    menu_item 6 "Screensaver off" "Disable the system screen saver keys"
    menu_item 7 "Screensaver on" "Return the screen saver keys to defaults"
    menu_item 8 "Usage off" "Disable extra usage and marketing keys"
    menu_item 9 "Usage on" "Return extra usage and marketing keys to defaults"
    menu_item 10 "Process limits on" "Cap cached background apps and do not keep activities"
    menu_item 11 "Process limits off" "Delete the speed keys so Fire OS uses its defaults"
    menu_item 0 "Back" "Return to the main menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      1) menu_do cmd_settings list ;;
      2) menu_do cmd_settings apply animations ;;
      3) menu_do cmd_settings revert animations ;;
      4) menu_do cmd_settings apply privacy ;;
      5) menu_do cmd_settings revert privacy ;;
      6) menu_do cmd_settings apply screensaver ;;
      7) menu_do cmd_settings revert screensaver ;;
      8) menu_do cmd_settings apply usage-marketing ;;
      9) menu_do cmd_settings revert usage-marketing ;;
      10) menu_do cmd_settings apply speed ;;
      11) menu_do cmd_settings revert speed ;;
      0) return ;;
      *) continue ;;
    esac
    menu_pause
  done
}

menu_packages() {
  local search file apkdir apk
  while :; do
    menu_clear; menu_header
    printf '\n  %sPackages%s\n\n' "$C_BOLD" "$C_RESET"
    menu_item 1 "List installed" "All installed packages"
    menu_item 2 "List disabled" "Only disabled packages"
    menu_item 3 "Search" "Find packages by name text"
    menu_item 4 "Install APK" "Install an APK from the apks folder or a path"
    menu_item 5 "Disable one" "Disable one package by name"
    menu_item 6 "Enable one" "Enable one package by name"
    menu_item 0 "Back" "Return to the main menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      1) menu_do cmd_packages all ;;
      2) menu_do cmd_packages disabled ;;
      3) printf '\n  Name contains: '; read -r search || search=""
         menu_do cmd_packages all "$search" ;;
      4) apkdir="$(apk_dir)"
         if [ -n "$apkdir" ]; then
           info ""
           info "  APK files in $apkdir:"
           ls -1 "$apkdir"/*.apk 2>/dev/null | while IFS= read -r apk; do info "    $(basename "$apk")"; done
         else
           warn "No apks folder found. Create an apks folder next to this script."
         fi
         printf '\n  APK file name or path: '; read -r file || file=""
         if [ -z "$file" ]; then
           warn "No file entered."
         elif [ -f "$file" ]; then
           menu_do cmd_install "$file"
         elif [ -n "$apkdir" ] && [ -f "$apkdir/$file" ]; then
           menu_do cmd_install "$apkdir/$file"
         else
           warn "File not found: $file"
         fi ;;
      5) printf '\n  Package name: '; read -r apk || apk=""
         if [ -n "$apk" ]; then menu_do cmd_disable_one "$apk"; else warn "No package name entered."; fi ;;
      6) printf '\n  Package name: '; read -r apk || apk=""
         if [ -n "$apk" ]; then menu_do cmd_enable_one "$apk"; else warn "No package name entered."; fi ;;
      0) return ;;
      *) continue ;;
    esac
    menu_pause
  done
}

menu_backups() {
  local name
  while :; do
    menu_clear; menu_header
    printf '\n  %sBackups%s  -  settings and package states saved next to this script\n\n' "$C_BOLD" "$C_RESET"
    menu_item 1 "Create backup" "Save the current settings and package states"
    menu_item 2 "List backups" "Show saved backups, newest first"
    menu_item 3 "Restore backup" "Return the TV to a saved backup"
    menu_item 0 "Back" "Return to the main menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      1) menu_do cmd_backup create ;;
      2) menu_do cmd_backup list ;;
      3) info ""; info "  Saved backups:"; ls -1 "$BACKUP_DIR" 2>/dev/null | sort -r | while IFS= read -r name; do info "    $name"; done
         printf '\n  Backup name (empty = newest): '; read -r name || name=""
         menu_do cmd_backup restore "$name" ;;
      0) return ;;
      *) continue ;;
    esac
    menu_pause
  done
}

menu_config() {
  local value
  while :; do
    menu_clear; menu_header
    printf '\n  %sSettings%s  -  FireReplace preferences, nothing here changes the TV\n\n' "$C_BOLD" "$C_RESET"
    menu_item 1 "Show config" "Show all saved preferences"
    menu_item 2 "Platform tools" "Set the folder that holds adb"
    menu_item 3 "APK folder" "Set the folder that holds the launcher APKs"
    if [ "$CFG_DRY_RUN" = "1" ]; then
      menu_item 4 "Dry run: ON" "Turn dry run off"
    else
      menu_item 4 "Dry run: off" "Turn dry run on"
    fi
    menu_item 5 "ADB port" "Set the default ADB port (normally 5555)"
    menu_item 0 "Back" "Return to the main menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      1) menu_do cmd_config show ;;
      2) printf '\n  Folder: '; read -r value || value=""
         if [ -n "$value" ]; then menu_do cmd_config set platform_tools_dir "$value"; else warn "Nothing entered."; fi ;;
      3) printf '\n  Folder: '; read -r value || value=""
         if [ -n "$value" ]; then menu_do cmd_config set apk_dir "$value"; else warn "Nothing entered."; fi ;;
      4) if [ "$CFG_DRY_RUN" = "1" ]; then menu_do cmd_config set dry_run 0; else menu_do cmd_config set dry_run 1; fi ;;
      5) printf '\n  Port: '; read -r value || value=""
         if [ -n "$value" ]; then menu_do cmd_config set port "$value"; else warn "Nothing entered."; fi ;;
      0) return ;;
      *) continue ;;
    esac
    menu_pause
  done
}

menu_speed() {
  while :; do
    menu_clear; menu_header
    printf '\n  %sSpeed%s  -  fewer background apps, fewer processes\n\n' "$C_BOLD" "$C_RESET"
    menu_item 1 "Speed report" "Running processes, memory and what is still enabled"
    menu_item 2 "Max speed (safe)" "Safe packages, animations, process limits, stop background apps"
    menu_item 3 "Max speed + apps" "Same, and also turn off optional apps (Alexa, Kids, Silk, Live TV)"
    menu_item 4 "Free memory now" "Stop background apps now (am kill-all)"
    menu_item 5 "Pick packages" "Open the Debloat menu to choose single packages"
    menu_item 6 "Private DNS" "Block ads and trackers for the whole TV (AdGuard, Quad9 or custom)"
    menu_item 7 "Clear app caches" "Free cached files without touching app data"
    menu_item 0 "Back" "Return to the main menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      1) menu_clear; menu_header; info ""; menu_do cmd_speed report ;;
      2) menu_clear; menu_header; info ""; menu_do cmd_speed boost safe ;;
      3) menu_clear; menu_header; info ""; menu_do cmd_speed boost max ;;
      4) menu_clear; menu_header; info ""; menu_do cmd_speed free ;;
      5) menu_debloat ;;
      6) menu_dns ;;
      7) menu_clear; menu_header; info ""; menu_do cmd_cache clear ;;
      0) return ;;
      *) continue ;;
    esac
    menu_pause
  done
}

menu_dns() {
  local host
  while :; do
    menu_clear; menu_header
    printf '\n  %sPrivate DNS%s  -  blocks ad and tracker domains for the whole TV\n\n' "$C_BOLD" "$C_RESET"
    menu_item 1 "Show status" "Current Private DNS mode and server"
    menu_item 2 "AdGuard DNS" "Blocks ads and trackers (dns.adguard-dns.com)"
    menu_item 3 "AdGuard Family" "Also blocks adult content (family.adguard-dns.com)"
    menu_item 4 "Quad9" "Blocks malware (dns.quad9.net)"
    menu_item 5 "Custom host" "Enter your own DNS-over-TLS host name"
    menu_item 6 "Turn off" "Use the network DNS again"
    menu_item 0 "Back" "Return to the Speed menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      1) menu_clear; menu_header; info ""; menu_do cmd_dns show ;;
      2) menu_clear; menu_header; info ""; menu_do cmd_dns set dns.adguard-dns.com ;;
      3) menu_clear; menu_header; info ""; menu_do cmd_dns set family.adguard-dns.com ;;
      4) menu_clear; menu_header; info ""; menu_do cmd_dns set dns.quad9.net ;;
      5) printf '\n  DNS-over-TLS host: '; read -r host || host=""
         if [ -n "$host" ]; then menu_clear; menu_header; info ""; menu_do cmd_dns set "$host"; else warn "Nothing entered."; fi ;;
      6) menu_clear; menu_header; info ""; menu_do cmd_dns off ;;
      0) return ;;
      *) continue ;;
    esac
    menu_pause
  done
}

menu_presets() {
  local ids=() descs=() id desc i total pick
  for id in $PRESET_NAMES; do
    desc="$(preset_info "$id")"
    ids[${#ids[@]}]="$id"
    descs[${#descs[@]}]="${desc#*|}"
  done
  total="${#ids[@]}"
  while :; do
    menu_clear; menu_header
    printf '\n  %sPresets%s  -  pre-made bundles. Every change is shown first, then you confirm\n\n' "$C_BOLD" "$C_RESET"
    i=0
    while [ "$i" -lt "$total" ]; do
      menu_item "$((i + 1))" "${ids[$i]}" "${descs[$i]}"
      i=$((i + 1))
    done
    menu_item 0 "Back" "Return to the main menu"
    menu_prompt || return
    case "$MENU_CHOICE" in
      0) return ;;
      ''|*[!0-9]*) continue ;;
    esac
    if [ "$MENU_CHOICE" -ge 1 ] && [ "$MENU_CHOICE" -le "$total" ]; then
      pick="${ids[$((MENU_CHOICE - 1))]}"
      menu_clear; menu_header; info ""
      menu_do cmd_preset apply "$pick"
      menu_pause
    fi
  done
}

interactive_menu() {
  while :; do
    menu_clear; menu_header
    printf '\n'
    menu_item 1 "Dashboard" "Device, speed, settings and launcher summary"
    menu_item 2 "Connection" "Connect, disconnect, devices, setup check"
    menu_item 3 "Speed" "Speed report, max speed boost, free memory now"
    menu_item 4 "Presets" "Pre-made bundles: speed, privacy, full clean"
    menu_item 5 "Debloat" "Show, disable and enable Amazon packages"
    menu_item 6 "Launcher" "Pick a launcher, Home on Fire and Projectivy"
    menu_item 7 "Performance/Privacy" "Animations, privacy and experimental keys"
    menu_item 8 "Packages" "List, search, install, disable and enable"
    menu_item 9 "Backups" "Create, list and restore backups"
    menu_item 10 "Settings" "Folders, dry run and ADB port"
    menu_item 11 "Reboot" "Restart the Fire TV"
    menu_item 0 "Quit" "Leave FireReplace"
    menu_prompt || return
    case "$MENU_CHOICE" in
      1) menu_clear; menu_header; info ""; menu_do cmd_status; menu_pause ;;
      2) menu_connection ;;
      3) menu_speed ;;
      4) menu_presets ;;
      5) menu_debloat ;;
      6) menu_launcher ;;
      7) menu_tuning ;;
      8) menu_packages ;;
      9) menu_backups ;;
      10) menu_config ;;
      11) menu_clear; menu_header; info ""; menu_do cmd_reboot; menu_pause ;;
      0) info ""; ok "Goodbye."; exit 0 ;;
      *) continue ;;
    esac
  done
}

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------

DRY_RUN="0"
ASSUME_YES="0"
SERIAL_OPT=""
POSITIONAL=()

parse_args() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      -h|--help) usage; exit 0 ;;
      --dry-run) DRY_RUN="1" ;;
      -y|--yes) ASSUME_YES="1" ;;
      -s|--serial)
        shift
        [ "$#" -gt 0 ] || fail "--serial needs a value"
        SERIAL_OPT="$1"
        ;;
      --serial=*) SERIAL_OPT="${1#--serial=}" ;;
      *) POSITIONAL[${#POSITIONAL[@]}]="$1" ;;
    esac
    shift
  done
}

main() {
  parse_args "$@"
  config_load
  if [ -n "$SERIAL_OPT" ]; then
    SERIAL="$SERIAL_OPT"
  else
    SERIAL="$CFG_LAST_SERIAL"
  fi
  if [ "${#POSITIONAL[@]}" -eq 0 ]; then
    if [ -t 0 ] && [ -t 1 ]; then
      interactive_menu
      exit 0
    fi
    usage
    exit 0
  fi
  local cmd="${POSITIONAL[0]}"
  local args=()
  local i=1
  while [ "$i" -lt "${#POSITIONAL[@]}" ]; do
    args[${#args[@]}]="${POSITIONAL[$i]}"
    i=$((i + 1))
  done

  case "$cmd" in
    help) usage ;;
    menu|ui) interactive_menu ;;
    version|--version) cmd_version ;;
    connect) cmd_connect "${args[0]:-}" "${args[1]:-}" ;;
    known|saved) cmd_known ;;
    dns) cmd_dns "${args[0]:-show}" "${args[1]:-}" ;;
    cache) cmd_cache "${args[0]:-clear}" ;;
    download-adb|get-adb) cmd_download_adb ;;
    disconnect) cmd_disconnect ;;
    devices) cmd_devices ;;
    doctor) cmd_doctor ;;
    status|dashboard) cmd_status ;;
    preset) cmd_preset "${args[0]:-list}" "${args[1]:-}" ;;
    speed) cmd_speed "${args[0]:-report}" "${args[1]:-safe}" ;;
    debloat) cmd_debloat ${args[@]+"${args[@]}"} ;;
    launcher) cmd_launcher ${args[@]+"${args[@]}"} ;;
    settings) cmd_settings ${args[@]+"${args[@]}"} ;;
    packages) cmd_packages "${args[0]:-}" "${args[1]:-}" ;;
    disable) cmd_disable_one "${args[0]:-}" ;;
    enable) cmd_enable_one "${args[0]:-}" ;;
    install) cmd_install "${args[0]:-}" ;;
    backup) cmd_backup "${args[0]:-}" "${args[1]:-}" ;;
    reboot) cmd_reboot ;;
    config) cmd_config "${args[0]:-}" "${args[1]:-}" "${args[2]:-}" ;;
    *) err "Unknown command: $cmd"; usage; exit 1 ;;
  esac

  if [ "${PLAN_FAILED:-0}" -gt 0 ]; then
    exit 1
  fi
}

main "$@"
