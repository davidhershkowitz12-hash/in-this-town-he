@echo off
rem Starts StudioMCP.exe from the newest Roblox Studio version folder (the folder name changes on every Studio update).
for /f "delims=" %%d in ('dir /b /ad /o-d "%LOCALAPPDATA%\Roblox\Versions"') do (
  if exist "%LOCALAPPDATA%\Roblox\Versions\%%d\StudioMCP.exe" (
    "%LOCALAPPDATA%\Roblox\Versions\%%d\StudioMCP.exe" %*
    exit /b
  )
)
echo StudioMCP.exe not found: install Roblox Studio first. 1>&2
exit /b 1
