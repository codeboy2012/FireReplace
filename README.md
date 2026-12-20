<h1 align="center">FireReplace</h1>

<p align="center">
  <strong>Make your Fire TV yours.</strong>
</p>

<p align="center">
  Fire TV customization over ADB. One script. No installer, no GUI.
</p>

<p align="center">
  <a href="https://github.com/codeboy2012/FireReplace/issues">Report an Issue</a>
</p>

> FireReplace is still in beta. Expect bugs and changes between releases.
> Please report problems through the GitHub Issues tab.

---

# What Is FireReplace?

FireReplace is a command-line script that helps you customize a Fire TV over ADB
(Android Debug Bridge):

- Connect to the Fire TV and check the connection
- Show a device summary
- Disable a verified list of Fire TV packages (debloat) and re-enable them later
- Set up a launcher (Home on Fire + Projectivy Launcher)
- Apply animation and privacy settings (plus clearly marked experimental settings)
- List, disable, enable and install packages
- Save and restore configuration backups
- Reboot the Fire TV

It comes in two files that do the same things:

| File | Platform | Needs |
| --- | --- | --- |
| `firereplace.sh` | macOS, Linux | `bash` (3.2 or newer), `curl` or `wget` for downloads |
| `firereplace.ps1` | Windows | Windows PowerShell 5.1 or PowerShell 7 |

**Downloads are automatic.** If `adb` is missing, FireReplace downloads Android
Platform Tools for your OS and unpacks them into `platform-tools/`. Launcher
APKs are downloaded from each project's latest GitHub release into `apks/`
when you pick that launcher. You can still put your own `adb` or APK files
there instead.

---

# What Do I Need?

- A Fire TV on the same network as your computer
- ADB Debugging enabled on the Fire TV
- An internet connection for the automatic downloads (adb and launcher APKs)

You do not have to download Platform Tools or APKs by hand. If you already
have them, put the `platform-tools` folder next to the script:

```text
FireReplace/
├── firereplace.sh        (macOS / Linux)
├── firereplace.ps1       (Windows)
├── platform-tools/
│   └── adb               (adb.exe on Windows)
└── apks/
    ├── home-on-fire-....apk
    └── Projectivy-....apk
```

FireReplace also finds `adb` on your PATH, or in a folder you set with
`config set platform_tools_dir <folder>`.

Download Platform Tools from Google:
https://developer.android.com/tools/releases/platform-tools

---

# Enable ADB on the Fire TV

On the Fire TV:

**Settings > My Fire TV > Developer Options**

Turn on **ADB Debugging**. If you plan to install APKs, you may also need
**Apps from Unknown Sources**.

Find the IP address under:

**Settings > My Fire TV > About > Network**

---

# Quick Start

## Interactive menu (recommended)

The menu puts everything in one place. It shows the connected device and the
dry-run state at the top, and groups the tools into numbered sections:
Dashboard, Connection, Speed, Presets, Debloat, Launcher, Performance/Privacy,
Packages, Backups, Settings and Reboot.

macOS / Linux:

```sh
chmod +x firereplace.sh
./firereplace.sh
```

Windows (PowerShell, in the FireReplace folder):

```powershell
.\firereplace.ps1
```

You can also open it at any time with `./firereplace.sh menu`
(or `.\firereplace.ps1 menu`).

## One line commands (for scripts and terminals)

Every menu action is also a direct command:

macOS / Linux:

```sh
./firereplace.sh connect 192.168.1.147
./firereplace.sh status
./firereplace.sh debloat disable
```

Windows (PowerShell, in the FireReplace folder):

```powershell
.\firereplace.ps1 connect 192.168.1.147
.\firereplace.ps1 status
.\firereplace.ps1 debloat disable
```

The first time you connect, the TV shows an authorization prompt.
Look at the TV and select **Allow**.

After `connect`, the script remembers the device. Every later command is one line.

---

# Commands

Run `./firereplace.sh --help` (or `.\firereplace.ps1 -Help`) for the full list.

