@echo off
REM Build script for WinPermit native DLL

echo Building WinPermit Native Core...

if not exist build mkdir build
cd build

REM Configure with CMake
cmake -G "Visual Studio 18 2026" -A x64 ..
if %ERRORLEVEL% NEQ 0 (
    echo CMake configuration failed!
    exit /b 1
)

REM Build Release
cmake --build . --config Release
if %ERRORLEVEL% NEQ 0 (
    echo Build failed!
    exit /b 1
)

echo.
echo Build successful!
echo DLL location: build\Release\winpermit_core.dll

cd ..
