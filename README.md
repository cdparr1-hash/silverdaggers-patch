# Silver Daggers client patch files

Files here are downloaded by **Play Silver Daggers.bat** / `silverdaggers-patcher.ps1` into each player's
EverQuest (RoF2) folder before the game starts.

- `files/` - the files, laid out as they go in the EverQuest folder
- `filelist.txt` - SHA-256 and path of every file (rebuild with `build-filelist.ps1` after any change)

## Launcher with the SD icon

`files/Silver Daggers.exe` does the same as Play Silver Daggers.bat (runs silverdaggers-patcher.ps1, then starts EverQuest) but carries the Silver Daggers icon. Source, icon and build script are in `launcher/` (`make-icon.ps1` draws SilverDaggers.ico; `build-launcher.bat` compiles the exe with the .NET Framework compiler that ships with Windows). Rebuild the file list after rebuilding the exe.

The patcher also renames gequip5_original.s3d to gequip5.s3d when gequip5.s3d is missing (some RoF2 copies ship it renamed, which hides weapon and armor models).
