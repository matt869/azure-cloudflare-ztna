#!/usr/bin/env bash
set -euo pipefail

# Validate Zero Trust Access enforcement against deployed endpoints.
#
# Usage:
#   PORTAL_URL="https://dev-app.example.com" \
#   API_URL="https://dev-api.example.com/healthz" \
#   CF_ACCESS_CLIENT_ID="..." \
#   CF_ACCESS_CLIENT_SECRET="..." \
#   ./scripts/validate-access.sh

PORTAL_URL="${PORTAL_URL:?PORTAL_URL is required}"
API_URL="${API_URL:?API_URL is required}"
CF_ACCESS_CLIENT_ID="${CF_ACCESS_CLIENT_ID:-}"
CF_ACCESS_CLIENT_SECRET="${CF_ACCESS_CLIENT_SECRET:-}"

pass() { printf '[PASS] %s\n' "$*"; }
fail() { printf '[FAIL] %s\n' "$*" >&2; exit 1; }

# 1. Unauthenticated request to portal MUST be challenged (302 to Cloudflare Access or 403)
PORTAL_CODE="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 "${PORTAL_URL}")"
if [[ "${PORTAL_CODE}" == "302" || "${PORTAL_CODE}" == "403" ]]; then
  pass "Unauthenticated portal request blocked/redirected with HTTP ${PORTAL_CODE}"
else
  fail "Expected 302 or 403 for unauthenticated portal request, got HTTP ${PORTAL_CODE}"
fi

# 2. Unauthenticated request to internal API MUST be blocked/redirected
API_UNAUTH_CODE="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 "${API_URL}")"
if [[ "${API_UNAUTH_CODE}" == "302" || "${API_UNAUTH_CODE}" == "403" ]]; then
  pass "Unauthenticated API request blocked/redirected with HTTP ${API_UNAUTH_CODE}"
else
  fail "Expected 302 or 403 for unauthenticated API request, got HTTP ${API_UNAUTH_CODE}"
fi

# 3. Service-token authenticated request to API /healthz MUST return 200
if [[ -n "${CF_ACCESS_CLIENT_ID}" && -n "${CF_ACCESS_CLIENT_SECRET}" ]]; then
  API_AUTH_CODE="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 \
    -H "CF-Access-Client-Id: ${CF_ACCESS_CLIENT_ID}" \
    -H "CF-Access-Client-Secret: ${CF_ACCESS_CLIENT_SECRET}" \
    "${API_URL}")"
  if [[ "${API_AUTH_CODE}" == "200" ]]; then
    pass "Service-token authenticated API /healthz returned HTTP 200"
  else
    fail "Expected HTTP 200 with valid service token, got HTTP ${API_AUTH_CODE}"
  fi
else
  printf '[SKIP] CF_ACCESS_CLIENT_ID/SECRET not set; skipping service-token check.\n'
fi
