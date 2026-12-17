@echo off
setlocal
pushd "%~dp0" || exit /b 1
"runtime\Godot.exe" --main-pack "NairobiUnderground.pck"
set "gameExit=%errorlevel%"
popd
exit /b %gameExit%