| Command | What it does |
| --- | --- |
| `connect <ip> [port]` | Connect to the Fire TV and check authorization (the IP is saved) |
| `connect` | Reconnect to the saved Fire TV IP |
| `known` | List saved Fire TV IPs (newest first) |
| `disconnect` | Disconnect from the Fire TV |
| `devices` | List ADB devices |
| `status` | Device summary: model, speed, settings, debloat, launcher |
| `doctor` | Check adb, the device connection and the APK files |
| `preset list` | Show the pre-made presets |
| `preset apply <name>` | Apply a preset: `speed-safe`, `speed-max`, `privacy`, `full` |
| `speed report` | Running processes, memory and what is still enabled |
| `speed boost [max]` | Max speed: disable safe packages, apply speed settings, stop background apps |
| `speed free` | Stop background apps now (`am kill-all`) |
| `dns show` | Show the Private DNS mode and server |
| `dns set <host>` | Use a Private DNS server (blocks ads, for example AdGuard) |
| `dns off` | Go back to the network DNS |
| `cache clear` | Clear app caches (`pm trim-caches`), keeps app data |
| `debloat list` | Show verified, extra safe, optional and protected packages |
| `debloat disable [pkg...]` | Disable the verified packages present on the TV (or the given ones) |
| `debloat extra` | Disable extra safe packages (no feature is lost) |
| `debloat optional` | Disable optional packages (Alexa, Kids, Silk, Live TV, updates) |
| `debloat all-safe` | Disable verified and extra safe packages |
| `debloat enable [pkg...]` | Re-enable disabled verified packages (or the given ones) |
| `debloat enable-all` | Re-enable every disabled package in the lists |
| `config set refused_packages ""` | Forget packages that Fire OS refused to disable |
| `launcher list` | List the launchers FireReplace can download and install |
| `launcher pick <id>` | Download, install and set up one launcher (with Home on Fire) |
| `launcher status` | Show launcher apps, APK files and accessibility state |
| `launcher setup` | Install Home on Fire and Projectivy Launcher (downloads if missing) |
| `launcher notify` | Allow notification access for Projectivy Launcher |
| `download-adb` | Download Android Platform Tools for this computer |
| `settings list [group]` | Show settings and current values |
| `settings apply <group>` | Apply a setting group |
| `settings revert <group>` | Return a setting group to Fire OS defaults |
| `packages [filter] [text]` | List packages (filter: `all`, `enabled`, `disabled`, `protected`) |
| `disable <package>` / `enable <package>` | Change one package |
| `install <apk-file>` | Install an APK file |
| `backup create` / `backup list` / `backup restore [name]` | Save, list and restore local backups |
| `reboot` | Reboot the Fire TV |
| `config show` / `config set <key> <value>` | Show or change script settings |
| `menu` | Open the interactive menu |
| `version` | Show the version |

### Pick your launcher

The **Launcher > Pick your launcher** menu shows the launchers FireReplace can
set up. Choose one and FireReplace:

1. Downloads the APK from the project's latest GitHub release (picks the right
   CPU type for your Fire TV when the release has more than one APK).
2. Shows the plan. You confirm with `y`.
3. Installs the launcher and Home on Fire.
4. Grants Home on Fire `WRITE_SECURE_SETTINGS`.
5. Adds the accessibility services (Home on Fire, plus the launcher's own when
   it has one) without removing the ones already enabled.

Then open the launcher once on the TV and set Home on Fire to open it.

| Id | Launcher | Package |
| --- | --- | --- |
| `projectivy` | Projectivy Launcher | `com.spocky.projengmenu` |
| `flauncher` | FLauncher | `me.efesser.flauncher` |
| `ltvlauncher` | LTvLauncher | `com.leanbitlab.ltvL` |
| `unitedu` | UnitedU Launcher | `com.uniteduone.launcher` |
| `plume` | Plume Launcher | `dev.plume` |
| `luncher` | Luncher | `com.luncher.launcher` |
| `tvlauncher` | TV Launcher | `com.tvlauncher` |
| `glassos` | GlassOS | `io.github.abhishekkaisar.glassos` |

One line example: `./firereplace.sh launcher pick flauncher`.

### IP remembering

The script remembers the last Fire TV IP and a short list of IPs you used
(newest first, up to 8).

