@echo off
setlocal EnableExtensions

set "ROOT_DIR=%~dp0"
set "INSTALL_SCRIPT=%ROOT_DIR%scripts\Install.ps1"
set "LOG_DIR=%ROOT_DIR%logs"

powershell.exe -NoProfile -Command "if ((New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { exit 0 } else { exit 1 }"
if not errorlevel 1 goto :runSetup

echo Requesting administrator privileges...
set "SETUP_LAUNCHER=%~f0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { $process = Start-Process -FilePath $env:SETUP_LAUNCHER -Verb RunAs -Wait -PassThru; exit $process.ExitCode } catch { exit 11 }"
exit /b %ERRORLEVEL%

:runSetup

if not exist "%INSTALL_SCRIPT%" (
    echo ERROR: Installation script not found: "%INSTALL_SCRIPT%"
    pause
    exit /b 10
)

echo Starting Windows 11 software setup...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%INSTALL_SCRIPT%"
set "EXIT_CODE=%ERRORLEVEL%"

echo.
if "%EXIT_CODE%"=="0" (
    echo Setup completed successfully.
) else if "%EXIT_CODE%"=="3010" (
    echo Setup completed successfully. A manual restart is required.
) else (
    echo Setup failed with exit code %EXIT_CODE%.
)
echo Logs: "%LOG_DIR%"
echo.
pause
exit /b %EXIT_CODE%
