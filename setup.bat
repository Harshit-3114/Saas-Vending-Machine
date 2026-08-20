@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion

REM SaaS Vending Machine - Windows Setup Script
REM Checks for and installs required dependencies

echo.
echo ==========================================
echo SaaS VENDING MACHINE - Setup
echo Checking and Installing Dependencies
echo ==========================================
echo.

set "MISSING_TOOLS="
set "INSTALL_NEEDED=0"

REM Check if running as administrator
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo [WARNING] Running without administrator privileges.
    echo Some tools may require admin rights to install.
    echo.
)

REM Function to check if a command exists
call :CheckCommand winget WINGET_FOUND
if "!WINGET_FOUND!"=="0" (
    echo [ERROR] Windows Package Manager (winget) not found.
    echo Please update to Windows 10 version 1809 or later, or install winget manually.
    echo Visit: https://docs.microsoft.com/en-us/windows/package-manager/winget/
    pause
    exit /b 1
)

echo [INFO] Windows Package Manager found.
echo.

REM Check for Git
:CheckGit
call :CheckCommand git GIT_FOUND
if "!GIT_FOUND!"=="1" (
    call :GetVersion git version "git version" 2
    echo [OK] Git found: !version!
) else (
    echo [MISSING] Git not found
    echo [INFO] Installing Git...
    call :InstallTool Git.Git "Git"
    if "!INSTALL_STATUS!"=="0" (
        echo [OK] Git installed successfully
    ) else (
        echo [ERROR] Failed to install Git
        set "MISSING_TOOLS=!MISSING_TOOLS! Git"
    )
)

REM Check for AWS CLI
:CheckAWS
call :CheckCommand aws AWS_FOUND
if "!AWS_FOUND!"=="1" (
    for /f "tokens=1-2 delims=/ " %%a in ('aws --version 2^>^&1') do (
        echo [OK] AWS CLI found: %%a %%b
    )
) else (
    echo [MISSING] AWS CLI not found
    echo [INFO] Installing AWS CLI...
    call :InstallTool Amazon.AWSCLI "AWS CLI"
    if "!INSTALL_STATUS!"=="0" (
        echo [OK] AWS CLI installed successfully
    ) else (
        echo [ERROR] Failed to install AWS CLI
        set "MISSING_TOOLS=!MISSING_TOOLS! AWS CLI"
    )
)

REM Check for Terraform
:CheckTerraform
call :CheckCommand terraform TERRAFORM_FOUND
if "!TERRAFORM_FOUND!"=="1" (
    for /f "tokens=1-2" %%a in ('terraform version 2^>^&1 ^| findstr "Terraform"') do (
        echo [OK] Terraform found: %%b
    )
) else (
    echo [MISSING] Terraform not found
    echo [INFO] Installing Terraform...
    call :InstallTool HashiCorp.Terraform "Terraform"
    if "!INSTALL_STATUS!"=="0" (
        echo [OK] Terraform installed successfully
    ) else (
        echo [ERROR] Failed to install Terraform
        set "MISSING_TOOLS=!MISSING_TOOLS! Terraform"
    )
)

REM Check for kubectl
:CheckKubectl
call :CheckCommand kubectl KUBECTL_FOUND
if "!KUBECTL_FOUND!"=="1" (
    for /f "tokens=1" %%a in ('kubectl version --client 2^>nul ^| findstr "Client Version"') do (
        echo [OK] kubectl found: %%a
    )
) else (
    echo [MISSING] kubectl not found
    echo [INFO] Installing kubectl...
    call :InstallTool Kubernetes.kubectl "kubectl"
    if "!INSTALL_STATUS!"=="0" (
        echo [OK] kubectl installed successfully
    ) else (
        echo [ERROR] Failed to install kubectl
        set "MISSING_TOOLS=!MISSING_TOOLS! kubectl"
    )
)

