@echo off
REM WinPermit Installer Build Script
REM Requires Inno Setup to be installed
REM Download from: https://jrsoftware.org/isinfo.php

setlocal enabledelayedexpansion

echo ========================================
echo   WinPermit Installer Builder
echo ========================================
echo.

REM Check if Inno Setup is installed
set "ISCC="

REM Check common installation paths
if exist "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" (
    set "ISCC=C:\Program Files (x86)\Inno Setup 6\ISCC.exe"
)
if exist "C:\Program Files\Inno Setup 6\ISCC.exe" (
    set "ISCC=C:\Program Files\Inno Setup 6\ISCC.exe"
)

if "%ISCC%"=="" (
    echo ERROR: Inno Setup not found!
    echo.
    echo Please install Inno Setup 6 from:
    echo   https://jrsoftware.org/isdl.php
    echo.
    pause
    exit /b 1
)

echo Found Inno Setup: %ISCC%
echo.

REM Check if release build exists
if not exist "..\build\windows\x64\runner\Release\winpermit.exe" (
    echo ERROR: Release build not found!
    echo.
    echo Please run 'flutter build windows --release' first
    echo Or run build_release.bat from the project root
    echo.
    pause
    exit /b 1
)

echo Building installer...
echo.

"%ISCC%" winpermit_setup.iss

if %ERRORLEVEL% neq 0 (
    echo.
    echo ERROR: Installer build failed!
    pause
    exit /b 1
)

echo.
echo ========================================
echo   Installer built successfully!
echo   Output: installer\Output\WinPermit_Setup_1.0.0.exe
echo ========================================
echo.

pause
