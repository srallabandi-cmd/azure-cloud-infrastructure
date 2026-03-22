# Operations Runbook

## Table of Contents

- [Common Operations](#common-operations)
  - [Scale AKS Node Pools](#scale-aks-node-pools)
  - [Rotate Secrets](#rotate-secrets)
  - [SQL Failover](#sql-failover)
  - [Update Kubernetes Version](#update-kubernetes-version)
  - [Deploy Application Updates](#deploy-application-updates)
- [Troubleshooting](#troubleshooting)
  - [AKS Pod Failures](#aks-pod-failures)
  - [SQL Connectivity Issues](#sql-connectivity-issues)
  - [Key Vault Access Denied](#key-vault-access-denied)
  - [Network Connectivity](#network-connectivity)
  - [High Resource Utilization](#high-resource-utilization)
- [Monitoring and Alerting Guide](#monitoring-and-alerting-guide)
  - [Alert Types and Responses](#alert-types-and-responses)
  - [Dashboard Overview](#dashboard-overview)
  - [Log Queries](#log-queries)
- [Incident Response](#incident-response)
  - [Severity Levels](#severity-levels)
  - [Incident Workflow](#incident-workflow)
  - [Communication Templates](#communication-templates)

---

## Common Operations

### Scale AKS Node Pools

#### Scale System Node Pool

```bash
# View current node pool status
az aks nodepool show \
  --resource-group rg-myproject-prod \
  --cluster-name aks-myproject-prod \
  --name system

# Update auto-scaling limits
az aks nodepool update \
  --resource-group rg-myproject-prod \
  --cluster-name aks-myproject-prod \
  --name system \
  --min-count 3 \
  --max-count 15 \
  --enable-cluster-autoscaler

# Manual scale (temporarily override auto-scaler)
az aks nodepool scale \
  --resource-group rg-myproject-prod \
  --cluster-name aks-myproject-prod \
  --name system \
  --node-count 5
```

#### Scale User Node Pool

```bash
# View current status
az aks nodepool show \
  --resource-group rg-myproject-prod \
  --cluster-name aks-myproject-prod \
  --name user

# Update limits
az aks nodepool update \
  --resource-group rg-myproject-prod \
  --cluster-name aks-myproject-prod \
  --name user \
  --min-count 5 \
  --max-count 30 \
  --enable-cluster-autoscaler
```

#### Scale GPU Node Pool

```bash
# Scale up for ML workloads
az aks nodepool update \
  --resource-group rg-myproject-prod \
  --cluster-name aks-myproject-prod \
  --name gpu \
  --min-count 1 \
  --max-count 10

# Scale down after workload completes
az aks nodepool update \
  --resource-group rg-myproject-prod \
  --cluster-name aks-myproject-prod \
  --name gpu \
  --min-count 0 \
  --max-count 5
```

### Rotate Secrets

#### Using the rotation script

```bash
# List all secrets
./scripts/rotate-secrets.sh -v kv-myproject-prod -l

# Rotate SQL admin password
./scripts/rotate-secrets.sh -v kv-myproject-prod -s sql-admin-password

# Rotate all secrets
./scripts/rotate-secrets.sh -v kv-myproject-prod -a
```

#### Manual Secret Rotation

```bash
# Generate new password
NEW_PASSWORD=$(openssl rand -base64 32 | tr -dc 'A-Za-z0-9!@#$%&*()-_=+' | head -c 32)

# Update Key Vault secret
az keyvault secret set \
  --vault-name kv-myproject-prod \
  --name sql-admin-password \
  --value "$NEW_PASSWORD" \
  --content-type "password"

# Update SQL Server
az sql server update \
  --name sql-myproject-prod \
  --resource-group rg-myproject-prod \
  --admin-password "$NEW_PASSWORD"

# Restart affected pods to pick up new secrets
kubectl rollout restart deployment -n app
```

### SQL Failover

#### Initiate Manual Failover

```bash
# Check current failover group status
az sql failover-group show \
  --name fg-myproject-prod \
  --server sql-myproject-prod \
  --resource-group rg-myproject-prod

# Initiate planned failover (no data loss)
az sql failover-group set-primary \
  --name fg-myproject-prod \
  --server sql-myproject-prod-secondary \
  --resource-group rg-myproject-prod

# Verify failover completed
az sql failover-group show \
  --name fg-myproject-prod \
  --server sql-myproject-prod-secondary \
  --resource-group rg-myproject-prod \
  --query "replicationRole"
```

#### Failback to Primary

```bash
# After resolving the original issue, fail back
az sql failover-group set-primary \
  --name fg-myproject-prod \
  --server sql-myproject-prod \
  --resource-group rg-myproject-prod
```

### Update Kubernetes Version

```bash
# Check available versions
az aks get-versions --location eastus2 --output table

# Check current version
az aks show \
  --resource-group rg-myproject-prod \
  --name aks-myproject-prod \
  --query kubernetesVersion

# Upgrade control plane first
az aks upgrade \
  --resource-group rg-myproject-prod \
  --name aks-myproject-prod \
  --kubernetes-version 1.29.0 \
  --control-plane-only

# Upgrade node pools one at a time
az aks nodepool upgrade \
  --resource-group rg-myproject-prod \
  --cluster-name aks-myproject-prod \
  --name system \
  --kubernetes-version 1.29.0

az aks nodepool upgrade \
  --resource-group rg-myproject-prod \
  --cluster-name aks-myproject-prod \
  --name user \
  --kubernetes-version 1.29.0
```

### Deploy Application Updates

```bash
# Build and push container image
az acr build \
  --registry acrmyprojectprod \
  --image myapp:v2.0.0 \
  --file Dockerfile .

# Update Kubernetes deployment
kubectl set image deployment/myapp \
  myapp=acrmyprojectprod.azurecr.io/myapp:v2.0.0 \
  -n app

# Monitor rollout
kubectl rollout status deployment/myapp -n app

# Rollback if needed
kubectl rollout undo deployment/myapp -n app
```

---

## Troubleshooting

### AKS Pod Failures

#### Pods in CrashLoopBackOff

```bash
# Check pod status
kubectl get pods -A --field-selector status.phase!=Running

# View pod events
kubectl describe pod <pod-name> -n <namespace>

# Check logs
kubectl logs <pod-name> -n <namespace> --previous

# Check resource quotas
kubectl describe resourcequota -n <namespace>

# Check node resources
kubectl top nodes
kubectl top pods -n <namespace>
```

#### Pods in Pending State

```bash
# Check if nodes are available
kubectl get nodes
kubectl describe node <node-name>

# Check for resource constraints
kubectl describe pod <pod-name> -n <namespace> | grep -A 5 Events

# Check cluster autoscaler status
kubectl get configmap cluster-autoscaler-status -n kube-system -o yaml

# Force scale up if needed
az aks nodepool scale \
  --resource-group rg-myproject-prod \
  --cluster-name aks-myproject-prod \
  --name user \
  --node-count 5
```

#### Image Pull Failures

```bash
# Verify ACR access
az aks check-acr \
  --resource-group rg-myproject-prod \
  --name aks-myproject-prod \
  --acr acrmyprojectprod.azurecr.io

# Check ACR credentials
kubectl get secrets -n <namespace> | grep acr

# Verify image exists
az acr repository show-tags \
  --name acrmyprojectprod \
  --repository myapp
```

### SQL Connectivity Issues

#### Connection Timeouts

```bash
# Verify private endpoint status
az network private-endpoint show \
  --name pe-sql-myproject-prod \
  --resource-group rg-myproject-prod \
  --query "privateLinkServiceConnections[0].privateLinkServiceConnectionState"

# Check DNS resolution from AKS
kubectl run dns-test --rm -it --image=busybox -- nslookup sql-myproject-prod.database.windows.net

# Verify NSG rules allow SQL traffic
az network nsg rule list \
  --nsg-name nsg-database-myproject-prod \
  --resource-group rg-myproject-prod \
  --output table

# Check SQL server firewall
az sql server firewall-rule list \
  --server sql-myproject-prod \
  --resource-group rg-myproject-prod
```

#### Authentication Failures

```bash
# Verify AAD admin is configured
az sql server ad-admin list \
  --server sql-myproject-prod \
  --resource-group rg-myproject-prod

# Test connection with current credentials
az sql db show-connection-string \
  --server sql-myproject-prod \
  --name db-myproject-prod \
  --client ado.net

# Check Key Vault for current password
az keyvault secret show \
  --vault-name kv-myproject-prod \
  --name sql-admin-password \
  --query "attributes.{Created:created, Updated:updated, Expires:expires}"
```

### Key Vault Access Denied

```bash
# Check RBAC assignments
az role assignment list \
  --scope "/subscriptions/<sub-id>/resourceGroups/rg-myproject-prod/providers/Microsoft.KeyVault/vaults/kv-myproject-prod" \
  --output table

# Verify managed identity has access
az role assignment list \
  --assignee <identity-object-id> \
  --scope "/subscriptions/<sub-id>/resourceGroups/rg-myproject-prod/providers/Microsoft.KeyVault/vaults/kv-myproject-prod" \
  --output table

# Check network rules
az keyvault network-rule list \
  --name kv-myproject-prod

# Verify private endpoint connection
az keyvault private-endpoint-connection list \
  --vault-name kv-myproject-prod \
  --query "[].{Name:name, Status:privateLinkServiceConnectionState.status}"
```

### Network Connectivity

#### Test Firewall Rules

```bash
# Check firewall rules
az network firewall policy rule-collection-group list \
  --policy-name fwpol-myproject-prod \
  --resource-group rg-myproject-prod

# View firewall logs (via Log Analytics)
az monitor log-analytics query \
  --workspace law-myproject-prod \
  --analytics-query "AzureDiagnostics | where Category == 'AzureFirewallNetworkRule' | where TimeGenerated > ago(1h) | project TimeGenerated, msg_s | order by TimeGenerated desc | take 50"

# Check denied traffic
az monitor log-analytics query \
  --workspace law-myproject-prod \
  --analytics-query "AzureDiagnostics | where Category == 'AzureFirewallNetworkRule' | where msg_s contains 'Deny' | where TimeGenerated > ago(1h) | take 50"
```

#### NSG Flow Logs

```bash
# Check effective NSG rules for a NIC
az network nic list-effective-nsg \
  --name <nic-name> \
  --resource-group <mc-resource-group>
```

### High Resource Utilization

```bash
# Check AKS node utilization
kubectl top nodes

# Check pod resource usage
kubectl top pods -A --sort-by=cpu

# Check for evicted pods
kubectl get pods -A --field-selector status.phase=Failed | grep Evicted

# Check Horizontal Pod Autoscaler status
kubectl get hpa -A

# Review cluster autoscaler events
kubectl get events -n kube-system | grep cluster-autoscaler
```

---

## Monitoring and Alerting Guide

### Alert Types and Responses

| Alert | Severity | Response | SLA |
|-------|----------|----------|-----|
| AKS Node CPU > 80% | Warning (Sev 2) | Scale node pool or investigate workloads | 30 min |
| AKS Node Memory > 85% | Warning (Sev 2) | Scale node pool or optimize pods | 30 min |
| AKS Pod Restart Count > 5 | Warning (Sev 2) | Investigate pod logs and events | 15 min |
| SQL DTU > 80% | Warning (Sev 2) | Scale database SKU or optimize queries | 30 min |
| SQL Storage > 90% | Critical (Sev 1) | Increase max size or archive data | 15 min |
| Key Vault Throttling | Warning (Sev 2) | Review access patterns | 60 min |
| Firewall Denied Traffic Spike | Warning (Sev 2) | Review security and update rules if needed | 30 min |

### Dashboard Overview

The Azure Dashboard (`dash-<project>-<env>`) provides:

1. **Infrastructure Overview**: Links to key services and environment summary
2. **Kubernetes Pod Status**: Real-time pod inventory by namespace and status
3. **AKS Node CPU Usage**: Time series chart of CPU utilization per node
4. **AKS Node Memory Usage**: Time series chart of memory utilization per node
5. **Container Error Logs**: Count of stderr log entries over time

Access the dashboard at: `https://portal.azure.com/#dashboard`

### Log Queries

#### AKS Pod Failures in Last Hour

```kql
KubePodInventory
| where TimeGenerated > ago(1h)
| where PodStatus in ("Failed", "Unknown")
| summarize count() by ClusterName, Namespace, Name, PodStatus
| order by count_ desc
```

#### Container Restart Count

```kql
KubePodInventory
| where TimeGenerated > ago(1h)
| where ContainerRestartCount > 0
| summarize MaxRestarts = max(ContainerRestartCount) by ClusterName, Namespace, Name
| where MaxRestarts > 3
| order by MaxRestarts desc
```

#### SQL Slow Queries

```kql
AzureDiagnostics
| where ResourceProvider == "MICROSOFT.SQL"
| where Category == "QueryStoreRuntimeStatistics"
| where TimeGenerated > ago(1h)
| extend duration_ms = toreal(duration_d) / 1000
| where duration_ms > 1000
| project TimeGenerated, database_name_s, query_id_d, duration_ms
| order by duration_ms desc
| take 20
```

#### Key Vault Access Audit

```kql
AzureDiagnostics
| where ResourceProvider == "MICROSOFT.KEYVAULT"
| where Category == "AuditEvent"
| where TimeGenerated > ago(24h)
| project TimeGenerated, OperationName, ResultType, CallerIPAddress, identity_claim_upn_s
| order by TimeGenerated desc
```

#### Firewall Denied Traffic

```kql
AzureDiagnostics
| where Category == "AzureFirewallNetworkRule"
| where msg_s contains "Deny"
| where TimeGenerated > ago(1h)
| parse msg_s with Protocol "request from " SourceIP ":" SourcePort " to " DestIP ":" DestPort ". Action: " Action
| summarize DeniedCount = count() by SourceIP, DestIP, DestPort, Protocol
| order by DeniedCount desc
```

#### Node Resource Pressure

```kql
Perf
| where ObjectName == "K8SNode"
| where CounterName in ("cpuUsageNanoCores", "memoryWorkingSetBytes")
| where TimeGenerated > ago(1h)
| summarize AvgValue = avg(CounterValue), MaxValue = max(CounterValue) by Computer, CounterName, bin(TimeGenerated, 5m)
| render timechart
```

---

## Incident Response

### Severity Levels

| Level | Description | Response Time | Examples |
|-------|-------------|---------------|----------|
| SEV 1 - Critical | Service down, data loss risk | 15 minutes | SQL failover, AKS cluster unreachable, data breach |
| SEV 2 - High | Major degradation, partial outage | 30 minutes | High CPU/memory, pod failures, connectivity issues |
| SEV 3 - Medium | Minor degradation, workaround available | 2 hours | Non-critical alert, single pod failure, slow queries |
| SEV 4 - Low | Informational, no impact | Next business day | Log anomalies, capacity planning, optimization |

### Incident Workflow

1. **Detection**: Alert fires or user report received
2. **Triage**: Assess severity, assign incident commander
3. **Investigation**: Gather data, identify root cause
4. **Mitigation**: Apply immediate fix or workaround
5. **Resolution**: Implement permanent fix
6. **Post-Mortem**: Document findings, create action items

### Communication Templates

#### Initial Incident Notification

```
INCIDENT REPORT - [SEV LEVEL]
Title: [Brief description]
Impact: [Affected services and user impact]
Status: Investigating
Start Time: [UTC timestamp]
Incident Commander: [Name]
Next Update: [Time for next update]
```

#### Status Update

```
INCIDENT UPDATE - [SEV LEVEL]
Title: [Brief description]
Status: [Investigating/Mitigating/Resolved]
Current Impact: [Current state of affected services]
Actions Taken: [List of actions performed]
Root Cause: [If identified]
Next Steps: [Planned actions]
Next Update: [Time for next update]
```

#### Resolution Notification

```
INCIDENT RESOLVED
Title: [Brief description]
Duration: [Start to end time]
Root Cause: [Summary]
Resolution: [What fixed the issue]
Impact Summary: [Number of users/services affected]
Follow-up Items: [Action items for preventing recurrence]
Post-mortem scheduled: [Date/time]
```

### Emergency Contacts

| Role | Contact | Responsibility |
|------|---------|---------------|
| Platform Engineering Lead | platform-alerts@example.com | Infrastructure issues |
| SRE On-call | sre-oncall@example.com | Service reliability |
| Security Team | security-alerts@example.com | Security incidents |
| Database Admin | dba-team@example.com | Database issues |
| Network Team | network-team@example.com | Network connectivity |

### Runbook Quick Reference

| Issue | First Action | Escalation |
|-------|-------------|------------|
| AKS cluster unreachable | Check Azure status, verify NSG rules | Platform Engineering |
| Pods not scheduling | Check node resources, autoscaler status | SRE On-call |
| SQL connection failures | Verify private endpoint, check credentials | Database Admin |
| Key Vault access denied | Check RBAC assignments, network rules | Security Team |
| High network latency | Check firewall rules, NSG flow logs | Network Team |
| Secret expiring | Run rotation script | Platform Engineering |
