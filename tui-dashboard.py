#!/usr/bin/env python3
"""
SaaS Vending Machine - Terminal User Interface (TUI)
A beautiful dashboard for managing multi-tenant infrastructure
Supports both Local (Kind) and AWS deployment modes
"""

import os
import sys
import json
import subprocess
import platform
import tempfile
from datetime import datetime
from pathlib import Path
from typing import List, Dict, Optional, Tuple

from rich.console import Console
from rich.table import Table
from rich.panel import Panel
from rich.layout import Layout
from rich.text import Text
from rich.progress import Progress, SpinnerColumn, TextColumn
from rich import box
from rich.prompt import Prompt, Confirm
from rich.align import Align

# Use stdout with proper encoding
console = Console(force_terminal=True)


class TenantManager:
    """Manages tenant data and operations"""

    def __init__(self):
        self.project_root = Path(__file__).parent
        self.tenants_dir = self.project_root / "tenants"
        self.tenants_dir.mkdir(exist_ok=True)
        self.run_mode = os.environ.get('RUN_MODE', 'local')

    def get_tenants(self) -> List[Dict]:
        """Get all tenants from JSON files"""
        tenants = []
        if self.tenants_dir.exists():
            for file in self.tenants_dir.glob("*.json"):
                try:
                    with open(file) as f:
                        data = json.load(f)
                    data['name'] = file.stem
                    tenants.append(data)
                except Exception as e:
                    console.print(f"[red]Error reading {file}: {e}[/red]")
        return tenants

    def get_tenant_count(self) -> int:
        """Get total number of tenants"""
        return len(list(self.tenants_dir.glob("*.json")))

    def check_cluster_status(self) -> Dict:
        """Check Kind cluster status"""
        try:
            result = subprocess.run(
                ["kind", "get", "clusters"],
                capture_output=True,
                text=True,
                timeout=5
            )
            clusters = result.stdout.strip().split('\n') if result.stdout.strip() else []
            saas_local_running = "saas-local" in clusters
            return {
                "running": saas_local_running,
                "clusters": clusters,
                "error": None
            }
        except Exception as e:
            return {
                "running": False,
                "clusters": [],
                "error": str(e)
            }

    def check_aws_status(self) -> Dict:
        """Check AWS connection status"""
        try:
            result = subprocess.run(
                ["aws", "sts", "get-caller-identity"],
                capture_output=True,
                text=True,
                timeout=10
            )
            if result.returncode == 0:
                return {
                    "connected": True,
                    "error": None
                }
            else:
                return {
                    "connected": False,
                    "error": "Invalid credentials"
                }
        except Exception as e:
            return {
                "connected": False,
                "error": str(e)
            }

    def check_prerequisites(self) -> Dict[str, bool]:
        """Check if required tools are installed"""
        tools = ["docker", "kubectl", "terraform"]
        if self.run_mode == 'local':
            tools.append("kind")
        if self.run_mode == 'aws':
            tools.append("aws")

        status = {}
        for tool in tools:
            try:
                subprocess.run([tool, "--version"], capture_output=True, timeout=2)
                status[tool] = True
            except:
                status[tool] = False
        return status


def get_run_mode() -> str:
    """Get current run mode from environment"""
    return os.environ.get('RUN_MODE', 'local')


def create_header() -> Panel:
    """Create the header panel"""
    text = Text()
    text.append(">>> ", style="bold cyan")
    text.append("SaaS VENDING MACHINE", style="bold white on blue")
    text.append("\n", style="")
    text.append("Infrastructure Platform", style="dim")
    return Panel(text, box=box.DOUBLE, border_style="blue")


def create_mode_header(run_mode: str) -> Panel:
    """Create mode indicator header"""
    if run_mode == 'aws':
        text = Text("AWS MODE - Production Infrastructure", style="bold white on orange3")
    else:
        text = Text("LOCAL MODE - Kind Cluster", style="bold white on green4")
    return Panel(Align.center(text), border_style="cyan", box=box.ROUNDED)


