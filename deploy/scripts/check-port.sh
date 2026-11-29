#!/usr/bin/env bash
# Kiểm tra cổng host trước khi dùng.
#   exit 0: cổng trống HOẶC đang do chính stack ai5gd2n02 giữ (redeploy)
#   exit 1: người/dự án khác đang dùng -> KHÔNG deploy, không đụng vào gì
#   Dùng: check-port.sh <cổng host> <service compose> <cổng trong container>
#   Ví dụ: check-port.sh 18082 frontend 80 | check-port.sh 18088 backend 5000
PORT="${1:-18082}"
SERVICE="${2:-frontend}"
CPORT="${3:-80}"
PROJECT=ai5gd2n02

echo "== Kiểm tra cổng $PORT =="

# 1) Có tiến trình nào đang nghe cổng này không (kể cả 127.0.0.1 hay 0.0.0.0)
if ss -ltnH "sport = :$PORT" | grep -q .; then
  # 2) Nếu có: có phải service của project này đang publish không
  cid="$(docker ps -q \
    --filter "label=com.docker.compose.project=$PROJECT" \
    --filter "label=com.docker.compose.service=$SERVICE" 2>/dev/null || true)"
  if [ -n "$cid" ] && docker port "$cid" "$CPORT/tcp" 2>/dev/null | grep -q ":$PORT\$"; then
    echo "OK: cổng $PORT đang do stack $PROJECT giữ (redeploy)."
    exit 0
  fi
  echo "!! Cổng $PORT ĐANG BỊ DÙNG bởi người khác:"
  ss -ltnpH "sport = :$PORT" || true
  docker ps --filter "publish=$PORT" --format '   container: {{.Names}} | image: {{.Image}} | {{.Ports}}' 2>/dev/null || true
  exit 1
fi

# 3) Cổng chưa nghe, nhưng container (đang chạy hoặc đã dừng) của project khác có thể đã khai báo cổng này
other="$(docker ps -a --filter "publish=$PORT" --format '{{.Names}} ({{.Label "com.docker.compose.project"}})' 2>/dev/null \
  | grep -v "($PROJECT)" || true)"
if [ -n "$other" ]; then
  echo "!! Cổng $PORT đang trống nhưng container khác đã khai báo dùng:"
  # shellcheck disable=SC2001
  echo "$other" | sed 's/^/   /'
  exit 1
fi

# 4) Chỉ cảnh báo: file compose/nginx của người khác có nhắc tới cổng này
hits="$(grep -rIl --include='*.yml' --include='*.yaml' --include='*.conf' -e ":$PORT" /srv /etc/nginx/sites-enabled 2>/dev/null \
  | grep -v -e 'n02_hoanganh' -e 'hoanganhproj2' || true)"
if [ -n "$hits" ]; then
  echo "Cảnh báo: các file sau có nhắc tới :$PORT (kiểm tra xem có phải của bạn không):"
  # shellcheck disable=SC2001
  echo "$hits" | sed 's/^/   /'
fi

echo "OK: cổng $PORT còn trống."
exit 0
