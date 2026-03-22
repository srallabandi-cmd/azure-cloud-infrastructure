# Architecture Documentation

## Overview

This document describes the architecture of the Azure cloud infrastructure, including network topology, security model, data flow, and disaster recovery strategies.

## Network Topology

The infrastructure follows a hub-spoke network topology, which provides centralized management, security enforcement, and network isolation.

```mermaid
graph TB
    subgraph Internet
        ExtUsers[External Users]
        VPNUsers[VPN Users]
    end

    subgraph HubVNet["Hub VNet (10.0.0.0/16)"]
        subgraph FWSubnet["AzureFirewallSubnet (10.0.1.0/24)"]
            AzFW[Azure Firewall]
        end
        subgraph GWSubnet["GatewaySubnet (10.0.2.0/24)"]
            VPNGW[VPN Gateway]
        end
        subgraph MgmtSubnet["ManagementSubnet (10.0.3.0/24)"]
            JumpBox[Jump Box / Bastion]
        end
    end

    subgraph SpokeVNet["Spoke VNet (10.1.0.0/16)"]
        subgraph AKSSubnet["AKS Subnet (10.1.0.0/20)"]
            SysPool[System Pool]
            UserPool[User Pool]
            GPUPool[GPU Pool]
        end
        subgraph DBSubnet["Database Subnet (10.1.16.0/24)"]
            SQLPE[SQL Private Endpoint]
        end
        subgraph PESubnet["Private Endpoints (10.1.17.0/24)"]
            KVPE[Key Vault PE]
            ACRPE[ACR PE]
        end
        subgraph AppGWSubnet["App Gateway (10.1.18.0/24)"]
            AppGW[Application Gateway]
        end
    end

    ExtUsers -->|HTTPS| AzFW
    VPNUsers -->|IPSec| VPNGW
    AzFW -->|Filtered| AppGW
    AppGW -->|Route| AKSSubnet
    VPNGW ---|VNet| MgmtSubnet
    HubVNet <-->|Peering| SpokeVNet
    AKSSubnet -->|Private| SQLPE
    AKSSubnet -->|Private| KVPE
    AKSSubnet -->|Private| ACRPE
```

### Hub VNet

The hub VNet serves as the central connectivity point:

| Subnet | CIDR | Purpose |
|--------|------|---------|
| AzureFirewallSubnet | 10.0.1.0/24 | Azure Firewall for traffic inspection and filtering |
| GatewaySubnet | 10.0.2.0/24 | VPN Gateway for site-to-site and point-to-site connectivity |
| ManagementSubnet | 10.0.3.0/24 | Jump boxes, bastion hosts, and management tools |

### Spoke VNet

The spoke VNet hosts application workloads:

| Subnet | CIDR | Purpose |
|--------|------|---------|
| AKS Subnet | 10.1.0.0/20 | Kubernetes node pools (4,096 addresses for pod density) |
| Database Subnet | 10.1.16.0/24 | SQL Database private endpoints |
| Private Endpoints | 10.1.17.0/24 | Key Vault and ACR private endpoints |
| App Gateway | 10.1.18.0/24 | Application Gateway for L7 load balancing |

### VNet Peering

- **Hub to Spoke**: Allows gateway transit so spoke resources can use the VPN Gateway
- **Spoke to Hub**: Allows forwarded traffic so all egress routes through the firewall

## Security Model

```mermaid
graph TD
    subgraph IdentityLayer["Identity & Access"]
        AAD[Azure Active Directory]
        RBAC[Azure RBAC]
        WI[Workload Identity]
        ManagedID[Managed Identities]
    end

    subgraph NetworkLayer["Network Security"]
        FW[Azure Firewall]
        NSG[Network Security Groups]
        PE[Private Endpoints]
        DNS[Private DNS Zones]
    end

    subgraph DataLayer["Data Protection"]
        KV[Key Vault]
        TDE[Transparent Data Encryption]
        Encryption[Storage Encryption]
        TLS[TLS 1.2+]
    end

    subgraph MonitorLayer["Monitoring & Detection"]
        Defender[Microsoft Defender]
        ThreatDetect[SQL Threat Detection]
        Audit[Audit Logging]
        LA[Log Analytics]
    end

    AAD --> RBAC
    AAD --> WI
    RBAC --> ManagedID
    FW --> NSG
    NSG --> PE
    PE --> DNS
    KV --> TDE
    KV --> TLS
    Defender --> ThreatDetect
    ThreatDetect --> Audit
    Audit --> LA
```

### Identity and Access Management

1. **Azure Active Directory Integration**: All services authenticate via AAD
2. **RBAC Authorization**: Key Vault uses RBAC (not access policies) for granular permissions
3. **Workload Identity**: AKS pods use federated workload identity to access Azure resources
4. **Managed Identities**: AKS, SQL Server, and other services use managed identities (no credential management)
5. **AKS Admin Groups**: Cluster admin access controlled via AAD group membership

### Network Security

1. **Azure Firewall**: All egress traffic inspected; only allowed FQDNs and protocols pass
2. **NSGs**: Per-subnet security rules with deny-all-inbound default
3. **Private Endpoints**: All PaaS services accessed exclusively via private endpoints
4. **Private DNS Zones**: Internal name resolution for private endpoints
5. **UDR Forced Tunneling**: AKS egress forced through Azure Firewall

### Data Protection

