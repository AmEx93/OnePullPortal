@echo off
setlocal
cd /d "%~dp0.."
set "CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" exit /b 1
if exist build goto exists
if not exist packaging\Assets\StoreLogo.png (
  python packaging\create_assets.py
  if errorlevel 1 exit /b 1
)
if not exist packaging\Assets\Square150x150Logo.png exit /b 1
if not exist packaging\Assets\Square44x44Logo.png exit /b 1
mkdir build\layout\Addon
mkdir build\layout\Assets
copy /y "packaging\AppxManifest.xml" "build\layout\AppxManifest.xml" >nul
copy /y "addon\*" "build\layout\Addon\" >nul
copy /y "packaging\Assets\*.png" "build\layout\Assets\" >nul
copy /y "LICENSE" "build\layout\LICENSE.txt" >nul
"%CSC%" /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 /reference:System.Windows.Forms.dll /reference:System.Drawing.dll /reference:System.Web.Extensions.dll /reference:System.Security.dll /out:build\layout\OnePullPortalSync.exe windows\OnePullPortalSync.cs windows\Updater.cs windows\AddonHashes.cs windows\Language.cs windows\AssemblyInfo.cs
if errorlevel 1 exit /b 1
echo Build complete. Executable has NOT been executed or signed.
echo Scan the build output before any isolated functional testing.
exit /b 0
:exists
echo Build folder already exists. Use a fresh checkout for a new build.
exit /b 2