def create_status_panel(tenant_manager: TenantManager, run_mode: str) -> Panel:
    """Create the system status panel"""
    prereqs = tenant_manager.check_prerequisites()

    table = Table(show_header=False, box=box.SIMPLE, padding=(0, 2))
    table.add_column("Tool", style="cyan")
    table.add_column("Status", style="white")

    for tool, installed in prereqs.items():
        icon = "[green]OK" if installed else "[red]NO"
        status = "[green]Installed" if installed else "[red]Not Found"
        table.add_row(f"{icon} {tool.capitalize()}", status)

    # Mode-specific status
    if run_mode == 'local':
        cluster = tenant_manager.check_cluster_status()
        cluster_status = "[green]Running" if cluster["running"] else "[red]Not Running"
        table.add_row(f"[blue]Kind Cluster", cluster_status)
    else:
        aws = tenant_manager.check_aws_status()
        aws_status = "[green]Connected" if aws["connected"] else "[red]Not Connected"
        table.add_row(f"[blue]AWS", aws_status)

    tenant_count = tenant_manager.get_tenant_count()
    table.add_row(f"[blue]Tenants", f"[cyan]{tenant_count}[/cyan] active")

    return Panel(table, title="[bold yellow]System Status", border_style="yellow", box=box.ROUNDED)


def create_tenant_table(tenants: List[Dict], run_mode: str) -> Panel:
    """Create the tenants table"""
    if not tenants:
        return Panel(
            "[dim]No tenants found. Create your first tenant![/dim]",
            title="[bold green]Tenants (0)[/bold green]",
            border_style="green",
            box=box.ROUNDED
        )

    table = Table(show_header=True, header_style="bold magenta", box=box.SIMPLE_HEAD)
    table.add_column("Name", style="cyan", no_wrap=True)
    table.add_column("Tier", style="green")
    table.add_column("Environment", style="blue")
    table.add_column("Region", style="yellow")
    table.add_column("Created", style="dim")
    if run_mode == 'aws':
        table.add_column("Status", style="bright_cyan")

    for tenant in tenants[:10]:  # Show first 10
        name = tenant.get('name', 'Unknown')
        tier = tenant.get('tier', 'standard')
        env = tenant.get('environment', 'dev')
        region = tenant.get('aws_region', 'us-east-1')
        created = tenant.get('created_at', 'N/A')
        if len(created) > 10:
            created = created[:10]

        tier_style = {
            'premium': 'bold yellow',
            'standard': 'bold cyan',
            'basic': 'bold white'
        }.get(tier, 'white')

        row_data = [
            name,
            f"[{tier_style}]{tier}[/{tier_style}]",
            env,
            region,
            created
        ]

        if run_mode == 'aws':
            status = tenant.get('status', 'unknown')
            row_data.append(status)

        table.add_row(*row_data)

    if len(tenants) > 10:
        table.add_row("[dim]...[/dim]", "[dim]...[/dim]", "[dim]...[/dim]", "[dim]...[/dim]", "[dim]...[/dim]")
        if run_mode == 'aws':
            table.add_row("", "", "", "", "", "")

    return Panel(table, title=f"[bold green]Tenants ({len(tenants)} total)", border_style="green", box=box.ROUNDED)


def create_menu(run_mode: str) -> Panel:
    """Create the actions menu based on mode"""
    if run_mode == 'aws':
        menu_text = """
[bold cyan]1.[/bold cyan] Create New Tenant (AWS)
[bold cyan]2.[/bold cyan] List All Tenants
[bold cyan]3.[/bold cyan] Delete Tenant
[bold cyan]4.[/bold cyan] Check Platform Status
[bold cyan]5.[/bold cyan] Run AWS Setup
[bold cyan]6.[/bold cyan] View Architecture
[bold cyan]7.[/bold cyan] Switch to Local Mode
[bold cyan]8.[/bold cyan] View Help

[bold red]Q.[/bold red] Quit
"""
    else:
        menu_text = """
[bold cyan]1.[/bold cyan] Create New Tenant (Local)
[bold cyan]2.[/bold cyan] List All Tenants
[bold cyan]3.[/bold cyan] Delete Tenant
[bold cyan]4.[/bold cyan] Check Platform Status
[bold cyan]5.[/bold cyan] Create Kind Cluster
[bold cyan]6.[/bold cyan] Delete Kind Cluster
[bold cyan]7.[/bold cyan] Switch to AWS Mode
[bold cyan]8.[/bold cyan] View Help

[bold red]Q.[/bold red] Quit
"""
    return Panel(menu_text, title="[bold cyan]Actions", border_style="cyan", box=box.ROUNDED)


