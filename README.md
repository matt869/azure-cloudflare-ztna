# Azure + Cloudflare Zero Trust Gateway (`azure-cloudflare-ztna`)

Production-oriented **Zero Trust Network Access (ZTNA)** infrastructure-as-code project connecting private **Microsoft Azure** workloads to users and CI systems exclusively through **Cloudflare Zero Trust** (Tunnel, Access, Gateway, and Microsoft Entra ID).

## Key Capabilities

- **Zero Public Inbound Attack Surface**: Origin and `cloudflared` connector VMs have no public IPs; Azure NSGs deny all inbound Internet traffic and permit only outbound tunnel connections (`443/tcp`, `7844/tcp+udp`) through a NAT Gateway.
- **Identity-Aware Access Control**: Integrates Microsoft Entra ID (`azureAD` + PKCE), role-based Access Groups (`engineering`, `contractors`), geo-fencing, and `non_identity` service tokens defined declaratively in `policies/`.
- **Declarative Gateway Egress Filtering**: Blocks threat DNS categories and automated HTTP scanners via `cloudflare_zero_trust_gateway_policy`.
- **High-Availability Connectors & Key Vault RBAC**: Deploys 1 (`dev`), 2 (`staging`), or 3 (`prod`) `cloudflared` VMs using System-Assigned Managed Identity and hardened systemd sandboxing.
- **Observability & Automated CI/CD**: Azure Log Analytics, Key Vault audit diagnostics, Azure Monitor alerts, optional Cloudflare Logpush, GitHub Actions OIDC plan/apply pipelines, and Checkov/TFLint/ShellCheck gates.

## Repository Structure

```text
.
├── .github/workflows/        # CI/CD pipelines (plan, apply, security-scan)
├── cloudflared/              # Reference tunnel config template & hardened systemd unit
├── docs/                     # Architecture, security model, onboarding, and runbook
├── environments/             # Multi-env roots (dev, staging, prod)
├── modules/
│   ├── azure-origin/         # VNet, zero-inbound NSGs, NAT GW, Key Vault, origin & connector VMs
│   ├── cloudflare-zero-trust/# Tunnel, routes, DNS, Entra IdP, Access apps/policies, Gateway
│   └── observability/        # Log Analytics, Storage archive, Monitor alerts, Logpush
├── policies/
│   ├── access/               # YAML definitions for engineering, contractors, service tokens
│   └── gateway/              # YAML definitions for DNS/HTTP egress filtering
├── scripts/                  # Bootstrap, secret rotation, validation, and safe destroy scripts
└── tests/                    # Go Terraform validation tests & bash integration checks
```

## Quick Start

```bash
# Format, lint, and validate all environments
make fmt-check
make lint
make validate

# Deploy dev (requires Azure & Cloudflare credentials)
make init ENV=dev
make plan ENV=dev
make apply ENV=dev

# Verify Zero Trust enforcement
PORTAL_URL="https://dev-app.example.com" \
API_URL="https://dev-api.example.com/healthz" \
./scripts/validate-access.sh
```

## Documentation

- [Architecture](docs/architecture.md)
- [Security Model](docs/security-model.md)
- [Onboarding Guide](docs/onboarding.md)
- [Operations Runbook](docs/runbook.md)

## License

[MIT](LICENSE)
