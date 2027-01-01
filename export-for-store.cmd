@echo off
setlocal
title Hiker Summit store export
cd /d "%~dp0"
if not exist bin mkdir bin
set "KEY=%USERPROFILE%\Documents\Garmin developer key\developer_key.der"
set "SDK="
if exist "%APPDATA%\Garmin\ConnectIQ\current-sdk.cfg" set /p SDK=<"%APPDATA%\Garmin\ConnectIQ\current-sdk.cfg"
if not defined SDK goto notready
if not exist "%KEY%" goto notready
if exist bin\HikerSummit.iq del bin\HikerSummit.iq
call "%SDK%\bin\monkeyc.bat" -e -r -f monkey.jungle -o bin\HikerSummit.iq -y "%KEY%" -w > bin\export.log 2>&1
type bin\export.log
if not exist bin\HikerSummit.iq goto failed
echo.
echo Ready to upload: "%~dp0bin\HikerSummit.iq"
goto end
:notready
echo Run setup-and-run.cmd first. It installs what this needs.
goto end
:failed
echo The export failed. Tell Claude, who can read the log.
:end
echo.
pause
