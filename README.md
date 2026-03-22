# Azure Cloud Infrastructure

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.5.0-623CE4?logo=terraform)](https://www.terraform.io/)
[![Azure](https://img.shields.io/badge/Azure-Cloud-0078D4?logo=microsoftazure)](https://azure.microsoft.com/)
[![Bicep](https://img.shields.io/badge/Bicep-Templates-0078D4?logo=microsoftazure)](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![CI - Terraform Plan](https://github.com/srallabandi/azure-cloud-infrastructure/actions/workflows/terraform-plan.yml/badge.svg)](https://github.com/srallabandi/azure-cloud-infrastructure/actions/workflows/terraform-plan.yml)
[![CI - Terraform Apply](https://github.com/srallabandi/azure-cloud-infrastructure/actions/workflows/terraform-apply.yml/badge.svg)](https://github.com/srallabandi/azure-cloud-infrastructure/actions/workflows/terraform-apply.yml)

Production-grade Azure cloud infrastructure built with Terraform and Bicep, implementing a hub-spoke network topology with AKS, Azure SQL, Key Vault, and comprehensive monitoring.

## Architecture

```mermaid
graph TB
    subgraph Internet
        Users[Users / Traffic]
    end

    subgraph Azure["Azure Cloud"]
        subgraph HubVNet["Hub VNet (10.0.0.0/16)"]
            AzFW[Azure Firewall]
            VPNGw[VPN Gateway]
            Bastion[Azure Bastion]
            MgmtSubnet[Management Subnet]
        end

        subgraph SpokeVNet["Spoke VNet (10.1.0.0/16)"]
            subgraph AKSSubnet["AKS Subnet (10.1.0.0/20)"]
                AKS[AKS Cluster]
                SysPool[System Node Pool]
                UserPool[User Node Pool]
                GPUPool[GPU Node Pool]
            end
            subgraph DBSubnet["Database Subnet (10.1.16.0/24)"]
                SQLPE[SQL Private Endpoint]
            end
            subgraph PESubnet["Private Endpoints Subnet (10.1.17.0/24)"]
                KVPE[Key Vault PE]
                ACRPE[ACR PE]
            end
            subgraph AppGwSubnet["App Gateway Subnet (10.1.18.0/24)"]
                AppGw[Application Gateway]
            end
        end

        subgraph SharedServices["Shared Services"]
            KV[Azure Key Vault]
            ACR[Container Registry]
            LA[Log Analytics]
            AI[Application Insights]
            Dashboard[Azure Dashboard]
        end

        subgraph DataTier["Data Tier"]
            SQLPrimary[Azure SQL Primary]
            SQLSecondary[Azure SQL Secondary]
            FG[Failover Group]
        end

        subgraph Monitoring["Monitoring & Alerting"]
            Alerts[Metric Alerts]
            ActionGroup[Action Groups]
            DiagSettings[Diagnostic Settings]
        end
    end

    Users --> AzFW
    AzFW --> AppGw
    AppGw --> AKS
    HubVNet <-->|VNet Peering| SpokeVNet
    AKS --> ACRPE --> ACR
    AKS --> KVPE --> KV
    AKS --> SQLPE --> SQLPrimary
    SQLPrimary <-->|Failover| SQLSecondary
    SQLPrimary --- FG
    SQLSecondary --- FG
    AKS --> LA
    LA --> AI
    LA --> Alerts
    Alerts --> ActionGroup
    DiagSettings --> LA
    KV --> Dashboard
```

## Features

- **Hub-Spoke Network Topology**: Centralized hub VNet with Azure Firewall, VPN Gateway, and management subnet peered to spoke VNets
- **Azure Kubernetes Service (AKS)**: Production-ready cluster with multiple node pools (system, user, GPU), Azure CNI networking, Calico network policies, AAD integration, and workload identity
- **Azure SQL Database**: Managed SQL with failover groups, transparent data encryption, threat detection, and long-term backup retention
- **Azure Key Vault**: Centralized secrets management with RBAC authorization, purge protection, private endpoints, and automated secret rotation
- **Comprehensive Monitoring**: Log Analytics workspace, Container Insights, Application Insights, metric alerts, and Azure dashboards
- **Network Security**: NSGs with least-privilege rules, Azure Firewall with application and network rules, UDR for forced tunneling
- **Private Endpoints**: All PaaS services accessed via private endpoints with private DNS zones
- **Infrastructure as Code**: Dual support for Terraform and Bicep deployments
- **CI/CD Pipelines**: GitHub Actions workflows for automated plan, validate, and apply operations
- **Multi-Environment**: Separate configurations for dev, staging, and production environments

## Prerequisites

| Tool | Version | Purpose |
|------|---------|---------|
| [Azure CLI](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli) | >= 2.50.0 | Azure resource management |
| [Terraform](https://www.terraform.io/downloads) | >= 1.5.0 | Infrastructure provisioning |
| [Bicep CLI](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/install) | >= 0.22.0 | Alternative IaC deployment |
| [kubectl](https://kubernetes.io/docs/tasks/tools/) | >= 1.27.0 | Kubernetes cluster management |
| [Helm](https://helm.sh/docs/intro/install/) | >= 3.12.0 | Kubernetes package management |

## Quick Start

### 1. Authenticate with Azure

```bash
az login
az account set --subscription "<SUBSCRIPTION_ID>"
```

### 2. Create Terraform State Backend

```bash
# Create resource group for state
az group create --name rg-terraform-state --location eastus2

# Create storage account
az storage account create \
  --name stterraformstate \
  --resource-group rg-terraform-state \
  --sku Standard_LRS \
  --encryption-services blob

# Create blob container
az storage container create \
  --name tfstate \
  --account-name stterraformstate
```

### 3. Deploy with Terraform

```bash
# Using the deploy script
./scripts/deploy.sh -e dev

# Or manually
cd terraform
terraform init
terraform plan -var-file=environments/dev.tfvars -out=tfplan
terraform apply tfplan
```

### 4. Deploy with Bicep (Alternative)

```bash
az deployment sub create \
  --location eastus2 \
  --template-file bicep/main.bicep \
  --parameters environment=dev
```

### 5. Connect to AKS

```bash
az aks get-credentials \
  --resource-group rg-myproject-dev \
  --name aks-myproject-dev
```

## Module Documentation

| Module | Description | Key Resources |
|--------|-------------|---------------|
| [`networking`](terraform/modules/networking/) | Hub-spoke network topology | VNets, Subnets, NSGs, Azure Firewall, Route Tables, DNS Zones, VNet Peering |
| [`aks`](terraform/modules/aks/) | Azure Kubernetes Service | AKS Cluster, Node Pools, ACR, Managed Identity, Role Assignments |
| [`keyvault`](terraform/modules/keyvault/) | Azure Key Vault | Key Vault, Access Policies, Secrets, Certificates, Private Endpoint |
| [`monitoring`](terraform/modules/monitoring/) | Monitoring and alerting | Log Analytics, App Insights, Metric Alerts, Action Groups, Dashboard |
| [`sql`](terraform/modules/sql/) | Azure SQL Database | SQL Server, Database, Failover Group, TDE, Auditing, Private Endpoint |

## Environment Configuration

| Parameter | Dev | Staging | Production |
|-----------|-----|---------|------------|
| AKS System Pool VM Size | Standard_D2s_v3 | Standard_D4s_v3 | Standard_D8s_v3 |
| AKS System Pool Count | 1-3 | 2-5 | 3-10 |
| AKS User Pool | None | Standard_D4s_v3 (1-5) | Standard_D8s_v3 (3-20) |
| AKS GPU Pool | None | None | Standard_NC6s_v3 (0-5) |
| SQL SKU | S0 | S2 | P2 |
| SQL Failover | No | No | Yes (geo-redundant) |
| Key Vault SKU | standard | standard | premium |
| Log Retention | 30 days | 60 days | 90 days |
| Firewall SKU | Standard | Standard | Premium |

## Project Structure

```
azure-cloud-infrastructure/
├── .github/
│   └── workflows/
│       ├── terraform-plan.yml      # PR validation workflow
│       ├── terraform-apply.yml     # Main branch apply workflow
│       └── bicep-validate.yml      # Bicep validation workflow
├── bicep/
│   ├── main.bicep                  # Main Bicep deployment
│   └── modules/
│       ├── aks.bicep               # AKS Bicep module
│       ├── networking.bicep        # Networking Bicep module
│       └── storage.bicep           # Storage Bicep module
├── docs/
│   ├── architecture.md             # Architecture documentation
│   └── runbook.md                  # Operations runbook
├── scripts/
│   ├── deploy.sh                   # Terraform deployment script
│   ├── destroy.sh                  # Controlled destruction script
│   └── rotate-secrets.sh           # Secret rotation script
├── terraform/
│   ├── environments/
│   │   ├── dev.tfvars              # Development values
│   │   ├── staging.tfvars          # Staging values
│   │   └── prod.tfvars             # Production values
│   ├── modules/
│   │   ├── aks/                    # AKS module
│   │   ├── keyvault/               # Key Vault module
│   │   ├── monitoring/             # Monitoring module
│   │   ├── networking/             # Networking module
│   │   └── sql/                    # SQL module
│   ├── main.tf                     # Root orchestration
│   ├── outputs.tf                  # Root outputs
│   ├── providers.tf                # Provider configuration
│   └── variables.tf                # Root variables
├── .gitignore
└── README.md
```

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/my-feature`)
3. Make your changes following the coding standards below
4. Run validation:
   ```bash
   cd terraform
   terraform fmt -recursive -check
   terraform validate
   ```
5. Commit your changes (`git commit -m 'feat: add new feature'`)
6. Push to the branch (`git push origin feature/my-feature`)
7. Open a Pull Request

### Coding Standards

- Use consistent naming: `<resource_type>-<project>-<environment>` (e.g., `aks-myproject-dev`)
- All resources must have tags including `Environment`, `Project`, `ManagedBy`, and `Owner`
- All secrets must be stored in Key Vault, never in code or variables
- All PaaS services must use private endpoints where available
- Terraform code must pass `terraform fmt` and `terraform validate`
- All modules must have `variables.tf` and `outputs.tf`
- Use data sources instead of hardcoding resource IDs

### Commit Convention

Follow [Conventional Commits](https://www.conventionalcommits.org/):
- `feat:` - New feature or resource
- `fix:` - Bug fix
- `docs:` - Documentation changes
- `refactor:` - Code refactoring
- `ci:` - CI/CD changes
- `chore:` - Maintenance tasks

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE) for details.
