@echo off
rem Double-click to start the guild companion. What it does and what it sends: README.md
rem This file only finds Python (or installs it, if your PC has none) and then starts companion.py.
cd /d "%~dp0"
title Guild companion

call :findpython
if defined PY goto start
echo The companion needs Python. Installing it now ^(once, about a minute^)...
winget install -e --id Python.Python.3.12 --scope user --silent --accept-package-agreements --accept-source-agreements
call :findpython
if defined PY goto start
echo That did not work. Install Python from https://www.python.org/downloads/ and start this file again.
pause
exit /b 1

:start
%PY% companion.py & echo. & echo The companion has stopped. & pause & exit /b

:findpython
set "PY="
call :try py -3
if not defined PY call :try python
for /d %%D in ("%LocalAppData%\Programs\Python\Python3*" "%ProgramFiles%\Python3*") do if not defined PY call :try "%%~D\python.exe"
exit /b

:try
%* -c "import sys; sys.exit(sys.version_info < (3, 11))" >nul 2>nul && set PY=%*
exit /b
