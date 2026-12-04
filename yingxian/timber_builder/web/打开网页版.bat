@echo off
setlocal
cd /d "%~dp0"
where py >nul 2>nul
if errorlevel 1 goto try_python
py -3 -c "import sys; sys.exit(sys.version_info.major != 3)" >nul 2>nul
if errorlevel 1 goto try_python
py -3 "%~dp0serve.py" %*
if errorlevel 1 pause
exit /b

:try_python
where python >nul 2>nul
if errorlevel 1 goto missing_python
python -c "import sys; sys.exit(sys.version_info.major != 3)" >nul 2>nul
if errorlevel 1 goto missing_python
python "%~dp0serve.py" %*
if errorlevel 1 pause
exit /b

:missing_python
echo Python 3 was not found. Install Python 3, then run this file again.
echo Alternatively, host this entire folder on a static HTTPS website.
pause
exit /b 1
