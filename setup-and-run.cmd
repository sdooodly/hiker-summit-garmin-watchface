@echo off
setlocal
title Hiker Summit setup
cd /d "%~dp0"
if not exist bin mkdir bin
set "LOG=%~dp0bin\setup.log"
set "BUILDLOG=%~dp0bin\build.log"
set "CIQ=%APPDATA%\Garmin\ConnectIQ"
set "KEYDIR=%USERPROFILE%\Documents\Garmin developer key"
set "KEY=%KEYDIR%\developer_key.der"
echo Started %DATE% %TIME% > "%LOG%"

echo.
echo === 1 of 5: Java
call :findjava
if defined HAVEJAVA goto javaok
echo Java is missing. Installing Microsoft's OpenJDK 17.
echo Answer any questions that Windows asks.
winget install --id Microsoft.OpenJDK.17 -e
call :findjava
if defined HAVEJAVA goto javaok
echo JAVA: missing >> "%LOG%"
echo Java could not be installed. Get it from https://learn.microsoft.com/java/openjdk/download
echo and then run this file again.
goto end
:javaok
echo JAVA: ok >> "%LOG%"
java -version 2>> "%LOG%"
echo Java is ready.

echo.
echo === 2 of 5: Monkey C extension for VS Code
set "CODE=%LOCALAPPDATA%\Programs\Microsoft VS Code\bin\code.cmd"
if not exist "%CODE%" set "CODE=%ProgramFiles%\Microsoft VS Code\bin\code.cmd"
if not exist "%CODE%" goto nocode
call "%CODE%" --install-extension garmin.monkey-c >> "%LOG%" 2>&1
echo Done.
goto sdk
:nocode
echo VSCODE: not found >> "%LOG%"
echo VS Code was not found, so this step was skipped. The build does not need it.

:sdk
echo.
echo === 3 of 5: Garmin SDK
set "SDK="
if exist "%CIQ%\current-sdk.cfg" set /p SDK=<"%CIQ%\current-sdk.cfg"
if not defined SDK goto nosdk
if not exist "%SDK%\bin\monkeyc.bat" goto nosdk
if not exist "%CIQ%\Devices\instinct2x" goto nodevice
echo SDK: %SDK% >> "%LOG%"
echo The SDK and Instinct 2X files are ready.
goto key
:nosdk
echo SDK: missing >> "%LOG%"
echo The Garmin SDK is not installed yet. Opening Garmin's download page.
start "" "https://developer.garmin.com/connect-iq/sdk/"
echo  1. Download the SDK Manager for Windows, unzip it and open it.
echo  2. Sign in with your Garmin account.
echo  3. On the SDK tab, download the newest SDK and set it as current.
echo  4. On the Devices tab, download Instinct 2X Solar.
echo  5. Run this file again.
goto end
:nodevice
echo DEVICE: missing >> "%LOG%"
echo The SDK is ready, but the watch files are missing.
echo In the SDK Manager, open the Devices tab, download Instinct 2X Solar,
echo and then run this file again.
goto end

:key
echo.
echo === 4 of 5: Developer key
if exist "%KEY%" goto keyok
if not exist "%KEYDIR%" mkdir "%KEYDIR%"
java tools\GenerateKey.java "%KEY%" 2>> "%LOG%"
if exist "%KEY%" goto keynew
echo KEY: failed >> "%LOG%"
echo The key could not be created.
goto end
:keynew
echo Created a new key in "%KEYDIR%".
echo Back it up. Every store update needs this same key. Never share it.
:keyok
echo KEY: ok >> "%LOG%"

echo.
echo === 5 of 5: Build and run
if exist bin\HikerSummit.prg del bin\HikerSummit.prg
rem Left over from an earlier version; the build fails if it is still here
if exist source\HikerSummitDelegate.mc del source\HikerSummitDelegate.mc
call "%SDK%\bin\monkeyc.bat" -f monkey.jungle -d instinct2x -o bin\HikerSummit.prg -y "%KEY%" -w > "%BUILDLOG%" 2>&1
type "%BUILDLOG%"
if exist bin\HikerSummit.prg goto built
echo BUILD: failed >> "%LOG%"
echo The build failed. Tell Claude, who can read the log.
goto end
:built
echo BUILD: ok >> "%LOG%"
tasklist /fi "imagename eq simulator.exe" 2> nul | find /i "simulator.exe" > nul && goto simready
echo Built. Starting the simulator. This takes about 15 seconds.
start "" "%SDK%\bin\simulator.exe"
timeout /t 15 /nobreak > nul
:simready
echo Loading the watch face.
start "Hiker Summit" /min cmd /c ""%SDK%\bin\monkeydo.bat" bin\HikerSummit.prg instinct2x > bin\run.log 2>&1"
echo The watch face should appear in the simulator.

:end
echo Finished %DATE% %TIME% >> "%LOG%"
echo.
pause
exit /b

:findjava
set "HAVEJAVA="
java -version > nul 2>&1 && set "HAVEJAVA=1"
if defined HAVEJAVA exit /b
for /d %%D in ("%ProgramFiles%\Microsoft\jdk-17*") do if exist "%%D\bin\java.exe" set "JDK=%%D"
if not defined JDK exit /b
set "PATH=%JDK%\bin;%PATH%"
set "HAVEJAVA=1"
exit /b
