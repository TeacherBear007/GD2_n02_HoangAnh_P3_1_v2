#!/usr/bin/env bash
# Chạy MỘT LẦN trên server mới (quyền root):
#   sudo EMAIL=ban@example.com bash setup-server.sh
# Việc làm: kiểm tra port -> cài gói -> tạo thư mục + .env -> Nginx host + chứng chỉ (certbot --nginx) -> HTTPS đầy đủ
set -euo pipefail

DOMAIN="${DOMAIN:-hoanganhproj2.hoanganhplus01.io.vn}"
APP_DIR="${APP_DIR:-/srv/ai5_gd2/n02_hoanganh}"
EMAIL="${EMAIL:?Hãy chạy: sudo EMAIL=email_cua_ban bash setup-server.sh}"
DEPLOY_USER="${DEPLOY_USER:-${SUDO_USER:-root}}"
HERE="$(cd "$(dirname "$0")" && pwd)"

[ "$(id -u)" -eq 0 ] || { echo "Cần chạy bằng root (sudo)"; exit 1; }

echo "== 1. Kiểm tra port 18082 (frontend) và 18088 (backend) trước khi dùng =="
{ bash "$HERE/check-port.sh" 18082 frontend 80 && bash "$HERE/check-port.sh" 18088 backend 5000; } || { echo "Dừng: port đang có người dùng, hãy hỏi giám thị/đổi cổng."; exit 1; }

echo "== 2. Cài gói cần thiết =="
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y nginx certbot python3-certbot-nginx rsync curl ca-certificates
if ! command -v docker >/dev/null 2>&1; then
  curl -fsSL https://get.docker.com | sh
fi
usermod -aG docker "$DEPLOY_USER" || true

echo "== 3. Thư mục dự án =="
mkdir -p "$APP_DIR"
chown "$DEPLOY_USER":"$DEPLOY_USER" "$APP_DIR"

echo "== 4. Tạo .env trên server (secret sinh ngẫu nhiên, không có trong repo) =="
if [ ! -f "$APP_DIR/.env" ]; then
  cat > "$APP_DIR/.env" <<ENV
DOMAIN=$DOMAIN
MONGO_USER=watchstore
MONGO_PASSWORD=$(openssl rand -hex 16)
MONGO_DB=watchstore
JWT_SECRET=$(openssl rand -hex 32)
JWT_EXPIRES_IN=7d
CERTBOT_EMAIL=$EMAIL
VNP_TMN_CODE=
VNP_HASH_SECRET=
GOOGLE_CLIENT_ID=
GOOGLE_CLIENT_SECRET=
ENV
  chown "$DEPLOY_USER":"$DEPLOY_USER" "$APP_DIR/.env"
  chmod 600 "$APP_DIR/.env"
  echo "Đã tạo $APP_DIR/.env (điền thêm VNPAY/Google nếu cần)"
else
  echo ".env đã có, giữ nguyên."
fi

if command -v ufw >/dev/null 2>&1 && ufw status | grep -q "Status: active"; then
  ufw allow 80/tcp; ufw allow 443/tcp
fi

echo "== 5. Nginx host + SSL/TLS (certbot --nginx, cấu hình TLS đầy đủ) =="
DOMAIN="$DOMAIN" EMAIL="$EMAIL" bash "$HERE/nginx-ssl.sh"

echo "== 6. Kiểm tra gia hạn tự động (CHỈ chứng chỉ của dự án này, không đụng chứng chỉ của người khác) =="
# Server dùng chung: "certbot renew --dry-run" không kèm --cert-name sẽ thử gia hạn cả chứng chỉ của
# các dự án khác, một dự án khác lỗi là cả script bị đánh đỏ. Chỉ kiểm tra chứng chỉ của mình.
certbot renew --dry-run --cert-name "$DOMAIN" || echo "Cảnh báo: dry-run gia hạn của $DOMAIN báo lỗi, kiểm tra /var/log/letsencrypt/letsencrypt.log"
systemctl list-timers 2>/dev/null | grep -i certbot || true

echo
echo "XONG. Bước tiếp theo: thêm GitHub secrets rồi push lên main (xem README.md)."