REM Check for Python (needed for Ansible)
:CheckPython
call :CheckCommand python PYTHON_FOUND
if "!PYTHON_FOUND!"=="1" (
    for /f "tokens=2" %%a in ('python --version 2^>^&1') do (
        echo [OK] Python found: %%a
    )
    
    REM Check for pip
    call :CheckCommand pip PIP_FOUND
    if "!PIP_FOUND!"=="1" (
        echo [OK] pip found
        
        REM Check for Ansible
        call :CheckCommand ansible ANSIBLE_FOUND
        if "!ANSIBLE_FOUND!"=="1" (
            for /f "tokens=2" %%a in ('ansible --version 2^>^&1 ^| findstr "ansible"') do (
                echo [OK] Ansible found: %%a
            )
        ) else (
            echo [MISSING] Ansible not found
            echo [INFO] Installing Ansible via pip...
            pip install ansible --user
            if !errorLevel! equ 0 (
                echo [OK] Ansible installed successfully
            ) else (
                echo [ERROR] Failed to install Ansible
                set "MISSING_TOOLS=!MISSING_TOOLS! Ansible"
            )
        )
    ) else (
        echo [MISSING] pip not found
        echo [INFO] Installing pip...
        python -m ensurepip --upgrade
        if !errorLevel! equ 0 (
            echo [OK] pip installed successfully
        ) else (
            echo [ERROR] Failed to install pip
            set "MISSING_TOOLS=!MISSING_TOOLS! pip Ansible"
        )
    )
) else (
    echo [MISSING] Python not found
    echo [INFO] Installing Python...
    call :InstallTool Python.Python.3 "Python 3"
    if "!INSTALL_STATUS!"=="0" (
        echo [OK] Python installed successfully
        echo [INFO] Please restart this script to continue installation
        pause
        exit /b 0
    ) else (
        echo [ERROR] Failed to install Python
        set "MISSING_TOOLS=!MISSING_TOOLS! Python Ansible"
    )
)

REM Check for Docker
:CheckDocker
call :CheckCommand docker DOCKER_FOUND
if "!DOCKER_FOUND!"=="1" (
    for /f "tokens=3" %%a in ('docker --version') do (
        echo [OK] Docker found: %%a
    )
) else (
    echo [MISSING] Docker not found
    echo [INFO] Docker Desktop is recommended for this project
    echo Download from: https://www.docker.com/products/docker-desktop
    echo.
    set /p install_docker="Would you like to open the download page? (Y/N): "
    if /i "!install_docker!"=="Y" (
        start https://www.docker.com/products/docker-desktop
    )
    set "MISSING_TOOLS=!MISSING_TOOLS! Docker"
)

echo.
echo ==========================================
echo Setup Summary
echo ==========================================

if "!MISSING_TOOLS!"=="" (
    echo.
    echo [SUCCESS] All required tools are installed!
    echo.
    echo Next steps:
    echo 1. Configure AWS credentials: aws configure
    echo 2. Run AWS prerequisites setup: start.bat or start.ps1
    echo 3. Create your first tenant: ./start.sh create --name mytenant
    echo.
    echo To get started, run: start.bat
    pause
    exit /b 0
) else (
    echo.
    echo [WARNING] Some tools could not be installed:
    echo !MISSING_TOOLS!
    echo.
    echo Please install these tools manually:
    echo - Git: https://git-scm.com/download/win
    echo - AWS CLI: https://aws.amazon.com/cli/
    echo - Terraform: https://www.terraform.io/downloads
    echo - kubectl: https://kubernetes.io/docs/tasks/tools/
    echo - Python: https://www.python.org/downloads/
    echo - Ansible: pip install ansible
    echo.
    pause
    exit /b 1
)

REM ==========================================
REM Functions
REM ==========================================

:CheckCommand
set "%2=0"
where %1 >nul 2>nul
if !errorLevel! equ 0 set "%2=1"
goto :eof

:GetVersion
set "%2="
for /f "tokens=*" %%a in ('%1 --version 2^>^&1 ^| findstr /i "%3"') do (
    for /f "tokens=%4" %%b in ("%%a") do (
        set "%2=%%b"
        goto :eof
    )
)
goto :eof

:InstallTool
set "INSTALL_STATUS=1"
echo [INFO] Installing %2 via winget...
echo This may take a few minutes...
echo.
winget install --id %1 --accept-package-agreements --accept-source-agreements --silent
set "INSTALL_STATUS=!errorLevel!"
if !INSTALL_STATUS! neq 0 (
    echo [WARNING] Winget installation may have failed. Trying manual install...
    echo Please manually install %2 and press any key to continue...
    pause >nul
    call :CheckCommand %1 CHECK_AGAIN
    if "!CHECK_AGAIN!"=="1" set "INSTALL_STATUS=0"
)
goto :eof