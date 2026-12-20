# FireReplace 0.2.0-beta.1 - Script Release

**This is a pre-release.** Expect bugs and limited device coverage.

## What Changed

The Windows-only WPF desktop app (.NET 8) is removed. FireReplace is now a
self-contained script:

- `firereplace.sh` for macOS and Linux (bash 3.2 or newer)
- `firereplace.ps1` for Windows (Windows PowerShell 5.1 or PowerShell 7)

No .NET runtime, no installer and no build step. You need `adb` (Android SDK
Platform Tools) and a Fire TV with ADB Debugging enabled.

## What's Included

- IP remembering:
  - `connect` with no IP (or Enter in the menu) uses the saved Fire TV IP.
  - Up to 8 IPs are kept in `known_ips`; `known` and **Connection > Saved TVs**
    list them.
  - If the ADB link dropped, the next command reconnects once to the saved IP
    and prints `Reconnected to ...`.
- Private DNS ad blocking: `dns show`, `dns set <host>`, `dns off` and the
  **Speed > Private DNS** menu with AdGuard, AdGuard Family, Quad9 or a custom
  host. Also the `dns` setting group. Reverts with `dns off`.
- `cache clear` (menu: **Speed > Clear app caches**): runs `pm trim-caches`.
- More packages in the lists and a safer protected list:
  - Extra safe: Amazon Music (`com.amazon.mp3`), Amazon Photos
    (`com.amazon.photos`), Goodreads, GameCircle, Amazon WebApp.
  - Optional: Freevee (IMDb TV).
  - Newly protected (other debloaters reported Wi-Fi or launcher problems):
    `com.amazon.wifilocker`, `com.amazon.tv.livetv`,
    `com.amazon.application.compatibility.enforcer`, `com.amazon.tv.settings.core`,
    `com.amazon.device.settings`.
- Fire OS protected packages are handled better:
  - A refused package (`Cannot disable a protected package`) shows one short
    message instead of the Java stack trace.
  - The package is saved in `refused_packages` in the config and skipped in
    later plans and presets. `debloat list` marks it "protected (Fire OS)".
  - `com.amazon.device.sync` moved to the protected list (Fire OS refused it on a
    real Fire TV Stick).
- Presets (pre-made bundles; menu: Presets, or `preset list` / `preset apply <name>`):
  - `speed-safe`: verified and extra safe packages, animations, speed limits, free memory.
  - `speed-max`: same, plus optional apps.
  - `privacy`: privacy settings, plus verified and telemetry/ad packages off.
  - `full`: all listed packages, all setting groups, free memory.
- Speed tools:
  - `speed report`: running processes, memory, and how many packages are still
    enabled.
  - `speed boost` (menu: Speed > Max speed): one plan that disables verified and
    extra safe packages, applies the animation and speed settings, and stops
    background apps now (`am kill-all`).
  - `speed boost max`: also disables optional packages (Silk, Amazon Kids,
    Alexa hands-free, Live TV, device sync, sponsored content, forced OTA).
  - `speed free`: stop background apps now.
- More packages in the debloat lists:
  - Extra safe (15): ACR, ad ID, Wi-Fi locker, upgrade prompts, system notices,
    Shopping, print services, ambient mode, games hub, MiniTV and more.
  - Optional (8): each one turns off a feature you may use.
  - Protected list extended: Settings, first-run setup, Appstore, keyboard,
    Prime Video (`com.amazon.firebat`), voice/accessibility (`com.amazon.logan`)
    and the metrics API packages.
- New setting group `speed` (experimental): `activity_manager_constants`
  (`max_cached_processes=2`), `standard_background_process_limit=2`,
  `always_finish_activities=1`. `settings revert speed` deletes the keys so
  Fire OS uses its defaults.
- New debloat actions: `debloat extra`, `debloat optional`, `debloat all-safe`,
  `debloat enable-all`.
- Automatic downloads:
  - Android Platform Tools for Windows, macOS or Linux are downloaded and
    unpacked into `platform-tools/` when `adb` is missing (also `download-adb`).
  - Launcher APKs and Home on Fire are downloaded from the latest GitHub
    release of each project into `apks/` when you pick a launcher.
- Pick your launcher (menu: Launcher > Pick your launcher, or
  `launcher pick <id>`): projectivy, flauncher, ltvlauncher, unitedu, plume,
  luncher, tvlauncher, glassos. FireReplace picks the APK for the Fire TV CPU
  type, installs the launcher and Home on Fire, grants the permission and adds
  the accessibility services.
- `launcher list` shows the launcher catalog with a short description.
- Interactive terminal menu: run the script with no arguments (or `menu`). It
  shows the connected device and dry-run state at the top, and groups all tools
  into Dashboard, Connection, Debloat, Launcher, Performance/Privacy, Packages,
  Backups, Settings and Reboot. Colors are used in a terminal; plain text when
  output is piped.
- Every menu action is also a one-line command:
- `connect <ip> [port]`, `disconnect`, `devices`, `doctor`, `status`
- `debloat list | disable | enable`: the verified debloat list with live state;
  the core and Fire OS protected lists are refused and never disabled
- `launcher status | setup | notify`: install Home on Fire and Projectivy
  Launcher from the local `apks` folder, grant `WRITE_SECURE_SETTINGS`, add
  accessibility services without removing existing ones, opt-in notification
  access
- `settings list | apply | revert <group>`: animations and privacy (verified),
  screensaver and usage-marketing (experimental)
- `packages`, `disable`, `enable`, `install <apk-file>`
- `backup create | list | restore`: local backups of settings and package states
- `reboot`, `config show | set`, `version`
- `--dry-run` and `-y/--yes` options

Every change shows the target, current value, new value and exact `adb` command
before it runs, and asks for confirmation.

## Known Issues

- Only verified against one reference device (Insignia Fire TV, model `AFTALMO`,
  Fire OS 7) when the catalog was built. Other models and Fire OS versions can
  differ.
- `firereplace.sh` was tested with a simulated `adb`; it has not been run against
  a real Fire TV. `firereplace.ps1` was not run on Windows in this environment.
- Backups use a simple text format (`device.conf`, `settings.conf`,
  `packages.conf`) and are not compatible with the old app's JSON backups.
- No auto-update.

## Feedback

Report bugs on the GitHub issue tracker with your Fire TV model, Fire OS version
and the command output. Security issues: see [SECURITY.md](SECURITY.md).
