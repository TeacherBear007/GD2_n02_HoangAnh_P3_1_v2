#!/usr/bin/env bash
# Chạy TRÊN SERVER, tại thư mục dự án (workflow CD gọi qua SSH):
#   bash deploy/scripts/deploy.sh
# Luồng: gắn tag :previous cho image đang chạy -> build + up -> verify -> lỗi thì rollback
set -euo pipefail
cd "$(dirname "$0")/../.."

PORT_FE=18082
PORT_BE=18088
IMAGES=(watchstore-api watchstore-web)

[ -f .env ] || { echo "Thiếu .env (chạy setup-server.sh trước)"; exit 1; }

# Cổng đang bị người khác dùng thì dừng NGAY, chưa thay đổi gì trên server
{ bash deploy/scripts/check-port.sh "$PORT_FE" frontend 80 \
  && bash deploy/scripts/check-port.sh "$PORT_BE" backend 5000; } \
  || { echo "Hủy deploy để không ảnh hưởng tài nguyên khác."; exit 1; }

verify() {
  for _ in $(seq 1 30); do
    if curl -fsS "http://127.0.0.1:$PORT_BE/api/health"   >/dev/null 2>&1 \
    && curl -fsS "http://127.0.0.1:$PORT_BE/api/db-check" >/dev/null 2>&1 \
    && curl -fsS "http://127.0.0.1:$PORT_FE/"             >/dev/null 2>&1; then
      return 0
    fi
    sleep 2
  done
  return 1
}

echo "== Lưu bản đang chạy làm :previous (để rollback) =="
for img in "${IMAGES[@]}"; do
  if docker image inspect "$img:latest" >/dev/null 2>&1; then
    docker tag "$img:latest" "$img:previous"
  fi
done

echo "== Build + khởi động bản mới =="
docker compose up -d --build --remove-orphans

echo "== Verify: backend /api/health, /api/db-check, frontend / =="
if verify; then
  echo "DEPLOY OK"
  curl -sS "http://127.0.0.1:$PORT_BE/api/health"; echo
  curl -sS "http://127.0.0.1:$PORT_BE/api/db-check"; echo
  docker image prune -f >/dev/null
  docker compose ps
  exit 0
fi

echo "!! VERIFY THẤT BẠI -> ROLLBACK về bản trước"
docker compose logs --tail=40 backend frontend || true
if docker image inspect watchstore-api:previous >/dev/null 2>&1 \
&& docker image inspect watchstore-web:previous >/dev/null 2>&1; then
  for img in "${IMAGES[@]}"; do docker tag "$img:previous" "$img:latest"; done
  docker compose up -d --no-build --force-recreate backend frontend
  if verify; then echo "Đã rollback, hệ thống chạy lại bản cũ."; else echo "Rollback xong nhưng verify vẫn lỗi - cần kiểm tra tay."; fi
else
  echo "Không có bản :previous (lần deploy đầu tiên) - không thể rollback."
fi
exit 1
