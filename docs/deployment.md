# Deployment runbook (Ubuntu 22.04/24.04 server)

## 1. Server setup
```bash
sudo apt update && sudo apt install -y docker.io docker-compose-v2 nginx certbot python3-certbot-nginx ufw
sudo ufw allow OpenSSH && sudo ufw allow 'Nginx Full' && sudo ufw enable
sudo usermod -aG docker $USER   # then log out and back in
```

## 2. Application
```bash
git clone https://github.com/<you>/hew-companion.git /opt/hew-companion
cd /opt/hew-companion && cp .env.example .env && nano .env   # set strong POSTGRES_PASSWORD and ADMIN_TOKEN
docker compose up -d --build
curl -fs localhost:8000/health
```

## 3. TLS reverse proxy (nginx)
```nginx
server {
    server_name api.example.org;
    client_max_body_size 5m;
    location / {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_read_timeout 60s;
    }
}
```
```bash
sudo certbot --nginx -d api.example.org
```
Then bind the API to localhost only by setting `ports: ["127.0.0.1:8000:8000"]` in `docker-compose.yml`.

## 4. Backups (daily, 14 days kept)
```bash
# /etc/cron.d/hew-backup
0 2 * * * root docker compose -f /opt/hew-companion/docker-compose.yml exec -T db pg_dump -U hew hew | gzip > /var/backups/hew-$(date +\%F).sql.gz && find /var/backups -name 'hew-*.sql.gz' -mtime +14 -delete
```
Test a restore every month: `gunzip -c file.sql.gz | docker compose exec -T db psql -U hew hew`.

## 5. Updates
```bash
cd /opt/hew-companion && git pull && docker compose up -d --build && docker image prune -f
```

## 6. Monitoring
- An uptime check on `https://api.example.org/health` every 5 minutes.
- `docker compose logs --since 1h api` for errors. The container has a Docker HEALTHCHECK.
- Disk usage alert at 80% (`df -h`), since backups and Postgres grow over time.

## 7. DHIS2 go-live checklist
1. Map each classification to real HMIS data element UIDs in `app/dhis2.py` (`DATA_ELEMENTS`), and each HEW to their health post's org unit UID.
2. Run `POST /admin/dhis2/export?period=YYYYMM&preview_only=true` and review the payload with the HMIS focal person.
3. Run with `dry_run=true` against the target instance and fix any import conflicts it reports.
4. Only then run with `dry_run=false`. Schedule it monthly after the reporting deadline.