- `connect` with no IP uses the saved one. In the menu, press Enter at the IP
  prompt, or open **Connection > Saved TVs** and pick one.
- If the TV drops the ADB link (sleep, Wi-Fi), the next command tries the saved
  IP once and prints `Reconnected to ...`.
- `known` shows the saved IPs. `config show` shows them too.

### Private DNS ad blocking

Fire OS 7 supports Private DNS (DNS over TLS). `dns set <host>` sends every DNS
lookup through a filtering server, so ad and tracker domains are blocked for the
whole TV, in every app. The menu is **Speed > Private DNS**.

| Host | Server |
| --- | --- |
| `dns.adguard-dns.com` | AdGuard DNS (ads and trackers) |
| `family.adguard-dns.com` | AdGuard Family (also adult content) |
| `dns.quad9.net` | Quad9 (malware) |

`dns off` deletes the two keys and Fire OS uses the network DNS again. It is also
the `dns` setting group (`settings apply dns` / `settings revert dns`). If some
app stops loading, run `dns off`.

### Clear app caches

`cache clear` (menu: **Speed > Clear app caches**) runs `pm trim-caches`. It
removes cached files only. No app, login or setting is lost.

### Presets (pre-made bundles)

The **Presets** menu (and `preset list` / `preset apply <name>`) gives one plan
that combines several steps. You still see every change and confirm it first.

| Preset | What it does |
| --- | --- |
| `speed-safe` | Verified and extra safe packages, animations on, speed limits, free memory now |
| `speed-max` | Same as `speed-safe`, and also turns off optional apps (Alexa, Kids, Silk, Live TV, updates) |
| `privacy` | Privacy settings, plus verified and telemetry/ad packages off |
| `full` | All listed packages, all setting groups, free memory now |

Examples: `./firereplace.sh preset apply privacy --dry-run` then
`./firereplace.sh preset apply privacy`.

### Make the TV fast

The **Speed** menu has a report, a one-step boost and a memory free action:

- **Speed report** (`speed report`) shows the number of running processes,
  free memory, how many packages of each list are disabled, and whether the
  speed settings are on.
- **Max speed (safe)** (`speed boost`) shows one plan that:
  - disables every installed package from the verified and extra safe lists,
  - sets the three animation scales to 0,
  - caps background apps (`max_cached_processes=2`), caps background processes
    (`standard_background_process_limit=2`) and stops keeping activities
    (`always_finish_activities=1`),
  - runs `am kill-all` to stop background apps now.
- **Max speed + apps** (`speed boost max`) does the same and also disables the
  optional packages: Silk browser, Amazon Kids, Alexa hands-free, Live TV tab,
  device sync, sponsored content and the forced OTA updater.
- **Free memory now** (`speed free`) runs `am kill-all` only.

Everything stays reversible: `debloat enable-all` turns every listed package
back on, `settings revert speed` deletes the speed keys, and `backup restore`
returns to a saved state.

Good to know:

- The speed settings are experimental (not confirmed on the reference device).
  `standard_background_process_limit` may reset after a reboot.
- Each disabled package removes at most a few background processes. A restart
  and removing unused apps give the largest change. Measure with `speed report`
  before and after, and after a restart.

### Setting groups

| Group | What it changes | Status |
| --- | --- | --- |
| `animations` | Window, transition and animator scales set to 0 | verified |
| `privacy` | Usage metrics upload, ad tracking, interest-based ads | verified |
| `speed` | Background app and process limits, do not keep activities | experimental |
| `dns` | Private DNS mode and server (AdGuard by default) | experimental |
| `screensaver` | System screen saver keys | experimental |
| `usage-marketing` | Extra usage and marketing keys | experimental |

### Options

| Option | What it does |
| --- | --- |
| `--dry-run` | Show what would run. Nothing is sent to the TV. |
| `-y` / `--yes` (Windows: `-Yes`) | Do not ask for confirmation |
| `-s <serial>` (Windows: `-Serial <serial>`) | Target a specific device |
| `-h` / `--help` (Windows: `-Help`) | Show help |

### Configuration keys

`config set <key> <value>`:

