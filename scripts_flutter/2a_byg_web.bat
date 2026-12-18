@echo off
setlocal
rem DigJim NFC - trin 2a: henter kilder fra OneDrive, bygger web for app og admin i C:\dev,
rem og laegger resultatet i OneDrive\Dev\DigJim NFC\Byg\web  (version 261212a)
rem Ligger i OneDrive\Dev\DigJim NFC\Kilder\scripts. Ingen PowerShell.
rem Kald med parameteren  auto  for at springe pausen over, naar alt gaar godt (fejl venter stadig).
rem --- faelles indstillinger (OneDrive\Dev\DigJim NFC, C:\dev-projekter) ---
call "%~dp0faelles.bat" || (pause & exit /b 1)

rem --- hent kilder fra OneDrive ind i byggeprojektet ---
if not exist "%KILDER%\app\lib\main.dart" (echo FEJL: %KILDER%\app\lib mangler & pause & exit /b 1)
if not exist "%APPDIR%\pubspec.yaml" (echo FEJL: %APPDIR% findes ikke - koer foerst opret-bat'en & pause & exit /b 1)
robocopy "%KILDER%\app\lib" "%APPDIR%\lib" /E /NJH /NJS /NDL /NFL /NP >nul
if errorlevel 8 (echo FEJL ved kopiering af kilder & pause & exit /b 1)
if exist "%KILDER%\app\web" robocopy "%KILDER%\app\web" "%APPDIR%\web" /E /NJH /NJS /NDL /NFL /NP >nul
if exist "%KILDER%\app\pubspec.yaml" copy /y "%KILDER%\app\pubspec.yaml" "%APPDIR%\pubspec.yaml" >nul
if exist "%KILDER%\app\android\AndroidManifest.xml" copy /y "%KILDER%\app\android\AndroidManifest.xml" "%APPDIR%\android\app\src\main\AndroidManifest.xml" >nul
echo Bygger app-web (1-3 min) ...
cd /d "%APPDIR%"
if exist test\widget_test.dart del test\widget_test.dart
call flutter build web --release --base-href /app/
if errorlevel 1 (
  echo FEJL under build af app - intet er aendret i OneDrive. Send outputtet.
  pause
  exit /b 1
)
del /s /q "build\web\*.symbols" >nul 2>&1
if not exist "%BYG%\web\app" mkdir "%BYG%\web\app"
robocopy "build\web" "%BYG%\web\app" /MIR /NJH /NJS /NDL /NFL /NP >nul
rem --- hent kilder fra OneDrive ind i byggeprojektet ---
if not exist "%KILDER%\admin\lib\main.dart" (echo FEJL: %KILDER%\admin\lib mangler & pause & exit /b 1)
if not exist "%ADMDIR%\pubspec.yaml" (echo FEJL: %ADMDIR% findes ikke - koer foerst opret-bat'en & pause & exit /b 1)
robocopy "%KILDER%\admin\lib" "%ADMDIR%\lib" /E /NJH /NJS /NDL /NFL /NP >nul
if errorlevel 8 (echo FEJL ved kopiering af kilder & pause & exit /b 1)
if exist "%KILDER%\admin\web" robocopy "%KILDER%\admin\web" "%ADMDIR%\web" /E /NJH /NJS /NDL /NFL /NP >nul
if exist "%KILDER%\admin\pubspec.yaml" copy /y "%KILDER%\admin\pubspec.yaml" "%ADMDIR%\pubspec.yaml" >nul
if exist "%KILDER%\admin\android\AndroidManifest.xml" copy /y "%KILDER%\admin\android\AndroidManifest.xml" "%ADMDIR%\android\app\src\main\AndroidManifest.xml" >nul
echo Bygger admin-web (1-3 min) ...
cd /d "%ADMDIR%"
if exist test\widget_test.dart del test\widget_test.dart
call flutter build web --release --base-href /admin/
if errorlevel 1 (
  echo FEJL under build af admin - intet er aendret i OneDrive. Send outputtet.
  pause
  exit /b 1
)
del /s /q "build\web\*.symbols" >nul 2>&1
if not exist "%BYG%\web\admin" mkdir "%BYG%\web\admin"
robocopy "build\web" "%BYG%\web\admin" /MIR /NJH /NJS /NDL /NFL /NP >nul

echo.
echo ============================================================
echo  Web bygget -^> %BYG%\web
echo  Koer nu 2b_upload_github.bat
echo ============================================================
if /i not "%~1"=="auto" pause
exit /b 0
