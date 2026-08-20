@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion
cd /d "%~dp0"

REM SaaS Vending Machine - Create Local Tenant

set "TENANT_NAME=%~1"
set "TENANT_TIER=%~2"

if "%TENANT_NAME%"=="" (
    echo Usage: create_local_tenant.bat [tenant_name] [tier]
    echo Example: create_local_tenant.bat mycompany standard
    echo.
    echo Available tiers: basic, standard, premium
    exit /b 1
)

if "%TENANT_TIER%"=="" set "TENANT_TIER=standard"

echo.
echo +==========================================+
echo ^| Creating Local Tenant ^|
echo +==========================================+
echo.
echo Tenant Name: %TENANT_NAME%
echo Tier: %TENANT_TIER%
echo.

REM Find Git Bash
set "GIT_BASH="
if exist "C:\Program Files\Git\bin\bash.exe" set "GIT_BASH=C:\Program Files\Git\bin\bash.exe"
if exist "C:\Program Files (x86)\Git\bin\bash.exe" set "GIT_BASH=C:\Program Files (x86)\Git\bin\bash.exe"
if exist "%LOCALAPPDATA%\Programs\Git\bin\bash.exe" set "GIT_BASH=%LOCALAPPDATA%\Programs\Git\bin\bash.exe"

if "%GIT_BASH%"=="" (
    echo [ERROR] Git Bash not found!
    pause
    exit /b 1
)

REM Create temp script
set "TEMP_SCRIPT=%TEMP%\saas_create_%RANDOM%.sh"
(
echo #!/bin/bash
echo export RUN_MODE="local"
echo cd "$(cygpath -u '%CD%')"
echo ./scripts/create-local-tenant.sh --name "%TENANT_NAME%" --tier "%TENANT_TIER%"
echo exit $?
) > "%TEMP_SCRIPT%"

echo Running create-local-tenant.sh...
echo.
"%GIT_BASH%" "%TEMP_SCRIPT%"
set "RESULT=%ERRORLEVEL%"
del "%TEMP_SCRIPT%" 2>nul

if %RESULT% equ 0 (
    echo.
    echo [SUCCESS] Tenant '%TENANT_NAME%' created successfully!
) else (
    echo.
    echo [WARNING] Tenant creation may have completed with warnings.
)

echo.
pause