- `platform_tools_dir` - folder that holds `adb`
- `apk_dir` - folder that holds the launcher APK files
- `dry_run` - `1` or `0`
- `port` - default ADB port (5555)
- `connect_timeout`, `command_timeout` - seconds
- `last_ip`, `last_serial` - set by `connect`

Where things are stored:

- Config: `%APPDATA%\FireReplace\settings.conf` on Windows,
  `~/.config/FireReplace/settings.conf` on macOS and Linux
- Backups: `backups/<date_time>/` next to the script
- Downloaded adb: `platform-tools/` next to the script
- Downloaded APKs: `apks/` next to the script (or the folder set with `apk_dir`)

Each backup folder holds `device.conf`, `settings.conf` and `packages.conf`.
It records only the setting values and package states FireReplace can change.

---

# Safety

Every change is shown before it runs: the target, the current value, the new value
and the exact `adb` command. You confirm with `y` before anything is sent to the TV.

FireReplace does **not**:

- Bypass Android ADB authorization
- Disable or bypass packages that Fire OS protects (`SecurityException` is reported, not bypassed)
- Disable protected packages (the core list and the Fire OS protected list are refused)
- Root, unlock the bootloader, flash firmware, wipe or factory reset the TV
- Run arbitrary shell commands

Packages are disabled for user 0 (`pm disable-user`). They stay installed and can be
re-enabled with `debloat enable`.

Some models protect more packages than the built-in lists. If Fire OS refuses to
disable a package (`Cannot disable a protected package`), FireReplace shows a short
message, saves that package in `refused_packages`, marks it "protected (Fire OS)"
in `debloat list`, and skips it in later plans. Clear it with
`config set refused_packages ""`.

Before big changes, run `backup create`.

---

# Can I change the TV's OS?

No, not with this tool and not by hand on a normal Fire TV.

- Fire OS runs on a locked bootloader. You cannot install LineageOS, Android TV
  or any other system image. There is no working custom ROM for Fire TV sticks
  or Fire TV Edition TVs.
- Root and bootloader unlocks are not available for Fire TV devices.
- Amazon's system apps and update services are protected. FireReplace refuses to
  touch them, and it never flashes firmware or wipes the TV.
- Blocking updates with a firewall or DNS can break the Appstore and Prime Video,
  and an update may undo the changes anyway. FireReplace does not do it.

The close alternative is what this tool does: keep Fire OS, turn off Amazon
bloat and ads, apply speed settings, and put a light custom launcher (Projectivy,
FLauncher and others) on top. That changes the home screen and the feel of the TV
without touching the system.

---

# Troubleshooting

- **`adb could not be downloaded`** - check your internet connection, or put the
  `platform-tools` folder next to the script, add `adb` to your PATH, or run
  `config set platform_tools_dir <folder>`.
- **`No APK download found` / `Download failed`** - GitHub could not be reached,
  or the project has no APK in its latest release. Download the APK yourself and
  put it in the `apks` folder (or set `apk_dir`).
- **`The Fire TV has not authorized this computer yet`** - look at the TV, select
  Allow, then run `connect <ip>` again.
- **`Could not connect`** - check ADB Debugging is on and both devices are on the
  same network. Run `doctor` to see the device list.
- **A change failed** - the script prints the error and exits with code 1. The
  other changes still run.

---

# Found a Bug?

Open an issue at https://github.com/codeboy2012/FireReplace/issues and include:

1. Fire TV model and Fire OS version (`status` shows both)
2. What you did, what you expected, what happened
3. The command you ran and its output

Remove private information before posting output.

---

# Project Structure

```text
FireReplace/
├── firereplace.sh      macOS / Linux runner
├── firereplace.ps1     Windows runner
├── legacy/             Original PowerShell predecessor (not used)
├── platform-tools/     Local ADB location (download it yourself)
├── apks/               Local APK location (provide your own APKs)
├── .github/            CI workflow
├── README.md
├── RELEASE_NOTES.md
├── LICENSE
└── SECURITY.md
```

---

# License

FireReplace is licensed under the **MIT License**. See [LICENSE](LICENSE).

Android SDK Platform-Tools and third-party launcher APKs are not covered by the
FireReplace license and are not redistributed by this repository.
