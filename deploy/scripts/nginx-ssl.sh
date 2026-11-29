#!/usr/bin/env bash
# Cấu hình Nginx HOST + SSL/TLS (chạy lại nhiều lần vẫn an toàn).
#  1) Chưa có site: cài file deploy/nginx/hoanganhproj2.conf (chỉ HTTP :80) -> nginx -t -> reload
#  2) Chưa có chứng chỉ: certbot --nginx tự xin chứng chỉ, tự sửa file site thêm khối 443 + redirect
#  3) Đã có chứng chỉ: KHÔNG ghi đè file site (tránh xóa phần certbot đã thêm); gia hạn do certbot.timer lo
# Cần root (hoặc sudo không hỏi mật khẩu). Email lấy từ biến EMAIL hoặc CERTBOT_EMAIL trong .env
set -euo pipefail
[ "$(id -u)" -eq 0 ] || exec sudo -n env EMAIL="${EMAIL:-}" DOMAIN="${DOMAIN:-}" bash "$(readlink -f "$0")" "$@"

DOMAIN="${DOMAIN:-hoanganhproj2.hoanganhplus01.io.vn}"
HERE="$(cd "$(dirname "$0")" && pwd)"
NGINX_SRC="$HERE/../nginx"
APP_DIR="$(cd "$HERE/../.." && pwd)"
SITE=/etc/nginx/sites-available/hoanganhproj2.conf
CERT="/etc/letsencrypt/live/$DOMAIN/fullchain.pem"

if [ ! -f "$CERT" ]; then
  EMAIL="${EMAIL:-}"
  if [ -z "$EMAIL" ] && [ -f "$APP_DIR/.env" ]; then
    EMAIL="$(grep -E '^CERTBOT_EMAIL=' "$APP_DIR/.env" | cut -d= -f2- || true)"
  fi
  [ -n "$EMAIL" ] || { echo "Chưa có chứng chỉ và thiếu email (EMAIL hoặc CERTBOT_EMAIL trong .env)"; exit 1; }

  echo "== Bước 1: cài site Nginx (HTTP) =="
  install -m 644 "$NGINX_SRC/hoanganhproj2.conf" "$SITE"
  ln -sf "$SITE" /etc/nginx/sites-enabled/hoanganhproj2.conf
  nginx -t
  systemctl enable --now nginx
  systemctl reload nginx

  echo "== Bước 2: certbot --nginx tự xin chứng chỉ + thêm HTTPS + redirect =="
  certbot --nginx -d "$DOMAIN" --non-interactive --agree-tos -m "$EMAIL" --no-eff-email --redirect
else
  echo "Đã có chứng chỉ cho $DOMAIN, giữ nguyên cấu hình certbot đã tạo."
fi

nginx -t
systemctl reload nginx
echo "Nginx host + SSL/TLS: OK"
