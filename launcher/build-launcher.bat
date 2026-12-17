@echo off
rem Builds "Silver Daggers.exe" with the SD icon (needs the .NET Framework 4 compiler that ships with Windows).
cd /d "%~dp0"
"%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /optimize+ /win32icon:SilverDaggers.ico /out:"..\files\Silver Daggers.exe" SilverDaggers.cs
