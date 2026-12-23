@echo off
setlocal
cd /d "%~dp0"
if exist ".venv\Scripts\python.exe" goto deps
where py >nul 2>&1
if errorlevel 1 goto fallback
py -3 -m venv .venv
if not errorlevel 1 goto deps
:fallback
python -m venv .venv
if errorlevel 1 goto fail
:deps
".venv\Scripts\python.exe" -c "from importlib.metadata import version; import PySide6, pypdfium2; assert PySide6.__version__=='6.10.1' and version('pypdfium2')=='5.15.2'" >nul 2>&1
if not errorlevel 1 goto run
echo Installing HelpFlow dependencies...
".venv\Scripts\python.exe" -m pip install --disable-pip-version-check -r requirements.txt
if errorlevel 1 goto fail
:run
".venv\Scripts\python.exe" main.py %*
if errorlevel 1 goto fail
exit /b 0
:fail
echo Startup failed. Check Python 3.11-3.13 x64 and your internet connection.
pause
exit /b 1
