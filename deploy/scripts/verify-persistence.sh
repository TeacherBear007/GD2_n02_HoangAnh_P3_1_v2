#!/usr/bin/env bash
# Minh chứng đọc/ghi DB và dữ liệu KHÔNG mất khi chỉ recreate app (không xóa volume).
# Chạy trên server, tại thư mục dự án: bash deploy/scripts/verify-persistence.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
PORT=18088
MARK="evidence-$(date +%s)"

# Mật khẩu lấy từ biến môi trường BÊN TRONG container mongo -> không lộ trong lệnh/ảnh chụp
mongo_js() {
  docker compose exec -T mongo sh -c \
    'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet'
}

echo "1) GHI một bản ghi minh chứng: $MARK"
mongo_js <<JS
db.getSiblingDB("watchstore").deploy_evidence.insertOne({ mark: "$MARK", at: new Date() })
JS

echo "2) Recreate CHỈ container backend (không đụng volume mongo_data)"
docker compose up -d --force-recreate --no-deps backend

echo "3) Chờ API sống lại"
for _ in $(seq 1 30); do
  curl -fsS "http://127.0.0.1:$PORT/api/db-check" >/dev/null 2>&1 && break
  sleep 2
done
curl -sS "http://127.0.0.1:$PORT/api/db-check"; echo

echo "4) ĐỌC lại bản ghi"
COUNT="$(mongo_js <<JS | tr -dc '0-9'
print(db.getSiblingDB("watchstore").deploy_evidence.countDocuments({ mark: "$MARK" }))
JS
)"
if [ "$COUNT" = "1" ]; then
  echo "KẾT QUẢ: dữ liệu '$MARK' vẫn còn sau khi recreate app -> named volume hoạt động."
else
  echo "KẾT QUẢ: KHÔNG tìm thấy dữ liệu (count='$COUNT') -> kiểm tra volume."
  exit 1
fi