def create_quick_stats(tenant_manager: TenantManager) -> Panel:
    """Create quick statistics panel"""
    tenants = tenant_manager.get_tenants()

    premium = sum(1 for t in tenants if t.get('tier') == 'premium')
    standard = sum(1 for t in tenants if t.get('tier') == 'standard')
    basic = sum(1 for t in tenants if t.get('tier') == 'basic')

    dev = sum(1 for t in tenants if t.get('environment') == 'dev')
    prod = sum(1 for t in tenants if t.get('environment') == 'prod')

    stats = f"""[bold yellow]Premium:[/bold yellow]  {premium}
[bold cyan]Standard:[/bold cyan] {standard}
[bold white]Basic:[/bold white]    {basic}

[bold green]Dev:[/bold green]      {dev}
[bold red]Prod:[/bold red]     {prod}
"""
    return Panel(stats, title="[bold magenta]Distribution", border_style="magenta", box=box.ROUNDED)


def get_project_root() -> Path:
    """Get the project root directory"""
    return Path(__file__).parent


def run_shell_script(script_name: str, run_mode: str, extra_args: str = "") -> bool:
    """Run a shell script via bash"""
    project_root = get_project_root()

    # Find bash
    bash_paths = [
        r"C:\Program Files\Git\bin\bash.exe",
        r"C:\Program Files (x86)\Git\bin\bash.exe",
        os.path.expandvars(r"%LOCALAPPDATA%\Programs\Git\bin\bash.exe"),
        "/bin/bash",
        "/usr/bin/bash"
    ]

    bash_exe = None
    for path in bash_paths:
        if os.path.exists(path):
            bash_exe = path
            break

    if not bash_exe:
        console.print("[red]Error: Git Bash not found. Please install Git for Windows.[/red]")
        return False

    # Create temporary script
    temp_script = tempfile.NamedTemporaryFile(mode='w', suffix='.sh', delete=False, encoding='utf-8')
    script_content = f"""#!/bin/bash
set -e
export RUN_MODE="{run_mode}"
cd "{project_root.as_posix()}"
./scripts/{script_name} {extra_args}
exit 0
"""
    temp_script.write(script_content)
    temp_script.close()

    try:
        result = subprocess.run([bash_exe, temp_script.name], capture_output=True, text=True, timeout=300)
        console.print(result.stdout)
        if result.stderr:
            console.print(f"[yellow]{result.stderr}[/yellow]")
        return result.returncode == 0
    except Exception as e:
        console.print(f"[red]Error running script: {e}[/red]")
        return False
    finally:
        try:
            os.unlink(temp_script.name)
        except:
            pass


def create_tenant_interactive(run_mode: str):
    """Interactive tenant creation"""
    console.print("\n[bold cyan]Create New Tenant[/bold cyan]\n")
    console.print(f"[dim]Mode: {run_mode.upper()}[/dim]\n")

    name = Prompt.ask("Enter tenant name (alphanumeric, hyphens allowed)")
    if not name:
        console.print("[red]Tenant name is required[/red]")
        return

    console.print("\n[bold]Select tier:[/bold]")
    console.print(" [yellow]1. premium[/yellow] - High performance, 5 replicas")
    console.print(" [cyan]2. standard[/cyan] - Balanced, 3 replicas (default)")
    console.print(" [white]3. basic[/white] - Minimal, 1 replica")

    tier_choice = Prompt.ask("Enter choice", choices=["1", "2", "3"], default="2")
    tier_map = {"1": "premium", "2": "standard", "3": "basic"}
    tier = tier_map[tier_choice]

    console.print(f"\n[bold]Creating tenant:[/bold]")
    console.print(f" Name: [cyan]{name}[/cyan]")
    console.print(f" Tier: [green]{tier}[/green]")
    console.print(f" Mode: [yellow]{run_mode}[/yellow]")

    if Confirm.ask("\nProceed with creation?", default=True):
        extra_args = f'--name "{name}" --tier "{tier}"'

        # Use appropriate script based on mode
        if run_mode == 'aws':
            extra_args += ' --environment dev'
            script_name = "create-tenant.sh"
        else:
            script_name = "create-local-tenant.sh"

        success = run_shell_script(script_name, run_mode, extra_args)
        if success:
            console.print(f"[green]OK Tenant '{name}' created successfully![/green]")
        else:
            console.print(f"[red]ERROR Failed to create tenant '{name}'[/red]")
    else:
        console.print("[yellow]Cancelled[/yellow]")


