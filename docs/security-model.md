# Security Model

This platform replaces traditional VPNs and public bastion hosts with identity-aware, per-request Zero Trust access.

## Security Guarantees

1. **Zero Inbound Public Exposure**
   - No public IP addresses are attached to any Azure VM NIC.
   - `nsg-connector` denies all inbound traffic from `Internet` (priority `100`).
   - `nsg-origin` accepts traffic exclusively from `snet-connector` and denies all other inbound traffic (priority `4096`).
   - All origin reachability occurs over outbound-initiated `cloudflared` tunnels from Azure to Cloudflare edge.

2. **Identity-First Access & Least Privilege**
   - Human users authenticate via Microsoft Entra ID (OIDC with PKCE enabled) before reaching `portal`, `api`, or `ssh` endpoints.
   - **Engineering** (`policies/access/engineering.yaml`) has access to the internal portal, API, and browser-rendered/proxied SSH (`4h` TTL).
   - **Contractors** (`policies/access/contractors.yaml`) are restricted to explicit allowlisted emails on the internal portal only and cannot access SSH.
   - **Service Tokens** (`policies/access/service-tokens.yaml`) use `non_identity` policies scoped strictly to the internal API for CI/CD health probes.
   - Geo-fencing (`allowed_countries`) is enforced on interactive policies.

3. **Secret & Identity Hygiene**
   - Password authentication is disabled on all Linux VMs (`disable_password_authentication = true`); ED25519 SSH keys are enforced.
   - Tunnel tokens are stored in Azure Key Vault (`enable_rbac_authorization = true`), and connectors read them using System-Assigned Managed Identities.
   - `cloudflared` runs under a hardened systemd unit (`NoNewPrivileges=true`, `PrivateTmp=true`, `ProtectSystem=strict`, `ProtectHome=true`).
   - Staging and production Key Vaults enable purge protection (`key_vault_purge_protection = true`).

4. **CI/CD & Supply-Chain Controls**
   - GitHub Actions workflows authenticate to Azure via OpenID Connect (`azure/login@v2` + `ARM_USE_OIDC=true`) with no long-lived Azure service principal secrets.
   - Automated `tflint`, `checkov`, `shellcheck`, and YAML schema validation run on pull requests and weekly schedules.
