# Operations Runbook

## Verifying Connector & Tunnel Health

1. **Cloudflare Zero Trust Dashboard**: Navigate to **Networks -> Tunnels** and confirm `<project>-<env>-tunnel` status is `HEALTHY` with expected active connector replicas (`1` in `dev`, `2` in `staging`, `3` in `prod`).
2. **Azure VM Connector Check (via Azure Run Command, no SSH needed)**:
   ```bash
   az vm run-command invoke \
     --resource-group rg-ztna-prod \
     --name vm-cfd-ztna-prod-1 \
     --command-id RunShellScript \
     --scripts "systemctl status cloudflared --no-pager && curl -sf http://127.0.0.1:2000/ready"
   ```
3. **End-to-End Access Verification**:
   ```bash
   PORTAL_URL="https://prod-app.example.com" \
   API_URL="https://prod-api.example.com/healthz" \
   CF_ACCESS_CLIENT_ID="$CF_CLIENT_ID" \
   CF_ACCESS_CLIENT_SECRET="$CF_CLIENT_SECRET" \
   ./tests/integration/access_test.sh
   ```

## Rotating Tunnel Secrets

Run the zero-downtime rotation script to regenerate the tunnel secret in Cloudflare, update Azure Key Vault, and restart `cloudflared` on all connector VMs:

```bash
export CLOUDFLARE_API_TOKEN="..."
export CLOUDFLARE_ACCOUNT_ID="..."
export TUNNEL_ID="..."
export KEY_VAULT_NAME="ztna-prod-kv"
export RESOURCE_GROUP_NAME="rg-ztna-prod"

./scripts/rotate-tunnel-secret.sh
```

## Updating Access or Gateway Policies

1. Edit the appropriate YAML file in `policies/access/` or `policies/gateway/`.
2. Run `make lint` and `make validate`.
3. Open a pull request so `.github/workflows/terraform-plan.yml` posts the exact policy diff before applying.

## Emergency Revocation / Incident Response

- **Revoke Active User Sessions**: In Cloudflare Zero Trust -> **Access -> Applications**, select the affected app and click **Revoke active tokens**, or remove the user/domain from `policies/access/*.yaml` and run `terraform apply`.
- **Isolate Origin Immediately**: Set `enabled = false` or remove ingress rules in `modules/cloudflare-zero-trust/tunnel.tf` and apply, or stop `cloudflared` on connector VMs via Azure Run Command.

## Safe Environment Teardown

Never run `terraform destroy` directly against `prod` without safeguards. Use:

```bash
./scripts/destroy-safe.sh dev
```

For `prod`, `CONFIRM_PROD_DESTROY=yes` must be explicitly exported alongside interactive confirmation.