def list_tenants_detailed(tenant_manager: TenantManager):
    """Show detailed tenant listing"""
    tenants = tenant_manager.get_tenants()
    if not tenants:
        console.print("[yellow]No tenants found.[/yellow]")
        return

    console.print("\n[bold cyan]All Tenants[/bold cyan]\n")

    table = Table(show_header=True, header_style="bold magenta", box=box.ROUNDED)
    table.add_column("#", style="dim", width=3)
    table.add_column("Name", style="cyan")
    table.add_column("ID", style="dim")
    table.add_column("Tier", style="green")
    table.add_column("Environment", style="blue")
    table.add_column("Created", style="dim")

    for i, tenant in enumerate(tenants, 1):
        name = tenant.get('name', 'Unknown')
        tenant_id = tenant.get('tenant_id', tenant.get('tenant_name', 'N/A'))
        if len(tenant_id) > 20:
            tenant_id = tenant_id[:17] + "..."
        tier = tenant.get('tier', 'standard')
        env = tenant.get('environment', 'dev')
        created = tenant.get('created_at', 'N/A')
        if len(created) > 16:
            created = created[:16]

        table.add_row(str(i), name, tenant_id, tier, env, created)

    console.print(table)


def delete_tenant_interactive(run_mode: str):
    """Interactive tenant deletion"""
    console.print("\n[bold red]Delete Tenant[/bold red]\n")
    console.print("[yellow]WARNING: This action cannot be undone![/yellow]\n")

    name = Prompt.ask("Enter tenant name to delete")
    if not name:
        return

    confirm = Prompt.ask(f"Type '{name}' to confirm deletion")
    if confirm != name:
        console.print("[red]Confirmation failed. Deletion aborted.[/red]")
        return

    extra_args = f'--name "{name}" --force'

    # Use appropriate script based on mode
    if run_mode == 'aws':
        script_name = "delete-tenant.sh"
    else:
        script_name = "delete-local-tenant.sh"

    success = run_shell_script(script_name, run_mode, extra_args)
    if success:
        console.print(f"[green]OK Tenant '{name}' deleted successfully![/green]")
    else:
        console.print(f"[red]ERROR Failed to delete tenant '{name}'[/red]")


def create_kind_cluster():
    """Create Kind cluster"""
    config_file = Path("kind-config.yaml")
    if config_file.exists():
        cmd = ["kind", "create", "cluster", "--name", "saas-local", "--config", "kind-config.yaml"]
    else:
        cmd = ["kind", "create", "cluster", "--name", "saas-local"]

    with Progress(
        SpinnerColumn(),
        TextColumn("[progress.description]{task.description}"),
        console=console,
    ) as progress:
        task = progress.add_task("Creating Kind cluster...", total=None)
        try:
            result = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
            progress.update(task, completed=True)
            if result.returncode == 0:
                console.print("[green]OK Kind cluster created successfully![/green]")
            else:
                if "already exists" in result.stderr:
                    console.print("[yellow]Cluster already exists[/yellow]")
                else:
                    console.print(f"[red]ERROR Failed to create cluster: {result.stderr}[/red]")
        except Exception as e:
            progress.update(task, completed=True)
            console.print(f"[red]ERROR Error: {str(e)}[/red]")


def delete_kind_cluster():
    """Delete Kind cluster"""
    if Confirm.ask("[red]Delete Kind cluster? This will remove all local tenants![/red]", default=False):
        with Progress(
            SpinnerColumn(),
            TextColumn("[progress.description]{task.description}"),
            console=console,
        ) as progress:
            task = progress.add_task("Deleting Kind cluster...", total=None)
            try:
                result = subprocess.run(
                    ["kind", "delete", "cluster", "--name", "saas-local"],
                    capture_output=True, text=True, timeout=120
                )
                progress.update(task, completed=True)
                if result.returncode == 0:
                    console.print("[green]OK Kind cluster deleted[/green]")
                else:
                    console.print(f"[yellow]{result.stderr}[/yellow]")
            except Exception as e:
                progress.update(task, completed=True)
                console.print(f"[red]ERROR Error: {str(e)}[/red]")


