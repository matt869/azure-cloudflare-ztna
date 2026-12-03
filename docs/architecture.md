# Architecture

This repository implements a **Zero Trust Network Access (ZTNA)** gateway bridging **Cloudflare Zero Trust** (Edge Enforcement, Access, Gateway, Tunnel) with **Microsoft Azure** private workloads.

## High-Level Topology

```mermaid
flowchart LR
    User["User / CI Runner"] -->|"HTTPS / SSH (TLS)"| CFEdge["Cloudflare Edge + Access + Gateway"]
    CFEdge -->|"Entra ID OIDC / Service Token"| IdP["Microsoft Entra ID"]
    CFEdge <-->|"Outbound QUIC / HTTP2 Tunnel (TCP 443, UDP/TCP 7844)"| Connectors["Azure Connector Subnet (snet-connector): cloudflared HA VMs"]
    Connectors -->|"Private VNet Traffic (8080, 22)"| Origin["Azure Origin Subnet (snet-origin): Private App VM"]
    Connectors -->|"Managed Identity (RBAC)"| KV["Azure Key Vault"]
    KV -->|"Audit Logs"| LAW["Azure Log Analytics + Monitor"]
    CFEdge -.->|"Optional Logpush"| Storage["Azure Storage (ztna-logs)"]
```

## Core Components

### 1. Cloudflare Zero Trust Control Plane (`modules/cloudflare-zero-trust`)
- **Cloudflare Tunnel (`cloudflare_zero_trust_tunnel_cloudflared`)**: Remote-managed tunnel (`config_src = "cloudflare"`) with WARP private routing enabled for the origin subnet CIDR.
- **Proxied DNS (`cloudflare_record`)**: CNAME records (`<env>-app`, `<env>-api`, `<env>-ssh`) pointing to `<tunnel_id>.cfargotunnel.com`.
- **Cloudflare Access**:
  - Identity provider integration with **Microsoft Entra ID** (`azureAD` with PKCE and group claims).
  - Access Groups (`engineering`, `contractors`) and Service Tokens (`ci-smoke-test`, `uptime-monitor`) sourced from `policies/access/*.yaml`.
  - Per-application policies enforcing identity, country allowlists, and session TTLs.
- **Cloudflare Gateway (`cloudflare_zero_trust_gateway_policy`)**: DNS threat-category blocking and HTTP inspection rules loaded from `policies/gateway/egress.yaml`.

### 2. Azure Private Origin & Connectors (`modules/azure-origin`)
- **Zero Public Inbound Footprint**: Neither the connector VMs nor the origin workload VM have public IP addresses.
- **Network Segmentation**:
  - `snet-connector`: Hosts 1–3 HA `cloudflared` VMs. Inbound from `Internet` is explicitly denied. Outbound traffic goes through an Azure NAT Gateway only on TCP `443` and TCP/UDP `7844` to Cloudflare edge, plus internal ports to `snet-origin`.
  - `snet-origin`: Hosts the private origin application VM (`cidrhost(origin_subnet_prefix, 10)`). Accepts inbound traffic **only** from `snet-connector`.
- **Credential Storage**: The tunnel run token is stored in **Azure Key Vault** with RBAC authorization enabled; connector VMs authenticate via System-Assigned Managed Identity (`Key Vault Secrets User`).

### 3. Observability (`modules/observability`)
- **Azure Log Analytics Workspace**: Collects Key Vault `AuditEvent` logs and platform metrics.
- **Azure Monitor Alerts**: Alerts SecOps via an Action Group when connector VM CPU exceeds 85%.
- **Azure Storage Account**: TLS 1.2+, HTTPS-only private archive container (`ztna-logs`) for optional Cloudflare Logpush jobs (`access_requests`, `gateway_http`).

## Environment Layout

| Environment | VNet CIDR | Connectors | VM SKU | Key Vault Purge Protection | Log Retention |
| --- | --- | --- | --- | --- | --- |
| `dev` | `10.40.0.0/16` | 1 | `Standard_B1s` | Disabled | 30 days |
| `staging` | `10.50.0.0/16` | 2 | `Standard_B2s` | Enabled | 90 days |
| `prod` | `10.60.0.0/16` | 3 | `Standard_D2s_v3` | Enabled | 365 days |
