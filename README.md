# Silver Daggers client patch files

Files here are downloaded by **Play Silver Daggers.bat** / `silverdaggers-patcher.ps1` into each player's
EverQuest (RoF2) folder before the game starts.

- `files/` - the files, laid out as they go in the EverQuest folder
- `filelist.txt` - SHA-256 and path of every file (rebuild with `build-filelist.ps1` after any change)

## SD icon shortcut

`files/SilverDaggers.ico` is the Silver Daggers icon (drawn by `launcher/make-icon.ps1`). The patcher makes a "Silver Daggers" shortcut with that icon to Play Silver Daggers.bat, in the EverQuest folder and on the desktop, when missing.

The patcher also renames gequip5_original.s3d to gequip5.s3d when gequip5.s3d is missing (some RoF2 copies ship it renamed, which hides weapon and armor models).