def check_status(tenant_manager: TenantManager, run_mode: str):
    """Check platform status"""
    console.print("\n[bold cyan]Platform Status[/bold cyan]\n")

    # Tool status
    prereqs = tenant_manager.check_prerequisites()
    console.print("[bold]Tools:[/bold]")
    for tool, installed in prereqs.items():
        status = "[green]OK[/green]" if installed else "[red]NO[/red]"
        console.print(f" {status} {tool.capitalize()}")

    # Mode-specific status
    if run_mode == 'local':
        console.print("\n[bold]Kind Cluster:[/bold]")
        cluster = tenant_manager.check_cluster_status()
        if cluster["running"]:
            console.print(" [green]OK[/green] Cluster: saas-local (running)")
            try:
                result = subprocess.run(["kubectl", "get", "nodes"], capture_output=True, text=True, timeout=5)
                if result.returncode == 0:
                    for line in result.stdout.strip().split('\n')[1:]:
                        console.print(f" [dim]{line}[/dim]")
            except:
                pass
        else:
            console.print(" [red]NO[/red] Kind cluster: Not running")
    else:
        console.print("\n[bold]AWS Status:[/bold]")
        aws = tenant_manager.check_aws_status()
        if aws["connected"]:
            console.print(" [green]OK[/green] AWS: Connected")
            try:
                result = subprocess.run(
                    ["aws", "sts", "get-caller-identity", "--output", "json"],
                    capture_output=True, text=True, timeout=5
                )
                if result.returncode == 0:
                    identity = json.loads(result.stdout)
                    console.print(f" [dim]Account: {identity.get('Account', 'N/A')}[/dim]")
                    console.print(f" [dim]User: {identity.get('Arn', 'N/A').split('/')[-1]}[/dim]")
            except:
                pass
        else:
            console.print(" [red]NO[/red] AWS: Not connected")

    # Tenant count
    console.print(f"\n[bold]Tenants:[/bold] {tenant_manager.get_tenant_count()} total")


def run_aws_setup():
    """Run AWS prerequisites setup"""
    console.print("\n[bold cyan]AWS Setup[/bold cyan]\n")
    console.print("This will set up AWS prerequisites (S3 bucket, DynamoDB, EKS cluster)")
    console.print("[yellow]Note: This may take 15-20 minutes and will incur AWS charges[/yellow]\n")

    if Confirm.ask("Proceed with AWS setup?", default=False):
        success = run_shell_script("setup-aws-prerequisites.sh", "aws", "dev")
        if success:
            console.print("[green]OK AWS setup completed![/green]")
        else:
            console.print("[red]ERROR AWS setup failed[/red]")


def visualize_architecture(tenant_manager: TenantManager):
    """Visualize tenant architecture"""
    console.print("\n[bold cyan]View Architecture[/bold cyan]\n")

    name = Prompt.ask("Enter tenant name to visualize")
    if not name:
        return

    console.print("\nSelect format:")
    console.print(" [cyan]1. ASCII[/cyan] - Terminal display")
    console.print(" [cyan]2. HTML[/cyan] - Browser view")
    console.print(" [cyan]3. Markdown[/cyan] - Documentation")
    console.print(" [cyan]4. Mermaid[/cyan] - Diagram syntax")

    format_choice = Prompt.ask("Enter choice", choices=["1", "2", "3", "4"], default="1")
    format_map = {"1": "ascii", "2": "html", "3": "markdown", "4": "mermaid"}
    fmt = format_map[format_choice]

    extra_args = f'--name "{name}" --format {fmt}'
    if fmt == "html":
        extra_args += f' --output "{name}-architecture.html"'
    elif fmt == "markdown":
        extra_args += f' --output "{name}-architecture.md"'
    elif fmt == "mermaid":
        extra_args += f' --output "{name}-architecture.mmd"'

    run_mode = get_run_mode()
    success = run_shell_script("visualize-architecture.sh", run_mode, extra_args)
    if success:
        console.print(f"[green]OK Architecture visualization generated![/green]")
        if fmt == "html":
            console.print(f"[dim]Saved to: {name}-architecture.html[/dim]")
    else:
        console.print("[red]ERROR Failed to generate visualization[/red]")


def show_help():
    """Show help information"""
    help_text = """
[bold cyan]SaaS Vending Machine - Help[/bold cyan]

[bold]Local Mode:[/bold]
- Runs on Kind (Kubernetes in Docker)
- Free, runs on your local machine
- Best for development and testing

[bold]AWS Mode:[/bold]
- Runs on Amazon Web Services
- Production-ready infrastructure
- Requires AWS credentials

[bold]Tenant Tiers:[/bold]
- [yellow]Premium[/yellow]: High performance, 5 replicas, Redis cache
- [cyan]Standard[/cyan]: Balanced, 3 replicas (default)
- [white]Basic[/white]: Minimal, 1 replica

[bold]Commands:[/bold]
- Create Tenant: Provisions all infrastructure for a new tenant
- List Tenants: Shows all registered tenants
- Delete Tenant: Removes tenant and all resources
- Check Status: Validates tools and connections

[bold]Prerequisites:[/bold]
- Docker Desktop
- Git for Windows (includes Bash)
- kubectl, Terraform
- Kind (for Local mode)
- AWS CLI (for AWS mode)

For more information, see README.md
"""
    console.print(help_text)