1. **Key Vault**: All secrets, keys, and certificates stored centrally with purge protection
2. **TDE**: SQL databases encrypted at rest with transparent data encryption
3. **TLS 1.2+**: Minimum TLS version enforced on all services
4. **Encryption at Rest**: All storage encrypted with Microsoft-managed keys

## Data Flow

```mermaid
sequenceDiagram
    participant User as End User
    participant FW as Azure Firewall
    participant AppGW as App Gateway
    participant AKS as AKS Cluster
    participant KV as Key Vault
    participant SQL as Azure SQL
    participant LA as Log Analytics

    User->>FW: HTTPS Request
    FW->>FW: Inspect & Filter
    FW->>AppGW: Forward Allowed Traffic
    AppGW->>AppGW: SSL Termination & WAF
    AppGW->>AKS: Route to Backend Pod
    AKS->>KV: Fetch Secrets (CSI Driver)
    KV-->>AKS: Return Secrets
    AKS->>SQL: Query Database (Private Endpoint)
    SQL-->>AKS: Return Results
    AKS-->>AppGW: Response
    AppGW-->>FW: Response
    FW-->>User: Response

    Note over AKS,LA: Continuous Monitoring
    AKS->>LA: Container Logs & Metrics
    SQL->>LA: Query Insights & Audit Logs
    KV->>LA: Audit Events
    LA->>LA: Alert Evaluation
```

### Request Flow

1. External traffic enters via Azure Firewall public IP
2. Firewall inspects traffic against network and application rules
3. Allowed traffic is DNAT'd to the Application Gateway
4. Application Gateway performs SSL termination and WAF inspection
5. Requests are routed to AKS pods based on ingress rules
6. AKS pods retrieve secrets from Key Vault via CSI driver
7. Database queries traverse private endpoints to Azure SQL
8. Responses follow the reverse path

### Monitoring Flow

- All Azure resources emit diagnostic logs to Log Analytics
- Container Insights provides real-time pod and node metrics
- Application Insights tracks application-level telemetry
- Metric alerts trigger notifications via Action Groups

## Disaster Recovery

```mermaid
graph LR
    subgraph Primary["Primary Region (East US 2)"]
        AKS1[AKS Cluster]
        SQL1[SQL Primary]
        KV1[Key Vault]
        ACR1[Container Registry]
    end

    subgraph Secondary["Secondary Region (West US 2)"]
        SQL2[SQL Secondary]
        ACR2[ACR Geo-Replica]
    end

    SQL1 -->|Automatic Failover| SQL2
    ACR1 -->|Geo-Replication| ACR2

    subgraph Backup["Backup Strategy"]
        STR[Short-term: 7-35 days]
        LTR_W[Long-term Weekly]
        LTR_M[Long-term Monthly]
        LTR_Y[Long-term Yearly]
    end

    SQL1 --> STR
    SQL1 --> LTR_W
    SQL1 --> LTR_M
    SQL1 --> LTR_Y
```

### Recovery Objectives

| Service | RPO | RTO | Strategy |
|---------|-----|-----|----------|
| AKS Cluster | Minutes | 15-30 min | Multi-AZ node pools, pod disruption budgets |
| Azure SQL | < 5 sec | < 60 min | Auto-failover group with read replicas |
| Key Vault | N/A | Instant | Soft-delete with purge protection (90 days) |
| Container Registry | N/A | Minutes | Premium SKU with geo-replication |
| Application Data | Varies | Varies | Depends on application backup strategy |

### SQL Backup Strategy

| Tier | Retention | Purpose |
|------|-----------|---------|
| Point-in-time (PITR) | 7-35 days | Accidental data modification recovery |
| Weekly LTR | Up to 5 weeks | Weekly checkpoint |
| Monthly LTR | Up to 12 months | Monthly archival |
| Yearly LTR | Up to 5 years | Compliance and auditing |

### AKS High Availability

1. **Multi-AZ Deployment**: Node pools span availability zones 1, 2, and 3
2. **Auto-scaling**: Cluster auto-scaler adjusts node count based on demand
3. **Pod Disruption Budgets**: Ensure minimum replicas during maintenance
4. **Maintenance Windows**: Upgrades scheduled during off-peak hours (Tue/Wed 01:00-04:00)

### Failover Procedures

1. **SQL Failover**: Automatic failover group with 60-minute grace period
   - Read-write endpoint automatically redirects to new primary
   - Read-only endpoint continues serving from the new secondary
2. **AKS Recovery**: Redeploy from IaC if regional failure occurs
   - Container images available from geo-replicated ACR
   - Secrets available from Key Vault (which is zone-redundant)
3. **DNS Failover**: Private DNS zones linked to both hub and spoke VNets

## Resource Naming Convention

All resources follow the pattern: `<resource_type>-<project>-<environment>`

| Resource Type | Prefix | Example |
|---------------|--------|---------|
| Resource Group | rg- | rg-myproject-prod |
| Virtual Network | vnet- | vnet-hub-myproject-prod |
| Subnet | snet- | snet-aks-myproject-prod |
| NSG | nsg- | nsg-aks-myproject-prod |
| AKS Cluster | aks- | aks-myproject-prod |
| Key Vault | kv- | kv-myproject-prod |
| SQL Server | sql- | sql-myproject-prod |
| Storage Account | st | stmyprojectprod |
| Log Analytics | law- | law-myproject-prod |
| Firewall | fw- | fw-myproject-prod |
| Private Endpoint | pe- | pe-sql-myproject-prod |
