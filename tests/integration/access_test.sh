#!/usr/bin/env bash
set -euo pipefail

# Integration tests for a live deployed Azure + Cloudflare ZTNA environment.
#
# Required env vars:
#   PORTAL_URL (e.g. https://dev-app.example.com)
#   API_URL    (e.g. https://dev-api.example.com/healthz)
#
# Optional env vars:
#   CF_ACCESS_CLIENT_ID
#   CF_ACCESS_CLIENT_SECRET
#   RESOURCE_GROUP_NAME
#   ORIGIN_VM_NAME

PORTAL_URL="${PORTAL_URL:?PORTAL_URL is required}"
API_URL="${API_URL:?API_URL is required}"
CF_ACCESS_CLIENT_ID="${CF_ACCESS_CLIENT_ID:-}"
CF_ACCESS_CLIENT_SECRET="${CF_ACCESS_CLIENT_SECRET:-}"
RESOURCE_GROUP_NAME="${RESOURCE_GROUP_NAME:-}"
ORIGIN_VM_NAME="${ORIGIN_VM_NAME:-}"

failures=0

assert_eq() {
  local actual="$1"
  local expected="$2"
  local label="$3"
  if [[ "${actual}" == "${expected}" ]]; then
    printf '[PASS] %s (%s)\n' "${label}" "${actual}"
  else
    printf '[FAIL] %s: expected=%s actual=%s\n' "${label}" "${expected}" "${actual}" >&2
    failures=$((failures + 1))
  fi
}

assert_in() {
  local actual="$1"
  local allowed_regex="$2"
  local label="$3"
  if [[ "${actual}" =~ ${allowed_regex} ]]; then
    printf '[PASS] %s (%s)\n' "${label}" "${actual}"
  else
    printf '[FAIL] %s: actual=%s did not match %s\n' "${label}" "${actual}" "${allowed_regex}" >&2
    failures=$((failures + 1))
  fi
}

# Test 1: Unauthenticated portal access must redirect to Access login or deny
portal_status="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 "${PORTAL_URL}")"
assert_in "${portal_status}" '^(302|403)$' "Unauthenticated portal access blocked"

# Test 2: Unauthenticated API access must redirect or deny
api_unauth_status="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 "${API_URL}")"
assert_in "${api_unauth_status}" '^(302|403)$' "Unauthenticated API access blocked"

# Test 3: Forged service token must be rejected
api_bad_token_status="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 \
  -H "CF-Access-Client-Id: invalid-client-id" \
  -H "CF-Access-Client-Secret: invalid-client-secret" \
  "${API_URL}")"
assert_in "${api_bad_token_status}" '^(302|403)$' "Forged service token rejected"

# Test 4: Valid service token accesses /healthz cleanly
if [[ -n "${CF_ACCESS_CLIENT_ID}" && -n "${CF_ACCESS_CLIENT_SECRET}" ]]; then
  body_file="$(mktemp)"
  trap 'rm -f "${body_file}"' EXIT

  api_auth_status="$(curl -sS -o "${body_file}" -w '%{http_code}' --max-time 10 \
    -H "CF-Access-Client-Id: ${CF_ACCESS_CLIENT_ID}" \
    -H "CF-Access-Client-Secret: ${CF_ACCESS_CLIENT_SECRET}" \
    "${API_URL}")"
  assert_eq "${api_auth_status}" "200" "Service-token authenticated /healthz returns 200"

  if grep -q '"status":"ok"' "${body_file}"; then
    printf '[PASS] Origin health payload verified\n'
  else
    printf '[FAIL] Origin health payload missing status=ok: %s\n' "$(cat "${body_file}")" >&2
    failures=$((failures + 1))
  fi
else
  printf '[SKIP] CF_ACCESS_CLIENT_ID/SECRET unset; skipping authenticated /healthz probe\n'
fi

# Test 5: Verify Azure origin VM has no public IP attached
if [[ -n "${RESOURCE_GROUP_NAME}" && -n "${ORIGIN_VM_NAME}" ]] && command -v az >/dev/null 2>&1; then
  pub_ip="$(az vm list-ip-addresses \
    --resource-group "${RESOURCE_GROUP_NAME}" \
    --name "${ORIGIN_VM_NAME}" \
    --query '[0].virtualMachine.network.publicIpAddresses[0].ipAddress' -o tsv)"
  assert_eq "${pub_ip}" "" "Azure origin VM has zero public IP addresses"
else
  printf '[SKIP] Azure CLI or VM coordinates unset; skipping Azure public IP check\n'
fi

if [[ "${failures}" -gt 0 ]]; then
  printf '\nIntegration suite failed with %d error(s).\n' "${failures}" >&2
  exit 1
fi

printf '\nAll integration checks passed.\n'
