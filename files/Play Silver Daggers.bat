@echo off
rem Silver Daggers - Update & Play. Keep this file in your EverQuest folder and start the game with it.
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0silverdaggers-patcher.ps1"
