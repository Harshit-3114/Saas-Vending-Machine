# 🚀 SaaS Vending Machine

A comprehensive infrastructure-as-code solution for automated multi-tenant SaaS platform provisioning. This project enables rapid tenant onboarding with complete isolation, security, and scalability on both **local development environments** (Kind) and **AWS cloud infrastructure**.

[![Status](https://img.shields.io/badge/status-production%20ready-brightgreen)]()
[![License](https://img.shields.io/badge/license-MIT-blue)]()
[![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20macOS%20%7C%20Windows-informational)]()

## 📋 Table of Contents

- [Overview](#overview)
- [Key Features](#key-features)
- [Architecture](#architecture)
- [Quick Start](#quick-start)
- [Installation](#installation)
- [Usage](#usage)
- [Deployment Modes](#deployment-modes)
- [Tenant Management](#tenant-management)
- [Architecture Visualization](#architecture-visualization)
- [Security](#security)
- [Troubleshooting](#troubleshooting)
- [Contributing](#contributing)

## 🎯 Overview

The SaaS Vending Machine automates the creation and management of tenant infrastructure using a combination of Terraform, Kubernetes, Ansible, and shell scripts. Each tenant receives isolated resources including VPC, databases, S3 storage, Kubernetes namespaces, and IAM roles with proper security controls.

### What's New in v2.0

🎉 **Dual Deployment Modes**: Run locally with Kind or on AWS  
🎨 **Interactive Menu**: Beautiful Windows batch menu with mode selection  
🔒 **Security Hardened**: No hardcoded passwords, secure credential retrieval  
📊 **Architecture Visualization**: Multiple output formats (ASCII, HTML, Markdown, Mermaid)  
🧪 **Comprehensive Testing**: 70+ automated tests  
🖥️ **Windows Support**: Native setup.bat with dependency auto-installation  

## 🌟 Key Features

### 🏗️ Infrastructure Components

| Component | Description | Status |
|-----------|-------------|--------|
| **VPC Module** | Dedicated VPC per tenant with subnets, NAT Gateway, Flow Logs | ✅ |
| **S3 Module** | Encrypted buckets with versioning, lifecycle policies, Object Lock | ✅ |
| **IAM Module** | Tenant-specific roles with IRSA for Kubernetes | ✅ |
| **EKS Module** | RDS PostgreSQL, ElastiCache Redis, ALB integration | ✅ |
| **Tenant Namespace** | K8s isolation with quotas, network policies, HPA | ✅ |

### 🔧 Automation Scripts

| Script | Purpose |
|--------|---------|
| `create-tenant.sh` | Creates complete tenant infrastructure with rollback |
| `delete-tenant.sh` | Removes tenant with PostgreSQL backup (pg_dump) |
| `list-tenants.sh` | Lists tenants with real-time AWS status |
| `setup-aws-prerequisites.sh` | Auto-setup of all AWS infrastructure |
| `visualize-architecture.sh` | Generates architecture diagrams (4 formats) |
| `todo-tree.sh` | Visualizes project task hierarchy |
| `test-suite.sh` | Comprehensive testing suite (70+ tests) |

### 📊 Visualization Features

- **ASCII**: Terminal-friendly hierarchical trees
- **HTML**: Rich web-based reports with styling
- **Markdown**: Documentation-ready format
- **Mermaid**: For GitHub/GitLab diagram rendering
- **Interactive**: Live-updating monitoring mode

## 🏛️ Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                      SaaS VENDING MACHINE v2.0                              │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
│  │  Local Mode  │  │   AWS Mode   │  │  Menu System │  │Visualization│      │
│  │   (Kind)     │  │   (Cloud)    │  │  (start.bat) │  │  (4 formats)│      │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘  └──────┬──────┘      │
│         │                 │                  │                  │            │
│         └─────────────────┴──────────────────┴──────────────────┘            │
│                                    │                                        │
│                          ┌─────────┴─────────┐                             │
│                          │   Core Scripts    │                             │
│                          └─────────┬─────────┘                             │
│                                    │                                        │
│         ┌──────────────────────────┼──────────────────────────┐             │
│         │                          │                          │             │
│  ┌──────┴──────┐          ┌──────┴──────┐          ┌──────┴──────┐       │
│  │  Terraform  │          │ Kubernetes  │          │   Ansible   │       │
│  │   Modules   │          │  Templates  │          │   Playbooks │       │
│  └──────┬──────┘          └──────┬──────┘          └──────┬──────┘       │
│         │                          │                          │             │
│         └──────────────────────────┼──────────────────────────┘             │
│                                    │                                        │
│                          ┌─────────┴─────────┐                             │
│                          │   Tenant Layer    │                             │
│                          │ (Isolated per     │                             │
│                          │   tenant)         │                             │
│                          └───────────────────┘                             │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

## 🚀 Quick Start

### Option 1: Windows (Recommended)

```batch
# Double-click start.bat or run from PowerShell
.\start.bat

# Follow the interactive menu:
# 1. Select deployment mode (Local or AWS)
# 2. Complete prerequisites setup
# 3. Create your first tenant!
```

### Option 2: Linux/macOS

```bash
# Make scripts executable
chmod +x start.sh scripts/*.sh

# Run with mode selection
./start.sh

# Or specify mode directly
RUN_MODE=local ./start.sh
RUN_MODE=aws ./start.sh
```

### Option 3: Quick Setup (Windows)

```batch
# Run setup to install all dependencies
setup.bat

# Then start the application
start.bat
```

## 📦 Installation

### Prerequisites

#### For Local Mode
- Docker Desktop
- Kind (Kubernetes in Docker)
- kubectl
- Terraform
- Ansible
- Git

#### For AWS Mode
- AWS CLI (>= 2.0)
- AWS Account with appropriate permissions
- All local mode prerequisites

### Platform-Specific Installation

**macOS (Homebrew):**
```bash
brew install terraform awscli kubectl ansible docker
# Install Kind
curl -Lo kind https://kind.sigs.k8s.io/dl/v0.20.0/kind-darwin-amd64
chmod +x kind && mv kind /usr/local/bin/
```

**Linux (Ubuntu/Debian):**
```bash
# Terraform
wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform

# AWS CLI
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip && sudo ./aws/install

# kubectl, Ansible, Docker
sudo apt install kubectl ansible docker.io

# Kind
curl -Lo kind https://kind.sigs.k8s.io/dl/v0.20.0/kind-linux-amd64
chmod +x kind && sudo mv kind /usr/local/bin/
```

**Windows:**
```batch
# Simply run setup.bat - it installs everything automatically!
setup.bat
```

## 💻 Usage

### Interactive Menu System

The project features an interactive menu that guides you through:

1. **Mode Selection**: Choose between Local (Kind) or AWS deployment
2. **Prerequisites Check**: Automatically validates and installs dependencies
3. **AWS Setup** (AWS mode): Creates all required infrastructure
4. **Tenant Operations**: Create, list, delete, and visualize tenants

### Menu Options

#### Local Mode Menu
```
[1] Create New Tenant (Local)
[2] List All Tenants
[3] Delete Tenant
[4] Check Platform Status
[5] View Help
[6] Switch to AWS Mode
[Q] Quit
```

#### AWS Mode Menu
```
[1] Create New Tenant (AWS)
[2] List All Tenants
[3] Delete Tenant
[4] Check Platform Status
[5] Run Setup/Prerequisites Check
[6] View Help
[7] Visualize Tenant Architecture
[8] Switch to Local Mode
[Q] Quit
```

### Creating a Tenant

**Interactive Mode:**
Simply select option `[1]` from the menu and follow prompts.

**Command Line:**
```bash
# Local mode
RUN_MODE=local ./scripts/create-tenant.sh --name acmecorp --tier standard

# AWS mode
RUN_MODE=aws ./scripts/create-tenant.sh --name acmecorp --tier standard

# Dry run (preview changes)
./scripts/create-tenant.sh --name acmecorp --tier standard --dry-run
```

### Visualizing Architecture

```bash
# ASCII in terminal
./scripts/visualize-architecture.sh --name mytenant

# HTML report
./scripts/visualize-architecture.sh --name mytenant --format html --output diagram.html

# Markdown documentation
./scripts/visualize-architecture.sh --name mytenant --format markdown --output ARCHITECTURE.md

# Mermaid for GitHub
./scripts/visualize-architecture.sh --name mytenant --format mermaid

# Interactive live monitor
./scripts/visualize-architecture.sh --name mytenant --interactive
```

## 🎯 Deployment Modes

### 🏠 Local Mode (Kind)

**Use for:** Development, testing, learning, demos  
**Cost:** Free (runs on your machine)  
**Setup Time:** ~2 minutes

**What it creates:**
- Kind Kubernetes cluster locally
- Local Docker registry
- Simulated AWS resources (where possible)
- Full tenant isolation

**To use:**
1. Select `[1] LOCAL RESOURCES` from startup menu
2. Prerequisites are checked and Kind is auto-installed if needed
3. Local cluster is created automatically
4. Use the Local Mode Menu to manage tenants

### ☁️ AWS Mode

**Use for:** Production, staging, real-world deployments  
**Cost:** AWS charges apply  
**Setup Time:** ~15-20 minutes (first time)

**What it creates:**
- S3 bucket for Terraform state
- DynamoDB table for state locking
- VPC with public/private subnets
- EKS cluster with node groups
- OIDC provider for IRSA
- All tenant resources on AWS

**To use:**
1. Select `[2] AWS RESOURCES` from startup menu
2. AWS credentials are validated
3. Prerequisites check - offers auto-setup if missing
4. AWS infrastructure is created (one-time)
5. Use the AWS Mode Menu to manage tenants

## 🎨 Architecture Visualization

### Available Formats

| Format | Description | Use Case |
|--------|-------------|----------|
| **ASCII** | Terminal-friendly tree | Quick terminal checks |
| **HTML** | Styled web page | Presentations, documentation |
| **Markdown** | GitHub-friendly | README files, docs |
| **Mermaid** | Diagram syntax | GitHub/GitLab rendering |

### Example Output (ASCII)

```
╔════════════════════════════════════════════════════════════════╗
║                    TENANT: ACMECORP                              ║
╚════════════════════════════════════════════════════════════════╝

                    ┌──────────────┐
                    │   Internet   │
                    └──────┬───────┘
                           │
                ┌──────────┴──────────┐
                │         VPC         │
                │  ┌───────────────┐   │
                │  │ Public Subnet │   │
                │  │ - ALB         │   │
                │  └───────────────┘   │
                │  ┌───────────────┐   │
                │  │ Private Subnet│   │
                │  │ - EKS Pods    │   │
                │  │ - RDS         │   │
                │  └───────────────┘   │
                └──────────────────────┘
```

## 🔒 Security Features

### ✅ Security Fixes Applied

1. **No Hardcoded Vault Password**
   - Retrieves from AWS Secrets Manager
   - Falls back to environment variables
   - Interactive prompt as last resort

2. **Dynamic Admin Password Generation**
   - 20-character secure passwords
   - OpenSSL SHA-512 hashing
   - Displayed securely at completion

3. **Configurable SSH/Bastion**
   - `ANSIBLE_SSH_KEY_PATH` environment variable
   - `ANSIBLE_BASTION_HOST` environment variable

4. **PostgreSQL Backup Fix**
   - Uses `pg_dump` instead of `mysqldump`
   - Proper PostgreSQL custom format

5. **Automatic Rollback**
   - On failure, destroys Terraform resources
   - Cleans up Kubernetes namespaces
   - Removes temporary files

## 🧪 Testing

Run the comprehensive test suite:

```bash
# Full test suite
./scripts/test-suite.sh

# View todo tree
./scripts/todo-tree.sh
./scripts/todo-tree.sh --format list
./scripts/todo-tree.sh --interactive
```

## 📊 Tenant Tiers

| Feature | Basic | Standard | Premium |
|---------|-------|----------|---------|
| **CPU** | 1 core | 4 cores | 16 cores |
| **Memory** | 2Gi | 8Gi | 32Gi |
| **Max Pods** | 10 | 50 | 200 |
| **Database** | db.t3.micro | db.t3.medium | db.r5.xlarge |
| **Storage** | 20GB | 100GB | 500GB |
| **Cache** | ❌ | ❌ | ✅ Redis |
| **Backup** | 7 days | 7 days | 30 days |
| **Dedicated ALB** | ❌ | ❌ | ✅ |
| **Min Replicas** | 1 | 2 | 3 |
| **Max Replicas** | 3 | 10 | 50 |

## 🐛 Bug Fixes (Latest)

### Fixed: Window Closes When Selecting Menu Option (Critical)

**Problem:** When running `start.bat` and selecting option `[1]` or `[2]`, the window closes immediately without any output.

**Root Causes:**
1. **Duplicate Arguments Bug**: In `:RunBashScript`, the `%*` variable included all arguments, causing command duplication (e.g., `./start.sh create "create" "local"` instead of `./start.sh create`)
2. **Literal Variable Bug**: Using `"TEMP_SCRIPT"` instead of `"!TEMP_SCRIPT!"` caused the literal string to be used instead of the variable value
3. **Heredoc Syntax Error**: The heredoc syntax with escaped characters (`^<^<EOF`) was being written to the output file

**Fix Applied to `start.bat`:**

```batch
:RunBashScript
set "COMMAND=%1"
set "MODE=%2"
set "TEMP_SCRIPT=%TEMP%\saas_%COMMAND%_%RANDOM%.sh"
(
  echo #!/bin/bash
  echo set -e
  echo cd "$(cygpath -u '%CD%')"
  echo export RUN_MODE="%~2"
  echo ./start.sh %~1
) > "!TEMP_SCRIPT!"
call "%GIT_BASH%" "!TEMP_SCRIPT!"
del "!TEMP_SCRIPT!" 2>nul
goto :eof
```

**Key Changes:**
- Use `%~1` and `%~2` to remove quotes from arguments
- Use `!TEMP_SCRIPT!` (delayed expansion) instead of `%TEMP_SCRIPT%` or literal `"TEMP_SCRIPT"`
- Removed `%*` to prevent argument duplication

### Fixed: Kind Cluster Creation Error

**Problem:** The Kind cluster creation heredoc had escape characters that remained in the output.

**Fix:** Replaced complex heredoc with simpler command:

```batch
# Before (broken):
echo kind create cluster --name saas-local --config - ^<^<EOF
...
echo EOF

# After (working):
echo kind create cluster --name saas-local --config kind-config.yaml 2^>/dev/null ^|^| kind create cluster --name saas-local
```

**Note:** For Kind with config, create a `kind-config.yaml` file:

```yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
  - role: control-plane
    extraPortMappings:
      - containerPort: 80
        hostPort: 80
        protocol: TCP
      - containerPort: 443
        hostPort: 443
        protocol: TCP
  - role: worker
  - role: worker
```

## 🛠️ Troubleshooting

### Common Issues

**1. Windows: "Git Bash not found"**
```batch
# Install Git for Windows from:
# https://git-scm.com/download/win
```

**2. "AWS credentials not configured"**
```bash
# Run configuration
aws configure

# Or set environment variables
export AWS_ACCESS_KEY_ID=...
export AWS_SECRET_ACCESS_KEY=...
export AWS_DEFAULT_REGION=us-east-1
```

**3. "kubectl not connected" (Local Mode)**
```bash
# Switch to local cluster
kubectl config use-context kind-saas-local

# Or create cluster
kind create cluster --name saas-local
```

**4. Terraform State Lock**
```bash
# Force unlock (use with caution)
terraform force-unlock <LOCK_ID>
```

### Getting Help

1. Check the menu option `[6] View Help`
2. Read NEW_FEATURES.md for detailed documentation
3. Run test suite: `./scripts/test-suite.sh`
4. View todo tree: `./scripts/todo-tree.sh`

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/amazing-feature`
3. Commit your changes: `git commit -m 'Add amazing feature'`
4. Push to the branch: `git push origin feature/amazing-feature`
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🗺️ Roadmap

- [x] Dual mode operation (Local + AWS)
- [x] Interactive menu system
- [x] Architecture visualization (4 formats)
- [x] Windows support with auto-setup
- [x] Security hardening
- [x] Comprehensive test suite
- [ ] Azure and GCP support
- [ ] GitOps integration with ArgoCD
- [ ] Service mesh (Istio) by default
- [ ] Cost optimization recommendations
- [ ] Multi-region support

## 📞 Support

- **Issues**: Open a GitHub issue
- **Documentation**: See NEW_FEATURES.md
- **Tests**: Run `./scripts/test-suite.sh`

---

**Status**: ✅ Production Ready

**Version**: 2.0

**Last Updated**: 2024

---

**Note**: This is a production-ready project. Please review and customize according to your organization's security and compliance requirements before deploying.

🎉 **Ready to vend some tenants? Run `start.bat` (Windows) or `./start.sh` (Unix) to get started!**