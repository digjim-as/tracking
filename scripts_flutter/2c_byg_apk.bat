@echo off
setlocal
rem DigJim NFC - trin 2c: henter kilder fra OneDrive, bygger APK for app og admin i C:\dev,
rem og laegger dem i OneDrive\Dev\DigJim NFC\Byg\apk  (version 261212a)
rem Ligger i OneDrive\Dev\DigJim NFC\Kilder\scripts. Ingen PowerShell, ingen wmic.
rem Kald med parameteren  auto  for at springe pausen over, naar alt gaar godt (fejl venter stadig).
rem --- faelles indstillinger (OneDrive\Dev\DigJim NFC, C:\dev-projekter) ---
call "%~dp0faelles.bat" || (pause & exit /b 1)

if not exist "%BYG%\apk" mkdir "%BYG%\apk"
rem --- hent kilder fra OneDrive ind i byggeprojektet ---
if not exist "%KILDER%\app\lib\main.dart" (echo FEJL: %KILDER%\app\lib mangler & pause & exit /b 1)
if not exist "%APPDIR%\pubspec.yaml" (echo FEJL: %APPDIR% findes ikke - koer foerst opret-bat'en & pause & exit /b 1)
robocopy "%KILDER%\app\lib" "%APPDIR%\lib" /E /NJH /NJS /NDL /NFL /NP >nul
if errorlevel 8 (echo FEJL ved kopiering af kilder & pause & exit /b 1)
if exist "%KILDER%\app\web" robocopy "%KILDER%\app\web" "%APPDIR%\web" /E /NJH /NJS /NDL /NFL /NP >nul
if exist "%KILDER%\app\pubspec.yaml" copy /y "%KILDER%\app\pubspec.yaml" "%APPDIR%\pubspec.yaml" >nul
if exist "%KILDER%\app\android\AndroidManifest.xml" copy /y "%KILDER%\app\android\AndroidManifest.xml" "%APPDIR%\android\app\src\main\AndroidManifest.xml" >nul
echo Bygger app-APK (2-5 min) ...
cd /d "%APPDIR%"
call flutter build apk --release
if errorlevel 1 (
  echo FEJL under build af app-APK - send outputtet.
  pause
  exit /b 1
)
copy /y "build\app\outputs\flutter-apk\app-release.apk" "%BYG%\apk\DigJimNFC.apk" >nul
rem --- hent kilder fra OneDrive ind i byggeprojektet ---
if not exist "%KILDER%\admin\lib\main.dart" (echo FEJL: %KILDER%\admin\lib mangler & pause & exit /b 1)
if not exist "%ADMDIR%\pubspec.yaml" (echo FEJL: %ADMDIR% findes ikke - koer foerst opret-bat'en & pause & exit /b 1)
robocopy "%KILDER%\admin\lib" "%ADMDIR%\lib" /E /NJH /NJS /NDL /NFL /NP >nul
if errorlevel 8 (echo FEJL ved kopiering af kilder & pause & exit /b 1)
if exist "%KILDER%\admin\web" robocopy "%KILDER%\admin\web" "%ADMDIR%\web" /E /NJH /NJS /NDL /NFL /NP >nul
if exist "%KILDER%\admin\pubspec.yaml" copy /y "%KILDER%\admin\pubspec.yaml" "%ADMDIR%\pubspec.yaml" >nul
if exist "%KILDER%\admin\android\AndroidManifest.xml" copy /y "%KILDER%\admin\android\AndroidManifest.xml" "%ADMDIR%\android\app\src\main\AndroidManifest.xml" >nul
echo Bygger admin-APK (2-5 min) ...
cd /d "%ADMDIR%"
call flutter build apk --release
if errorlevel 1 (
  echo FEJL under build af admin-APK - send outputtet.
  pause
  exit /b 1
)
copy /y "build\app\outputs\flutter-apk\app-release.apk" "%BYG%\apk\DigJimAdmin.apk" >nul

echo.
echo ============================================================
echo  APK faerdig - overfoer selv til telefonen:
echo    %BYG%\apk\DigJimNFC.apk    (appen "DigJim NFC")
echo    %BYG%\apk\DigJimAdmin.apk  (appen "DigJim Admin")
echo    Ligger i OneDrive - kan ogsaa hentes direkte fra OneDrive-appen paa telefonen.
echo    Tryk paa filen paa telefonen og vaelg Opdater. Data og login bevares.
echo ============================================================
explorer "%BYG%\apk"
if /i not "%~1"=="auto" pause
exit /b 0
