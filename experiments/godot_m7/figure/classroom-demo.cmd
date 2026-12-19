@echo off
setlocal
cd /d "%~dp0"
if exist ".venv\Scripts\python.exe" (
    ".venv\Scripts\python.exe" run.py --classroom-demo --blue
) else (
    python run.py --classroom-demo --blue
)
if errorlevel 1 pause
