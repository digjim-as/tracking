@echo off
rem DigJim NFC - faelles indstillinger for alle scripts  (version 261212a)
rem Kaldes af de andre scripts med:  call "%~dp0faelles.bat" || (pause & exit /b 1)
rem Projektet ligger i den personlige OneDrive: OneDrive\Dev\DigJim NFC. C:\Dev roeres ikke.
set "OD=%OneDriveConsumer%"
if not defined OD set "OD=%OneDrive%"
if not defined OD (echo FEJL: Den personlige OneDrive findes ikke paa denne PC. & exit /b 1)
set "ROOT=%OD%\Dev\DigJim NFC"
set "GAMMEL=%OD%\DigJim NFC"
if not exist "%ROOT%\" if exist "%GAMMEL%\" (
  echo FEJL: Projektet ligger stadig i "%GAMMEL%".
  echo Koer foerst 1_kopier_til_onedrive.bat fra opdatering 261212a - den flytter det til "%ROOT%".
  exit /b 1)
if not exist "%ROOT%\" (echo FEJL: "%ROOT%" findes ikke. & exit /b 1)
set "KILDER=%ROOT%\Kilder"
set "BYG=%ROOT%\Byg"
set "APPDIR=C:\dev\digjim_nfc_app"
set "ADMDIR=C:\dev\digjim_nfc_admin"
exit /b 0
