@echo off
setlocal enabledelayedexpansion
title Roulette AI Predictor - Full Stack Launcher
echo ============================================================
echo   Roulette AI Predictor - Full Stack Launcher
echo   Starts:
echo     [1] XGBoost Python Service  (port 3030)
echo     [2] Next.js Web App         (port 3000)
echo ============================================================
echo.

REM ---- Resolve project root (where this .bat lives) ----
set "ROOT=%~dp0"
set "ROOT=%ROOT:~0,-1%"
set "XGB_DIR=%ROOT%\mini-services\xgboost-service"

REM ============================================================
REM  FIND A COMPATIBLE PYTHON (3.11 / 3.12 / 3.13 only)
REM ============================================================
REM  Python 3.14+ and beta versions do NOT have pre-built wheels for
REM  numpy / xgboost / scikit-learn. We MUST use a stable version.
REM
REM  Search order:
REM    1. PYTHON_PATH env var (if the user set it manually)
REM    2. py -3.12  (Python launcher, official installer)
REM    3. py -3.11
REM    4. py -3.13
REM    5. python    (whatever is on PATH — we'll verify version)
REM ============================================================

set "PYTHON="
set "PYTHON_VER="

REM 1) Manual override
if defined PYTHON_PATH (
    if exist "%PYTHON_PATH%" (
        set "PYTHON=%PYTHON_PATH%"
        echo [TRY] Using PYTHON_PATH = %PYTHON_PATH%
        for /f "tokens=*" %%v in ('"%PYTHON_PATH%" -c "import sys;print('%d.%d'%sys.version_info[:2])" 2^>nul') do set "PYTHON_VER=%%v"
    )
)

REM 2-4) Try py launcher with specific versions
if "%PYTHON%"=="" (
    where py >nul 2>&1
    if !errorlevel! equ 0 (
        for %%V in (3.12 3.11 3.13) do (
            if "!PYTHON!"=="" (
                py -%%V -c "import sys" >nul 2>&1
                if !errorlevel! equ 0 (
                    set "PYTHON=py -%%V"
                    set "PYTHON_VER=%%V"
                    echo [TRY] Found py -%%V
                )
            )
        )
    )
)

REM 5) Fallback: plain python / python3
if "%PYTHON%"=="" (
    where python >nul 2>&1
    if !errorlevel! equ 0 (
        set "PYTHON=python"
        for /f "tokens=*" %%v in ('python -c "import sys;print('%%d.%%d'%%sys.version_info[:2])" 2^>nul') do set "PYTHON_VER=%%v"
    ) else (
        where python3 >nul 2>&1
        if !errorlevel! equ 0 (
            set "PYTHON=python3"
            for /f "tokens=*" %%v in ('python3 -c "import sys;print('%%d.%%d'%%sys.version_info[:2])" 2^>nul') do set "PYTHON_VER=%%v"
        )
    )
)

REM ---- Validate version ----
if "%PYTHON%"=="" (
    echo.
    echo [ERROR] No Python found on this system.
    echo.
    echo Please install PYTHON 3.12 (stable) from:
    echo   https://www.python.org/downloads/release/python-3120/
    echo.
    echo During install, CHECK:
    echo   [x] "Add Python to PATH"
    echo   [x] "Add Python to environment variables"
    echo.
    echo After installing, close and reopen this terminal, then run start.bat again.
    echo.
    pause
    exit /b 1
)

echo [OK] Python: %PYTHON%
%PYTHON% --version
echo.

REM ---- Check version compatibility (3.11 / 3.12 / 3.13 only) ----
set "VER_OK=0"
for %%V in (3.11 3.12 3.13) do (
    if "%PYTHON_VER%"=="%%V" set "VER_OK=1"
)

