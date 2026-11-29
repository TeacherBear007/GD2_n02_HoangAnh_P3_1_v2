# Báo cáo ngắn – Bài 1 (n02, Hoàng Anh)

## 1. Đã sửa gì – vì sao

| Hạng mục | Đã làm | Vì sao |
|---|---|---|
| `compose.yaml` (mới) | Project `ai5gd2n02`; 3 service `nginx`, `backend`, `mongo`; không đặt `container_name`; chỉ publish `127.0.0.1:18082:80`; Mongo và backend không publish cổng; named volume `mongo_data`, `uploads_data`; healthcheck + `depends_on: service_healthy` | Đúng quy ước server chung, không chiếm cổng công khai, không đụng tài nguyên người khác |
| Kết nối DB | `MONGO_URI` dùng tên service `mongo`, có user/password | Đúng yêu cầu "kết nối bằng service name", DB không bị public |
| `backend/server.js` | Thêm `/api/health` (200) và `/api/db-check` (ping Mongo thật, 503 nếu lỗi); CORS đọc từ env; `trust proxy = 2` | Có endpoint kiểm tra; phía trước backend có 2 lớp proxy |
| `paymentController.js` | Bỏ `localhost:5173` cứng, dùng `FRONTEND_URL` | Nếu không sửa, thanh toán VNPAY xong sẽ chuyển về localhost |
| `backend/Dockerfile` | Node 20, `npm ci --omit=dev`, chạy user `node`, `.dockerignore` loại `.env` | Image nhẹ, không nhúng secret, không chạy root |
| `frontend/nginx.conf` | Thêm proxy `/api/`, `/uploads/`; `resolver 127.0.0.11` + biến trong `proxy_pass`; giữ `X-Forwarded-Proto` | Trước đây chỉ phục vụ file tĩnh. Resolve lại tên `backend` giúp recreate app không bị 502 do nhớ IP cũ |
| Nginx host (`deploy/nginx`) | Kết thúc TLS 1.2/1.3, cipher ECDHE+AEAD, HSTS, header bảo mật, redirect 80→443; chứng chỉ lấy bằng `certbot --nginx` | Yêu cầu SSL/TLS cấu hình đầy đủ, không chỉ chạy certbot |
| `check-port.sh`, `setup-server.sh`, `nginx-ssl.sh` | Kiểm tra cổng 18082 thật (ss, docker, file cấu hình) trước khi dùng; cài gói, sinh `.env` ngẫu nhiên, Nginx + certbot, gia hạn tự động | Lưu vết cách dựng server để người sau tiếp quản |
| `ci-cd.yml` | Trigger push/PR/tay; `needs`; secrets; `concurrency`; bước Nginx + SSL/TLS; verify + rollback (qua `deploy.sh`) | Yêu cầu mục D |

## 2. Đã kiểm chứng thế nào

**Đã kiểm tra tĩnh trước khi nộp (môi trường soạn thảo, chưa có Docker):** build frontend (`npm ci` + `vite build`) thành công; `node --check` và import thư viện backend ổn; `shellcheck` 0 cảnh báo; `actionlint` 0 lỗi; `nginx -t` đạt cho cả 2 file Nginx host; chạy thử Nginx host với chứng chỉ tự ký: TLS 1.2/1.3 hoạt động, HTTP/2, redirect 301, header bảo mật có mặt.

**Chưa chạy trên server thật – bạn cần chạy và dán kết quả vào đây:**

```text
# bash deploy/scripts/check-port.sh 18082
(dán kết quả)

# docker compose ps
(dán kết quả)

# curl -i http://127.0.0.1:18082/api/health
(dán kết quả)

# curl -s http://127.0.0.1:18082/api/db-check
(dán kết quả, host phải là "mongo")

# bash deploy/scripts/verify-persistence.sh
(dán kết quả: dữ liệu còn sau khi recreate backend)

# curl -I https://hoanganhproj2.hoanganhplus01.io.vn
(dán kết quả)
```
