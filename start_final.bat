@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion
REM SaaS Vending Machine - Final Unified Launcher
REM Supports both Local (Kind) and AWS modes with TUI and CLI interfaces

cd /d "%~dp0"

REM Initialize mode variable
set "RUN_MODE="
set "USE_TUI=1"
set "GIT_BASH="

REM Find Git Bash
if exist "C:\Program Files\Git\bin\bash.exe" (
    set "GIT_BASH=C:\Program Files\Git\bin\bash.exe"
)
if exist "C:\Program Files (x86)\Git\bin\bash.exe" (
    set "GIT_BASH=C:\Program Files (x86)\Git\bin\bash.exe"
)
if exist "%LOCALAPPDATA%\Programs\Git\bin\bash.exe" (
    set "GIT_BASH=%LOCALAPPDATA%\Programs\Git\bin\bash.exe"
)

if "%GIT_BASH%"=="" (
    echo [ERROR] Git for Windows not found!
    echo Please install from: https://git-scm.com/download/win
    pause
    exit /b 1
)

REM Convert line endings first
set "TEMP_SCRIPT=%TEMP%\saas_fix_%RANDOM%.sh"
(
echo #!/bin/bash
echo sed -i 's/\r$//' start.sh scripts/*.sh 2^>/dev/null ^|^| true
) > "%TEMP_SCRIPT%"
call "%GIT_BASH%" "%TEMP_SCRIPT%" 2>nul
del "%TEMP_SCRIPT%" 2>nul

REM ==========================================
REM MAIN MENU
REM ==========================================
:main_menu
cls
echo.
echo +==========================================+
echo ^| SaaS VENDING MACHINE v2.0 ^|
echo ^| Unified Launcher ^|
echo +==========================================+
echo.
echo Select deployment mode:
echo.
echo [1] LOCAL MODE  ^(Kind/Kubernetes^)
echo     - Run on local machine
echo     - Free, no AWS account needed
echo     - Best for development/testing
echo.
echo [2] AWS MODE  ^(Amazon Web Services^)
echo     - Production-ready infrastructure
echo     - Requires AWS credentials
echo     - Incurs AWS charges
echo.
echo [T] Launch TUI Dashboard  ^(Recommended^)
echo     - Beautiful terminal interface
echo     - Interactive management
echo.
echo [Q] Quit
echo.
set /p mode_choice="Enter your choice (1, 2, T, or Q): "

if /i "%mode_choice%"=="1" goto setup_local_mode
if /i "%mode_choice%"=="2" goto setup_aws_mode
if /i "%mode_choice%"=="T" goto launch_tui
if /i "%mode_choice%"=="t" goto launch_tui
if /i "%mode_choice%"=="Q" goto end
if /i "%mode_choice%"=="q" goto end
goto main_menu

REM ==========================================
REM LAUNCH TUI
REM ==========================================
:launch_tui
cls
echo.
echo +==========================================+
echo ^| LAUNCHING TUI DASHBOARD ^|
echo +==========================================+
echo.
echo Checking Python and dependencies...
echo.

REM Check Python
python --version >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo [ERROR] Python not found!
    echo Please install Python from: https://python.org/downloads
    echo.
    pause
    goto main_menu
)

echo [OK] Python found

REM Check rich library
python -c "import rich" >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo [INFO] Installing rich library...
    pip install rich -q
    if !ERRORLEVEL! neq 0 (
        echo [WARNING] Could not install rich. Falling back to CLI mode.
        pause
        goto main_menu
    )
)

echo [OK] Dependencies satisfied
echo.
echo Launching TUI Dashboard...
echo.
timeout /t 1 /nobreak >nul

REM Run TUI with mode selection
set "RUN_MODE=local"
python tui-dashboard.py

if !ERRORLEVEL! equ 0 (
    goto main_menu
) else (
    echo.
    echo [WARNING] TUI exited with errors. Falling back to CLI mode.
    pause
    goto main_menu
)

REM ==========================================
REM LOCAL MODE SETUP
REM ==========================================
:setup_local_mode
set "RUN_MODE=local"
cls
echo.
echo +==========================================+
echo ^| LOCAL MODE SETUP ^|
echo +==========================================+
echo.
echo Checking local prerequisites...
echo.

set "LOCAL_MISSING="

REM Check for Docker
call :CheckCommand docker DOCKER_FOUND
if "!DOCKER_FOUND!"=="0" (
    echo [MISSING] Docker is required for local mode
    set "LOCAL_MISSING=!LOCAL_MISSING! Docker"
) else (
    echo [INFO] Checking if Docker is running...
    docker info >nul 2>nul
    if !ERRORLEVEL! neq 0 (
        echo [ERROR] Docker is installed but not running!
        echo Please start Docker Desktop and wait for it to fully initialize.
        set "LOCAL_MISSING=!LOCAL_MISSING! Docker (not running)"
    ) else (
        echo [OK] Docker found and running
    )
)

REM Check for Kind
call :CheckCommand kind KIND_FOUND
if "!KIND_FOUND!"=="0" (
    echo [MISSING] Kind not found
    echo Installing Kind...
    call :InstallKind
    if "!KIND_FOUND!"=="0" (
        set "LOCAL_MISSING=!LOCAL_MISSING! Kind"
    )
) else (
    echo [OK] Kind found
)

REM Check for kubectl
call :CheckCommand kubectl KUBECTL_FOUND
if "!KUBECTL_FOUND!"=="0" (
    echo [MISSING] kubectl not found
    set "LOCAL_MISSING=!LOCAL_MISSING! kubectl"
) else (
    echo [OK] kubectl found
)

REM Check for Terraform
call :CheckCommand terraform TERRAFORM_FOUND
if "!TERRAFORM_FOUND!"=="0" (
    echo [MISSING] Terraform not found
    set "LOCAL_MISSING=!LOCAL_MISSING! Terraform"
) else (
    echo [OK] Terraform found
)

if not "!LOCAL_MISSING!"=="" (
    echo.
    echo [ERROR] Missing required tools for local mode:
    echo !LOCAL_MISSING!
    echo.
    echo Please run setup.bat to install dependencies,
    echo or install them manually.
    echo.
    pause
    goto main_menu
)

echo.
echo [SUCCESS] Local mode prerequisites satisfied!
echo.
echo Setting up local Kubernetes cluster...
echo.

REM Create Kind cluster if it doesn't exist
set "TEMP_SCRIPT=%TEMP%\saas_local_setup_%RANDOM%.sh"
(
echo #!/bin/bash
echo set -e
echo cd "$(cygpath -u '%CD%')"
echo.
echo # Check if kind cluster exists
echo if kind get clusters 2^>/dev/null ^| grep -q "saas-local"; then
echo     echo "Local cluster already exists"
echo else
echo     echo "Creating local Kind cluster..."
echo     kind create cluster --name saas-local --config kind-config.yaml 2^>/dev/null ^|^| kind create cluster --name saas-local
echo     echo "Cluster created successfully!"
echo fi
echo.
echo # Switch context to local cluster
echo kubectl config use-context kind-saas-local 2^>/dev/null ^|^| echo "Using current context"
echo echo "Switched to local cluster context"
) > "!TEMP_SCRIPT!"

REM Run the bash script and capture result
"%GIT_BASH%" "!TEMP_SCRIPT!"
set "SETUP_RESULT=!ERRORLEVEL!"
del "!TEMP_SCRIPT!" 2>nul

if !SETUP_RESULT! neq 0 (
    echo [ERROR] Failed to set up local cluster
    echo.
    echo Troubleshooting tips:
    echo 1. Make sure Docker is running
    echo 2. Check that kind is installed: kind version
    echo 3. Try manually running: kind create cluster --name saas-local
    echo.
    pause
    goto main_menu
)

echo.
echo [SUCCESS] Local cluster ready!
timeout /t 2 >nul
goto local_menu

REM ==========================================
REM AWS MODE SETUP
REM ==========================================
:setup_aws_mode
set "RUN_MODE=aws"
cls
echo.
echo +==========================================+
echo ^| AWS MODE SETUP ^|
echo +==========================================+
echo.

REM Check for AWS CLI
call :CheckCommand aws AWS_CLI_FOUND
if "!AWS_CLI_FOUND!"=="0" (
    echo [MISSING] AWS CLI not found
    echo.
    echo AWS CLI is required for AWS mode.
    echo Please install it from: https://aws.amazon.com/cli/
    echo.
    set /p install_aws="Would you like to open the download page? (Y/N): "
    if /i "!install_aws!"=="Y" (
        start https://aws.amazon.com/cli/
    )
    pause
    goto main_menu
)

echo [OK] AWS CLI found

REM Check for AWS credentials
echo.
echo Checking AWS credentials...
set "TEMP_SCRIPT=%TEMP%\saas_aws_check_%RANDOM%.sh"
(
echo #!/bin/bash
echo aws sts get-caller-identity ^> /dev/null 2^>^&1
) > "!TEMP_SCRIPT!"
call "%GIT_BASH%" "!TEMP_SCRIPT!"
set "AWS_CRED_VALID=!errorlevel!"
del "!TEMP_SCRIPT!" 2>nul

if !AWS_CRED_VALID! neq 0 (
    echo.
    echo [ERROR] AWS credentials not configured or invalid!
    echo.
    echo Please configure AWS credentials:
    echo.
    echo Option 1: Run 'aws configure'
    echo Option 2: Set environment variables:
    echo   set AWS_ACCESS_KEY_ID=your_key
    echo   set AWS_SECRET_ACCESS_KEY=your_secret
    echo   set AWS_DEFAULT_REGION=us-east-1
    echo.
    set /p config_aws="Would you like to run 'aws configure' now? (Y/N): "
    if /i "!config_aws!"=="Y" (
        aws configure
        goto setup_aws_mode
    )
    pause
    goto main_menu
)

echo [OK] AWS credentials are valid

REM Get AWS account info
for /f "tokens=*" %%a in ('aws sts get-caller-identity --query Account --output text 2^>nul') do (
    set "AWS_ACCOUNT=%%a"
)
echo Account: !AWS_ACCOUNT!

REM Check if AWS prerequisites are set up
echo.
echo Checking AWS prerequisites...
set "TEMP_SCRIPT=%TEMP%\saas_aws_prereq_%RANDOM%.sh"
(
echo #!/bin/bash
echo set -e
echo cd "$(cygpath -u '%CD%')"
echo.
echo AWS_REGION=${AWS_DEFAULT_REGION:-us-east-1}
echo STATE_BUCKET="saas-terraform-state-dev"
echo.
echo # Check for state bucket
echo if aws s3api head-bucket --bucket $STATE_BUCKET --region $AWS_REGION 2^>/dev/null; then
echo     echo "BUCKET_OK"
echo else
echo     echo "BUCKET_MISSING"
echo fi
echo.
echo # Check for DynamoDB table
echo if aws dynamodb describe-table --table-name "saas-terraform-locks-dev" --region $AWS_REGION 2^>/dev/null ^| grep -q "ACTIVE"; then
echo     echo "TABLE_OK"
echo else
echo     echo "TABLE_MISSING"
echo fi
echo.
echo # Check for EKS cluster
echo if aws eks describe-cluster --name "saas-cluster-dev" --region $AWS_REGION 2^>/dev/null ^| grep -q "ACTIVE"; then
echo     echo "CLUSTER_OK"
echo else
echo     echo "CLUSTER_MISSING"
echo fi
) > "!TEMP_SCRIPT!"

set "BUCKET_STATUS=MISSING"
set "TABLE_STATUS=MISSING"
set "CLUSTER_STATUS=MISSING"

for /f "tokens=*" %%a in ('call "%GIT_BASH%" "!TEMP_SCRIPT!"') do (
    if "%%a"=="BUCKET_OK" set "BUCKET_STATUS=OK"
    if "%%a"=="TABLE_OK" set "TABLE_STATUS=OK"
    if "%%a"=="CLUSTER_OK" set "CLUSTER_STATUS=OK"
)

del "!TEMP_SCRIPT!" 2>nul

echo.
echo Prerequisites Status:
echo   S3 State Bucket: !BUCKET_STATUS!
echo   DynamoDB Table: !TABLE_STATUS!
echo   EKS Cluster: !CLUSTER_STATUS!

if "!BUCKET_STATUS!"=="OK" if "!TABLE_STATUS!"=="OK" if "!CLUSTER_STATUS!"=="OK" (
    echo.
    echo [SUCCESS] All AWS prerequisites are configured!
    timeout /t 2 >nul
    goto aws_menu
)

echo.
echo [WARNING] Some AWS prerequisites are missing!
echo.
echo Would you like to set them up now?
echo This will create:
echo   - S3 bucket for Terraform state
echo   - DynamoDB table for state locking
echo   - EKS cluster with worker nodes
echo   - VPC, subnets, and networking
echo.
echo Note: This will incur AWS charges.
echo.
set /p setup_aws="Set up AWS prerequisites now? (Y/N): "

if /i "!setup_aws!"=="Y" (
    goto run_aws_setup
) else (
    echo.
    echo Please run setup manually later:
    echo   ./scripts/setup-aws-prerequisites.sh dev
    echo.
    pause
    goto main_menu
)

REM ==========================================
REM AWS SETUP FLOW
REM ==========================================
:run_aws_setup
cls
echo.
echo +==========================================+
echo ^| SETUP AWS PREREQUISITES ^|
echo +==========================================+
echo.
echo Select environment to set up:
echo [1] Development (dev)
echo [2] Production (prod)
set /p env_choice="Enter choice [1-2, default: 1]: "

if "!env_choice!"=="2" (
    set "ENVIRONMENT=prod"
) else (
    set "ENVIRONMENT=dev"
)

echo.
echo Starting AWS setup for !ENVIRONMENT! environment...
echo This will take 15-20 minutes.
echo.
pause
echo.

set "TEMP_SCRIPT=%TEMP%\saas_aws_setup_%RANDOM%.sh"
(
echo #!/bin/bash
echo set -e
echo cd "$(cygpath -u '%CD%')"
echo ./scripts/setup-aws-prerequisites.sh !ENVIRONMENT!
) > "!TEMP_SCRIPT!"
call "%GIT_BASH%" "!TEMP_SCRIPT!"
set "SETUP_RESULT=!errorlevel!"
del "!TEMP_SCRIPT!" 2>nul

if !SETUP_RESULT! equ 0 (
    echo.
    echo [SUCCESS] AWS setup completed!
    pause
    goto aws_menu
) else (
    echo.
    echo [ERROR] AWS setup failed. Please check the logs above.
    pause
    goto main_menu
)

REM ==========================================
REM LOCAL MODE MENU
REM ==========================================
:local_menu
cls
echo.
echo +==========================================+
echo ^| SaaS VENDING MACHINE [LOCAL MODE] ^|
echo ^| Running on: Kind Cluster ^|
echo +==========================================+
echo.
echo Main Menu:
echo.
echo [1] Create New Tenant
echo [2] List All Tenants
echo [3] Delete Tenant
echo [4] Check Platform Status
echo [5] Create Kind Cluster
echo [6] Delete Kind Cluster
echo [7] View Help
echo [8] Switch to AWS Mode
echo [T] Launch TUI Dashboard
echo [Q] Quit to Main Menu
echo.
set /p choice="Enter your choice: "

if "%choice%"=="1" goto local_create_tenant
if "%choice%"=="2" goto local_list_tenants
if "%choice%"=="3" goto local_delete_tenant
if "%choice%"=="4" goto local_check_status
if "%choice%"=="5" goto local_create_cluster
if "%choice%"=="6" goto local_delete_cluster
if "%choice%"=="7" goto local_show_help
if "%choice%"=="8" goto setup_aws_mode
if /i "%choice%"=="T" goto launch_tui_local
if /i "%choice%"=="t" goto launch_tui_local
if /i "%choice%"=="Q" goto main_menu
if /i "%choice%"=="q" goto main_menu

goto local_menu

:launch_tui_local
set "RUN_MODE=local"
python tui-dashboard.py
goto local_menu

REM ==========================================
REM AWS MODE MENU
REM ==========================================
:aws_menu
cls
echo.
echo +==========================================+
echo ^| SaaS VENDING MACHINE [AWS MODE] ^|
echo ^| Running on: Amazon Web Services ^|
echo +==========================================+
echo.
echo Main Menu:
echo.
echo [1] Create New Tenant
echo [2] List All Tenants
echo [3] Delete Tenant
echo [4] Check Platform Status
echo [5] Run Setup/Prerequisites Check
echo [6] View Help
echo [7] Visualize Tenant Architecture
echo [8] Switch to Local Mode
echo [T] Launch TUI Dashboard
echo [Q] Quit to Main Menu
echo.
set /p choice="Enter your choice: "

if "%choice%"=="1" goto aws_create_tenant
if "%choice%"=="2" goto aws_list_tenants
if "%choice%"=="3" goto aws_delete_tenant
if "%choice%"=="4" goto aws_check_status
if "%choice%"=="5" goto run_aws_setup
if "%choice%"=="6" goto aws_show_help
if "%choice%"=="7" goto aws_visualize
if "%choice%"=="8" goto setup_local_mode
if /i "%choice%"=="T" goto launch_tui_aws
if /i "%choice%"=="t" goto launch_tui_aws
if /i "%choice%"=="Q" goto main_menu
if /i "%choice%"=="q" goto main_menu

goto aws_menu

:launch_tui_aws
set "RUN_MODE=aws"
python tui-dashboard.py
goto aws_menu

REM ==========================================
REM LOCAL MODE ACTIONS
REM ==========================================
:local_create_tenant
echo.
echo Creating tenant in LOCAL mode...
call :RunBashScript "create-local-tenant.sh" "local"
goto local_menu

:local_list_tenants
echo.
echo Listing tenants in LOCAL mode...
call :RunBashScript "list-tenants.sh" "local"
goto local_menu

:local_delete_tenant
echo.
echo Deleting tenant in LOCAL mode...
call :RunBashScript "delete-tenant.sh" "local"
goto local_menu

:local_check_status
echo.
echo Checking platform status...
call :RunBashScript "list-tenants.sh" "local"
goto local_menu

:local_create_cluster
echo.
echo Creating Kind cluster...
set "TEMP_SCRIPT=%TEMP%\saas_kind_%RANDOM%.sh"
(
echo #!/bin/bash
echo kind create cluster --name saas-local --config kind-config.yaml 2^>/dev/null ^|^| kind create cluster --name saas-local
) > "!TEMP_SCRIPT!"
"%GIT_BASH%" "!TEMP_SCRIPT!"
del "!TEMP_SCRIPT!" 2>nul
pause
goto local_menu

:local_delete_cluster
echo.
echo WARNING: This will delete the Kind cluster and all local tenants!
set /p confirm="Are you sure? (yes/no): "
if /i "!confirm!"=="yes" (
    kind delete cluster --name saas-local
)
pause
goto local_menu

:local_show_help
echo.
echo +==========================================+
echo ^| LOCAL MODE HELP ^|
echo +==========================================+
echo.
echo Local Mode runs on Kind (Kubernetes in Docker)
echo No AWS account required - runs entirely on your machine.
echo.
echo Prerequisites:
echo   - Docker Desktop (running)
echo   - Kind (Kubernetes in Docker)
echo   - kubectl
echo   - Terraform
echo.
echo Tenant Tiers:
echo   Basic:    1 replica, minimal resources
echo   Standard: 3 replicas, balanced resources (default)
echo   Premium:  5 replicas, high performance + Redis
echo.
pause
goto local_menu

REM ==========================================
REM AWS MODE ACTIONS
REM ==========================================
:aws_create_tenant
echo.
echo Creating tenant in AWS mode...
call :RunBashScript "create-tenant.sh" "aws"
goto aws_menu

:aws_list_tenants
echo.
echo Listing tenants in AWS mode...
call :RunBashScript "list-tenants.sh" "aws"
goto aws_menu

:aws_delete_tenant
echo.
echo Deleting tenant in AWS mode...
call :RunBashScript "delete-tenant.sh" "aws"
goto aws_menu

:aws_check_status
echo.
echo Checking AWS platform status...
call :RunBashScript "list-tenants.sh" "aws"
goto aws_menu

:aws_show_help
echo.
echo +==========================================+
echo ^| AWS MODE HELP ^|
echo +==========================================+
echo.
echo AWS Mode deploys to Amazon Web Services.
echo Requires AWS account and credentials.
echo.
echo Prerequisites:
echo   - AWS CLI configured
echo   - All local mode prerequisites
echo   - AWS account with appropriate permissions
echo.
echo AWS Resources Created:
echo   - S3 bucket for Terraform state
echo   - DynamoDB table for state locking
echo   - VPC with public/private subnets
echo   - EKS cluster with worker nodes
echo   - Per-tenant: RDS, S3, IAM roles, K8s namespace
echo.
echo Costs:
echo   - AWS charges apply for all resources
echo   - Estimated $100-500/month depending on usage
echo.
pause
goto aws_menu

:aws_visualize
cls
echo.
echo +==========================================+
echo ^| VISUALIZE TENANT ARCHITECTURE ^|
echo +==========================================+
echo.
set /p tenant_name="Enter tenant name to visualize: "
if "!tenant_name!"=="" (
    echo [ERROR] Tenant name is required!
    pause
    goto aws_menu
)
echo.
echo Select output format:
echo [1] ASCII (terminal)
echo [2] HTML (browser)
echo [3] Markdown
echo [4] Mermaid (diagrams)
set /p format_choice="Enter choice [1-4, default: 1]: "

set "FORMAT=ascii"
set "OUTPUT="
if "!format_choice!"=="2" (
    set "FORMAT=html"
    set "OUTPUT=--output !tenant_name!-architecture.html"
) else if "!format_choice!"=="3" (
    set "FORMAT=markdown"
    set "OUTPUT=--output !tenant_name!-architecture.md"
) else if "!format_choice!"=="4" (
    set "FORMAT=mermaid"
    set "OUTPUT=--output !tenant_name!-architecture.mmd"
)

echo.
echo Generating visualization...
set "TEMP_SCRIPT=%TEMP%\saas_viz_%RANDOM%.sh"
(
echo #!/bin/bash
echo set -e
echo cd "$(cygpath -u '%CD%')"
echo ./scripts/visualize-architecture.sh --name "!tenant_name!" --format !FORMAT! !OUTPUT!
) > "!TEMP_SCRIPT!"
call "%GIT_BASH%" "!TEMP_SCRIPT!"
del "!TEMP_SCRIPT!" 2>nul

if "!FORMAT!"=="html" (
    echo.
    echo HTML file created: !tenant_name!-architecture.html
    set /p open_html="Open in browser? (Y/N): "
    if /i "!open_html!"=="Y" (
        start !tenant_name!-architecture.html
    )
)
pause
goto aws_menu

REM ==========================================
REM HELPER FUNCTIONS
REM ==========================================
:RunBashScript
set "SCRIPT_NAME=%~1"
set "MODE=%~2"
set "TEMP_SCRIPT=%TEMP%\saas_run_%RANDOM%.sh"
(
echo #!/bin/bash
echo set -e
echo cd "$(cygpath -u '%CD%')"
echo export RUN_MODE="%~2"
echo ./scripts/%~1
echo exit 0
) > "!TEMP_SCRIPT!"
echo.
echo Running %SCRIPT_NAME% in %MODE% mode...
echo.
"%GIT_BASH%" "!TEMP_SCRIPT!"
set "SCRIPT_RESULT=%ERRORLEVEL%"
del "!TEMP_SCRIPT!" 2>nul
if %SCRIPT_RESULT% neq 0 (
    echo.
    echo [WARNING] Script completed with errors or was interrupted.
)
pause
goto :eof

:CheckCommand
set "%2=0"
where %1 >nul 2>nul
if %ERRORLEVEL% equ 0 set "%2=1"
goto :eof

:InstallKind
echo Installing Kind...
echo [INFO] Downloading Kind v0.20.0 for Windows...
curl -Lo kind.exe https://kind.sigs.k8s.io/dl/v0.20.0/kind-windows-amd64 2>nul
if exist kind.exe (
    echo [INFO] Kind downloaded successfully.
    echo [INFO] Attempting to install to WindowsApps folder...
    move kind.exe "%LOCALAPPDATA%\Microsoft\WindowsApps\" 2>nul
    if !ERRORLEVEL! neq 0 (
        echo [INFO] Could not move to system folder. Adding to current PATH instead.
        set "PATH=%PATH%;%CD%"
    ) else (
        echo [OK] Kind installed.
    )
    set "KIND_FOUND=1"
    echo.
    echo [INFO] Please restart any open command prompts for changes to take effect.
) else (
    echo [ERROR] Failed to download Kind. Please check your internet connection.
    set "KIND_FOUND=0"
)
goto :eof

REM ==========================================
REM END
REM ==========================================
:end
cls
echo.
echo +==========================================+
echo ^| Thank you for using ^|
echo ^| SaaS Vending Machine! ^|
echo +==========================================+
echo.
echo Press any key to exit...
pause >nul
exit /b 0
