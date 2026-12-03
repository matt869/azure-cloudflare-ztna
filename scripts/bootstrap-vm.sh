#!/usr/bin/env bash
set -euo pipefail

# Bootstrap an Azure Ubuntu connector VM with cloudflared using Managed Identity
# to retrieve the tunnel token from Azure Key Vault.
#
# Usage:
#   KEY_VAULT_NAME="ztna-dev-kv" ./scripts/bootstrap-vm.sh

KEY_VAULT_NAME="${KEY_VAULT_NAME:?KEY_VAULT_NAME must be set}"
SECRET_NAME="${SECRET_NAME:-cloudflare-tunnel-token}"
SERVICE_UNIT_SRC="${SERVICE_UNIT_SRC:-/opt/ztna/cloudflared.service}"

log() {
  printf '[bootstrap-vm] %s\n' "$*" >&2
}

if [[ "${EUID}" -ne 0 ]]; then
  log "ERROR: Run as root (or via sudo)."
  exit 1
fi

log "Installing dependencies and cloudflared APT repository..."
apt-get update -qq
apt-get install -y -qq curl gnupg lsb-release jq

install -d -m 0755 /usr/share/keyrings /etc/cloudflared /var/log/cloudflared

curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg \
  | tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null

CODENAME="$(lsb_release -cs)"
printf 'deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared %s main\n' "${CODENAME}" \
  > /etc/apt/sources.list.d/cloudflared.list

apt-get update -qq
apt-get install -y -qq cloudflared

if ! command -v az >/dev/null 2>&1; then
  log "Installing Azure CLI for Managed Identity secret retrieval..."
  curl -sL https://aka.ms/InstallAzureCLIDeb | bash
fi

log "Authenticating with VM System-Assigned Managed Identity..."
az login --identity --output none

log "Fetching tunnel token from Key Vault '${KEY_VAULT_NAME}'..."
TUNNEL_TOKEN="$(az keyvault secret show \
  --vault-name "${KEY_VAULT_NAME}" \
  --name "${SECRET_NAME}" \
  --query value -o tsv)"

if [[ -z "${TUNNEL_TOKEN}" ]]; then
  log "ERROR: Retrieved empty tunnel token from Key Vault."
  exit 1
fi

umask 0177
cat > /etc/cloudflared/env <<EOF
CLOUDFLARE_TUNNEL_TOKEN=${TUNNEL_TOKEN}
CLOUDFLARED_METRICS=127.0.0.1:2000
EOF
chmod 0600 /etc/cloudflared/env

if [[ -f "${SERVICE_UNIT_SRC}" ]]; then
  cp "${SERVICE_UNIT_SRC}" /etc/systemd/system/cloudflared.service
fi

systemctl daemon-reload
systemctl enable --now cloudflared
systemctl is-active --quiet cloudflared

log "cloudflared connector is active and connected."
