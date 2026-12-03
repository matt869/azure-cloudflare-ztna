# Onboarding Guide

## Prerequisites

- **Terraform** `>= 1.6.0`
- **Azure CLI** (`az`) authenticated to the target subscription
- **Cloudflare Account** with Zero Trust enabled and an active DNS zone
- **Microsoft Entra ID** tenant (optional for `dev`, recommended for `staging`/`prod`)
- **Go `>= 1.22`** (for `tests/terraform/plan_test.go`)

## 1. Provision Remote Terraform State Storage

Create the Azure Storage accounts referenced in `environments/<env>/backend.tf` (example for `dev`):

```bash
az group create --name rg-ztna-tfstate --location eastus2
az storage account create \
  --name stztnatfstatedev \
  --resource-group rg-ztna-tfstate \
  --sku Standard_LRS \
  --min-tls-version TLS1_2 \
  --allow-blob-public-access false
az storage container create \
  --name tfstate \
  --account-name stztnatfstatedev
```

## 2. Configure Cloudflare API Token

Create a scoped Cloudflare API Token with:
- `Account` -> `Cloudflare Tunnel`: `Edit`
- `Account` -> `Access: Apps and Policies`: `Edit`
- `Account` -> `Access: Organizations, Identity Providers, and Groups`: `Edit`
- `Account` -> `Zero Trust`: `Edit`
- `Zone` -> `DNS`: `Edit`

## 3. Configure Microsoft Entra ID (Optional / Staging & Prod)

1. Register a Web Application in **Entra ID -> App registrations**.
2. Add the Cloudflare Zero Trust callback URL: `https://<your-team-name>.cloudflareaccess.com/cdn-cgi/access/callback`.
3. Grant `User.Read` and `GroupMember.Read.All` permissions.
4. Set `enable_entra_idp = true` and pass `TF_VAR_entra_client_id` and `TF_VAR_entra_client_secret`.

## 4. Configure GitHub Actions OIDC & Environments

In your GitHub repository settings, create environments `dev`, `staging`, and `prod` (require manual reviewers on `staging` and `prod`).

Set repository/environment **Variables**:
- `AZURE_CLIENT_ID`
- `AZURE_TENANT_ID`
- `AZURE_SUBSCRIPTION_ID`
- `CLOUDFLARE_ACCOUNT_ID`
- `CLOUDFLARE_ZONE_ID`
- `ZTNA_DOMAIN`
- `ENTRA_CLIENT_ID` (if Entra IdP enabled)

Set **Secrets**:
- `CLOUDFLARE_API_TOKEN`
- `ENTRA_CLIENT_SECRET` (if Entra IdP enabled)

## 5. Deploy `dev` Locally

```bash
export CLOUDFLARE_API_TOKEN="..."
export TF_VAR_azure_tenant_id="..."
export TF_VAR_cloudflare_account_id="..."
export TF_VAR_cloudflare_zone_id="..."
export TF_VAR_domain="example.com"

make init ENV=dev
make plan ENV=dev
make apply ENV=dev
```

## 6. Verify Enforcement

```bash
PORTAL_URL="https://dev-app.example.com" \
API_URL="https://dev-api.example.com/healthz" \
./scripts/validate-access.sh
```
