@echo off
setlocal enabledelayedexpansion

:: Setup error log
set LOG_FILE=%~dp0build_errors.log
echo WinPermit Build Log - %date% %time% > "%LOG_FILE%"
echo ============================================ >> "%LOG_FILE%"

echo ============================================
echo    WinPermit Build Script
echo ============================================
echo.

:: Check if Flutter is available
where flutter >nul 2>nul
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] Flutter not found in PATH! >> "%LOG_FILE%"
    echo [ERROR] Flutter not found in PATH!
    echo Please install Flutter and add it to your PATH.
    echo Download from: https://flutter.dev/docs/get-started/install/windows
    pause
    exit /b 1
)

:: Check if CMake is available
where cmake >nul 2>nul
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] CMake not found in PATH! >> "%LOG_FILE%"
    echo [ERROR] CMake not found in PATH!
    echo Please install CMake or Visual Studio 2022.
    pause
    exit /b 1
)

echo [1/5] Building Native DLL...
echo.

cd /d "%~dp0native"

:: Clean build directory to avoid generator mismatch
if exist build rmdir /s /q build
mkdir build
cd build

:: Try VS 2026 first, then VS 2022, then VS 2019
echo Configuring with CMake... >> "%LOG_FILE%"
cmake -G "Visual Studio 18 2026" -A x64 .. 2>> "%LOG_FILE%"
if %ERRORLEVEL% NEQ 0 (
    echo VS 2026 not found, trying Visual Studio 2022...
    echo VS 2026 not found, trying VS 2022... >> "%LOG_FILE%"
    cd ..
    rmdir /s /q build
    mkdir build
    cd build
    cmake -G "Visual Studio 17 2022" -A x64 .. 2>> "%LOG_FILE%"
)
if %ERRORLEVEL% NEQ 0 (
    echo VS 2022 not found, trying Visual Studio 2019...
    echo VS 2022 not found, trying VS 2019... >> "%LOG_FILE%"
    cd ..
    rmdir /s /q build
    mkdir build
    cd build
    cmake -G "Visual Studio 16 2019" -A x64 .. 2>> "%LOG_FILE%"
)

if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] CMake configuration failed! >> "%LOG_FILE%"
    echo [ERROR] CMake configuration failed!
    echo Make sure Visual Studio is installed with C++ workload.
    echo See build_errors.log for details.
    pause
    exit /b 1
)

echo Building native DLL... >> "%LOG_FILE%"
cmake --build . --config Release 2>> "%LOG_FILE%"
if %ERRORLEVEL% NEQ 0 (
    echo. >> "%LOG_FILE%"
    echo [ERROR] Native DLL build failed! >> "%LOG_FILE%"
    echo [ERROR] Native DLL build failed!
    echo See build_errors.log for details.
    pause
    exit /b 1
)

echo.
echo [2/5] Native DLL built successfully!
echo.

:: Go back to project root
cd /d "%~dp0"

echo [3/5] Getting Flutter dependencies...
echo.
echo Getting Flutter dependencies... >> "%LOG_FILE%"
call flutter pub get 2>> "%LOG_FILE%"
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] Flutter pub get failed! >> "%LOG_FILE%"
    echo [ERROR] Flutter pub get failed!
    echo See build_errors.log for details.
    pause
    exit /b 1
)

echo.
echo [4/5] Building Flutter Windows app...
echo.
echo Building Flutter Windows app... >> "%LOG_FILE%"
call flutter build windows --release 2>> "%LOG_FILE%"
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] Flutter build failed! >> "%LOG_FILE%"
    echo [ERROR] Flutter build failed!
    echo See build_errors.log for details.
    pause
    exit /b 1
)

echo.
echo [5/5] Copying native DLL to output...
echo.

set OUTPUT_DIR=%~dp0build\windows\x64\runner\Release
copy /Y "%~dp0native\build\Release\winpermit_core.dll" "%OUTPUT_DIR%\" >nul 2>nul

if exist "%OUTPUT_DIR%\winpermit.exe" (
    echo ============================================
    echo    BUILD SUCCESSFUL!
    echo ============================================
    echo.
    echo Executable location:
    echo   %OUTPUT_DIR%\winpermit.exe
    echo.
    echo To run the app:
    echo   1. Navigate to the Release folder
    echo   2. Run winpermit.exe as Administrator
    echo.
    echo Or run now with:
    echo   start "" "%OUTPUT_DIR%\winpermit.exe"
    echo.
    echo BUILD SUCCESSFUL >> "%LOG_FILE%"
) else (
    echo [ERROR] Build completed but executable not found! >> "%LOG_FILE%"
    echo [ERROR] Build completed but executable not found!
)

pause
