Android SDK Platform Tools are NOT included in this repository.

FireReplace downloads them for you when adb is missing. From Google's official location:

  macOS    https://dl.google.com/android/repository/platform-tools-latest-darwin.zip
  Linux    https://dl.google.com/android/repository/platform-tools-latest-linux.zip
  Windows  https://dl.google.com/android/repository/platform-tools-latest-windows.zip

Run:

  firereplace.sh download-adb
  .\firereplace.ps1 download-adb

The archive is unpacked into THIS folder. You can also download Platform Tools by hand
from https://developer.android.com/tools/releases/platform-tools and copy the CONTENTS of
the extracted platform-tools folder into this folder, so you end up with:

   FireReplace/
     firereplace.sh   (or firereplace.ps1 on Windows)
     platform-tools/adb        (adb.exe on Windows, plus AdbWinApi.dll and AdbWinUsbApi.dll)

On Windows, AdbWinApi.dll and AdbWinUsbApi.dll must be present: adb.exe will not start without them.

Both scripts look for platform-tools/adb (adb.exe on Windows) next to the script and in the folders
above it, then on your PATH. If you already have a copy elsewhere, run:

   firereplace.sh config set platform_tools_dir <folder>
   .\firereplace.ps1 config set platform_tools_dir <folder>

Never commit adb or its DLLs to source control.
