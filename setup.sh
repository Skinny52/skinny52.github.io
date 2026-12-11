#!/usr/bin/env bash
# Story's Daily - VPS-Einrichtung (Ubuntu 24.04 LTS)
# Installiert Docker, n8n und Caddy (automatisches HTTPS ueber <IP>.sslip.io)
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then echo "Bitte als root ausfuehren"; exit 1; fi

IP=$(ip -4 route get 1.1.1.1 | awk '{for(i=1;i<=NF;i++) if($i=="src") print $(i+1)}')
DOMAIN="$(echo "$IP" | tr . -).sslip.io"
echo ">> Server-IP: $IP  ->  Adresse: https://$DOMAIN"

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y docker.io docker-compose-v2 ufw curl
systemctl enable --now docker

mkdir -p /opt/storys/n8n /opt/storys/files /opt/storys/caddy
chown -R 1000:1000 /opt/storys/n8n /opt/storys/files
echo "DOMAIN=$DOMAIN" > /opt/storys/.env

cat > /opt/storys/Caddyfile <<'EOF'
{$DOMAIN} {
  reverse_proxy n8n:5678
}
EOF

cat > /opt/storys/docker-compose.yml <<'EOF'
services:
  n8n:
    image: docker.n8n.io/n8nio/n8n:latest
    restart: unless-stopped
    environment:
      - N8N_HOST=${DOMAIN}
      - N8N_PROTOCOL=https
      - N8N_PORT=5678
      - WEBHOOK_URL=https://${DOMAIN}/
      - GENERIC_TIMEZONE=Europe/Berlin
      - TZ=Europe/Berlin
      - N8N_PAYLOAD_SIZE_MAX=64
      - N8N_RESTRICT_FILE_ACCESS_TO=/files
    volumes:
      - ./n8n:/home/node/.n8n
      - ./files:/files
  caddy:
    image: caddy:2
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    environment:
      - DOMAIN=${DOMAIN}
    volumes:
      - ./Caddyfile:/etc/caddy/Caddyfile
      - ./caddy:/data
EOF

ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

cd /opt/storys
docker compose up -d

echo
echo "============================================================"
echo " Fertig! n8n startet jetzt (1-2 Minuten)."
echo " Adresse:  https://$DOMAIN"
echo "============================================================"