def switch_mode(current_mode: str) -> str:
    """Switch between local and AWS mode"""
    if current_mode == 'local':
        console.print("\n[yellow]Switching to AWS Mode...[/yellow]")
        return 'aws'
    else:
        console.print("\n[yellow]Switching to Local Mode...[/yellow]")
        return 'local'


def run_interactive(run_mode: str = 'local') -> str:
    """Run the TUI interactively and return the new mode if switched"""
    tenant_manager = TenantManager()
    tenant_manager.run_mode = run_mode

    console.clear()

    # Create layout
    layout = Layout()
    layout.split_column(
        Layout(name="header", size=5),
        Layout(name="mode_header", size=3),
        Layout(name="main"),
        Layout(name="footer", size=1)
    )
    layout["main"].split_row(
        Layout(name="left", size=40),
        Layout(name="right")
    )
    layout["left"].split_column(
        Layout(name="menu"),
        Layout(name="stats", size=12)
    )
    layout["right"].split_column(
        Layout(name="tenants"),
        Layout(name="status", size=15)
    )

    # Populate layout
    layout["header"].update(create_header())
    layout["mode_header"].update(create_mode_header(run_mode))
    layout["left"]["menu"].update(create_menu(run_mode))
    layout["left"]["stats"].update(create_quick_stats(tenant_manager))
    layout["right"]["tenants"].update(create_tenant_table(tenant_manager.get_tenants(), run_mode))
    layout["right"]["status"].update(create_status_panel(tenant_manager, run_mode))
    layout["footer"].update(Panel(
        "[dim]Enter number or Q to quit • Current mode: " + run_mode.upper() + "[/dim]",
        box=box.SIMPLE
    ))

    console.print(layout)

    # Get user input
    choice = console.input("\n[bold cyan]Enter choice: [/bold cyan]").strip().lower()

    if choice == 'q':
        return 'quit'
    elif choice == '1':
        create_tenant_interactive(run_mode)
        console.input("\n[dim]Press Enter to continue...[/dim]")
    elif choice == '2':
        list_tenants_detailed(tenant_manager)
        console.input("\n[dim]Press Enter to continue...[/dim]")
    elif choice == '3':
        delete_tenant_interactive(run_mode)
        console.input("\n[dim]Press Enter to continue...[/dim]")
    elif choice == '4':
        check_status(tenant_manager, run_mode)
        console.input("\n[dim]Press Enter to continue...[/dim]")
    elif choice == '5':
        if run_mode == 'aws':
            run_aws_setup()
        else:
            create_kind_cluster()
        console.input("\n[dim]Press Enter to continue...[/dim]")
    elif choice == '6':
        if run_mode == 'aws':
            visualize_architecture(tenant_manager)
        else:
            delete_kind_cluster()
        console.input("\n[dim]Press Enter to continue...[/dim]")
    elif choice == '7':
        return switch_mode(run_mode)
    elif choice == '8':
        show_help()
        console.input("\n[dim]Press Enter to continue...[/dim]")
    else:
        console.print("[red]Invalid choice. Please try again.[/red]")
        console.input("\n[dim]Press Enter to continue...[/dim]")

    return run_mode


def main():
    """Main TUI loop"""
    run_mode = get_run_mode()

    while True:
        try:
            result = run_interactive(run_mode)
            if result == 'quit':
                console.print("\n[cyan]Goodbye![/cyan]\n")
                break
            elif result in ['local', 'aws']:
                run_mode = result
        except KeyboardInterrupt:
            console.print("\n\n[cyan]Goodbye![/cyan]\n")
            sys.exit(0)
        except Exception as e:
            console.print(f"\n[red]Error: {str(e)}[/red]\n")
            import traceback
            console.print(f"[dim]{traceback.format_exc()}[/dim]")
            sys.exit(1)


if __name__ == "__main__":
    main()
