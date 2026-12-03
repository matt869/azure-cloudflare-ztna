# Local/reference cloudflared configuration template.
# When config_src = "cloudflare" (default in Terraform), ingress rules are
# managed remotely via cloudflare_zero_trust_tunnel_cloudflared_config.
# Use this template for local-managed tunnels or disaster recovery.

tunnel: ${TUNNEL_ID}
credentials-file: /etc/cloudflared/credentials/${TUNNEL_ID}.json
metrics: 127.0.0.1:2000
loglevel: info
protocol: quic

warp-routing:
  enabled: true

originRequest:
  connectTimeout: 30s
  tlsTimeout: 10s
  tcpKeepAlive: 30s
  keepAliveConnections: 100
  keepAliveTimeout: 90s
  noHappyEyeballs: false

ingress:
  - hostname: ${ENV}-app.${DOMAIN}
    service: http://${ORIGIN_PRIVATE_IP}:${ORIGIN_PORT}
  - hostname: ${ENV}-api.${DOMAIN}
    service: http://${ORIGIN_PRIVATE_IP}:${ORIGIN_PORT}
  - hostname: ${ENV}-ssh.${DOMAIN}
    service: ssh://${ORIGIN_PRIVATE_IP}:22
  - service: http_status:404
