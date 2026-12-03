#!/usr/bin/env bash
set -euo pipefail

# Safely destroy a Terraform environment with production safeguards.
#
# Usage:
#   ./scripts/destroy-safe.sh dev
#   CONFIRM_PROD_DESTROY=yes ./scripts/destroy-safe.sh prod

ENV="${1:-}"
if [[ -z "${ENV}" ]] || [[ ! "${ENV}" =~ ^(dev|staging|prod)$ ]]; then
  echo "Usage: $0 <dev|staging|prod>" >&2
  exit 1
fi

ENV_DIR="environments/${ENV}"
if [[ ! -d "${ENV_DIR}" ]]; then
  echo "ERROR: Environment directory '${ENV_DIR}' not found." >&2
  exit 1
fi

if [[ "${ENV}" == "prod" && "${CONFIRM_PROD_DESTROY:-}" != "yes" ]]; then
  echo "ABORTED: Refusing to destroy 'prod' without CONFIRM_PROD_DESTROY=yes." >&2
  exit 1
fi

echo "[destroy-safe] Initializing ${ENV_DIR}..."
terraform -chdir="${ENV_DIR}" init -input=false

echo "[destroy-safe] Generating destroy plan for ${ENV}..."
terraform -chdir="${ENV_DIR}" plan -destroy -var-file=terraform.tfvars -out=destroy.tfplan

read -r -p "Type '${ENV}' to confirm destruction of all resources in ${ENV}: " ACK
if [[ "${ACK}" != "${ENV}" ]]; then
  rm -f "${ENV_DIR}/destroy.tfplan"
  echo "Confirmation mismatch. Aborted." >&2
  exit 1
fi

terraform -chdir="${ENV_DIR}" apply -input=false destroy.tfplan
rm -f "${ENV_DIR}/destroy.tfplan"
echo "[destroy-safe] Environment '${ENV}' destroyed cleanly."
