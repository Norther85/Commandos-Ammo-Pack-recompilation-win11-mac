@echo off
rem build.cmd bel|btcod: configure and build that game's 32-bit host with MSVC
rem and Ninja, into <game>\build. The compiler itself is the 64-bit-hosted one
rem (amd64_x86): the 32-bit cl.exe runs out of heap on a 400-function chunk of
rem the full lift (C1002 in pass 2). ..\build.ps1 does this and all before it.
rem Needs Visual Studio 2022 (any edition, or the Build Tools) with the C++ x86 tools.
setlocal
if not exist "%~dp0%~1\CMakeLists.txt" (echo usage: build.cmd bel^|btcod & exit /b 1)
if "%~1"=="" (echo usage: build.cmd bel^|btcod & exit /b 1)
cd /d "%~dp0%~1"
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -products * -property installationPath`) do set "VS=%%i"
if not defined VS (echo Visual Studio 2022 not found & exit /b 1)
call "%VS%\VC\Auxiliary\Build\vcvarsall.bat" amd64_x86 >nul || exit /b 1
if not defined BUILD_DIR set "BUILD_DIR=build"
if not defined BUILD_TYPE set "BUILD_TYPE=RelWithDebInfo"
cmake -S . -B %BUILD_DIR% -G Ninja -DCMAKE_BUILD_TYPE=%BUILD_TYPE% %CMAKE_ARGS% || exit /b 1
cmake --build %BUILD_DIR%
