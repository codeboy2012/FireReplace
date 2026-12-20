APKs are NOT included in this repository, and you should never commit one here.

FireReplace downloads launcher APKs for you from the latest GitHub release of each project:

  firereplace.sh launcher list            show the launchers
  firereplace.sh launcher pick flauncher  download, install and set up one launcher
  .\firereplace.ps1 launcher pick plume

The picker also downloads Home on Fire (the Home button helper) from
https://github.com/toolicious/home-on-fire/releases

Downloaded files are saved in THIS folder, one file per launcher id (for example
flauncher.apk). You can also put your own APK files here; these names are recognised:

  home-on-fire*.apk    Home on Fire
  Projectivy*.apk      Projectivy Launcher

Nothing is downloaded until you ask for it, and FireReplace always shows the file name
before installing anything.

If the APKs are in another folder, run:

  firereplace.sh config set apk_dir <folder>
  .\firereplace.ps1 config set apk_dir <folder>

Many Fire TV devices use the armeabi-v7a CPU type. FireReplace asks the connected TV for
its CPU type (status shows it as CPU ABI) and picks the matching APK from a release when
the release has more than one.