if "%VER_OK%"=="0" (
    echo ============================================================
    echo  [WARNING] Incompatible Python version: %PYTHON_VER%
    echo ============================================================
    echo.
    echo  numpy / xgboost / scikit-learn do NOT have pre-built wheels
    echo  for Python %PYTHON_VER%. The install will try to build from
    echo  source and FAIL without a C compiler.
    echo.
    echo  SOLUTION: Install Python 3.12 (stable) from:
    echo    https://www.python.org/downloads/release/python-3120/
    echo.
    echo  During install, CHECK:
    echo    [x] "Add Python to PATH"
    echo.
    echo  Then close this window and run start.bat again.
    echo.
    echo  ---
    echo  If you want to try anyway (will likely fail), press a key.
    echo  Otherwise close this window.
    echo ============================================================
    pause
)

REM ============================================================
REM  FIND Node / Bun
REM ============================================================
set "RUNNER="
where bun >nul 2>&1
if %errorlevel% equ 0 (
    set "RUNNER=bun"
) else (
    where npm >nul 2>&1
    if !errorlevel! equ 0 set "RUNNER=npm"
)
if "%RUNNER%"=="" (
    echo [ERROR] Neither bun nor npm found. Install Node.js 18+ from https://nodejs.org/
    pause
    exit /b 1
)
echo [OK] JS runner: %RUNNER%
echo.

REM ============================================================
REM  INSTALL PYTHON DEPENDENCIES
REM ============================================================
echo [1/4] Installing Python dependencies...
echo       Using requirements.txt (--only-binary to avoid source builds)...
cd /d "%XGB_DIR%"
%PYTHON% -m pip install --upgrade pip --quiet
%PYTHON% -m pip install -r requirements.txt --only-binary :all: --quiet
if !errorlevel! neq 0 (
    echo.
    echo [WARN] --only-binary failed. Retrying with normal install (may try source build)...
    %PYTHON% -m pip install -r requirements.txt --quiet
)
echo       Done.
echo.

REM ============================================================
REM  INSTALL NODE DEPENDENCIES
REM ============================================================
if not exist "%ROOT%\node_modules" (
    echo [2/4] Installing Node dependencies (this may take a few minutes)...
    cd /d "%ROOT%"
    if "%RUNNER%"=="bun" ( bun install ) else ( npm install )
    echo       Done.
) else (
    echo [2/4] Node dependencies already installed. Skipping.
)
echo.

REM ============================================================
REM  LOAD .env
REM ============================================================
set "ENV_FILE=%ROOT%\.env"
if exist "%ENV_FILE%" (
    echo [3/4] Loading .env from %ENV_FILE%
    for /f "usebackq tokens=1,* delims==" %%a in ("%ENV_FILE%") do (
        set "line=%%a"
        if not "!line:~0,1!"=="#" if not "%%a"=="" set "%%a=%%b"
    )
    if defined NEXT_PUBLIC_SUPABASE_URL (
        echo       NEXT_PUBLIC_SUPABASE_URL is set ^→ ONLINE Supabase learning DB
    ) else (
        echo       NEXT_PUBLIC_SUPABASE_URL is empty ^→ local SQLite fallback
    )
) else (
    echo [3/4] WARNING: .env not found ^— xgboost-service will use local SQLite
)
echo.

REM ============================================================
REM  START XGBOOST SERVICE (new window)
REM ============================================================
echo [4/4] Starting XGBoost service (port 3030) in a new window...
REM  If PYTHON contains a space (e.g. "py -3.12"), we need to pass it correctly.
start "XGBoost Service (port 3030)" cmd /k "cd /d "%XGB_DIR%" && %PYTHON% index.py"
timeout /t 3 /nobreak >nul
echo       XGBoost service launching...
echo.

REM ============================================================
REM  START NEXT.JS (this window, foreground)
REM ============================================================
echo ============================================================
echo   Starting Next.js Web App on port 3000...
echo.
echo   ^>^> Open your browser to:  http://localhost:3000
echo.
echo   (Server URL http://localhost:3030 is auto-detected by the app.
echo    You do NOT need to type it manually.)
echo.
echo   Close THIS window to stop Next.js.
echo   Close the XGBoost window to stop the Python service.
echo ============================================================
echo.

cd /d "%ROOT%"
if "%RUNNER%"=="bun" ( bun run dev ) else ( npm run dev )

pause
