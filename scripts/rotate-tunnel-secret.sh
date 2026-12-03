#!/usr/bin/env bash
set -euo pipefail

# Rotate the Cloudflare Tunnel secret stored in Azure Key Vault and
# roll the updated token onto connector VMs via Azure Run Command.
#
# Required env vars:
#   CLOUDFLARE_API_TOKEN
#   CLOUDFLARE_ACCOUNT_ID
#   TUNNEL_ID
#   KEY_VAULT_NAME
#   RESOURCE_GROUP_NAME

CLOUDFLARE_API_TOKEN="${CLOUDFLARE_API_TOKEN:?CLOUDFLARE_API_TOKEN is required}"
CLOUDFLARE_ACCOUNT_ID="${CLOUDFLARE_ACCOUNT_ID:?CLOUDFLARE_ACCOUNT_ID is required}"
TUNNEL_ID="${TUNNEL_ID:?TUNNEL_ID is required}"
KEY_VAULT_NAME="${KEY_VAULT_NAME:?KEY_VAULT_NAME is required}"
RESOURCE_GROUP_NAME="${RESOURCE_GROUP_NAME:?RESOURCE_GROUP_NAME is required}"
SECRET_NAME="${SECRET_NAME:-cloudflare-tunnel-token}"

log() {
  printf '[rotate-tunnel-secret] %s\n' "$*" >&2
}

for cmd in curl jq az openssl; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    log "ERROR: Required command '${cmd}' not found."
    exit 1
  fi
done

NEW_SECRET_B64="$(openssl rand -base64 32)"

log "Updating tunnel secret in Cloudflare API for tunnel ${TUNNEL_ID}..."
API_RESP="$(curl -fsS -X PATCH \
  "https://api.cloudflare.com/client/v4/accounts/${CLOUDFLARE_ACCOUNT_ID}/cfd_tunnel/${TUNNEL_ID}" \
  -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
  -H "Content-Type: application/json" \
  --data "{\"tunnel_secret\":\"${NEW_SECRET_B64}\"}")"

if [[ "$(jq -r '.success' <<< "${API_RESP}")" != "true" ]]; then
  log "ERROR: Cloudflare tunnel update failed: ${API_RESP}"
  exit 1
fi

log "Fetching rotated tunnel run token..."
TOKEN_RESP="$(curl -fsS \
  "https://api.cloudflare.com/client/v4/accounts/${CLOUDFLARE_ACCOUNT_ID}/cfd_tunnel/${TUNNEL_ID}/token" \
  -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}")"

if [[ "$(jq -r '.success' <<< "${TOKEN_RESP}")" != "true" ]]; then
  log "ERROR: Failed to fetch rotated tunnel token: ${TOKEN_RESP}"
  exit 1
fi

NEW_TOKEN="$(jq -r '.result' <<< "${TOKEN_RESP}")"

log "Storing rotated token in Azure Key Vault '${KEY_VAULT_NAME}'..."
az keyvault secret set \
  --vault-name "${KEY_VAULT_NAME}" \
  --name "${SECRET_NAME}" \
  --value "${NEW_TOKEN}" \
  --output none

log "Listing connector VMs in resource group '${RESOURCE_GROUP_NAME}'..."
VM_NAMES="$(az vm list \
  --resource-group "${RESOURCE_GROUP_NAME}" \
  --query "[?starts_with(name, 'vm-cfd-')].name" -o tsv)"

for vm in ${VM_NAMES}; do
  log "Rolling cloudflared service on ${vm}..."
  az vm run-command invoke \
    --resource-group "${RESOURCE_GROUP_NAME}" \
    --name "${vm}" \
    --command-id RunShellScript \
    --scripts "
      az login --identity --output none
      TOKEN=\$(az keyvault secret show --vault-name '${KEY_VAULT_NAME}' --name '${SECRET_NAME}' --query value -o tsv)
      printf 'CLOUDFLARE_TUNNEL_TOKEN=%s\nCLOUDFLARED_METRICS=127.0.0.1:2000\n' \"\$TOKEN\" > /etc/cloudflared/env
      chmod 0600 /etc/cloudflared/env
      systemctl restart cloudflared
    " \
    --output none
done

log "Tunnel secret rotation complete."
