# Khai báo sử dụng AI

- Công cụ: Claude (Anthropic).
- AI đã soạn thảo: `compose.yaml`, Dockerfile, `frontend/nginx.conf`, cấu hình Nginx host, các script trong `deploy/scripts/`, workflow `ci-cd.yml`, `README.md`, `docs/BAO_CAO.md`, và hai chỗ sửa trong `backend` (endpoint health/db-check, bỏ URL localhost cứng).
- Phần tôi tự kiểm chứng (điền sau khi chạy thật):
  - [ ] `docker compose ps` cả 3 service healthy
  - [ ] `/api/health` trả 200, `/api/db-check` trả `host: mongo`
  - [ ] `verify-persistence.sh` báo dữ liệu còn sau khi recreate backend
  - [ ] HTTPS mở được, chứng chỉ hợp lệ, `certbot renew --dry-run` thành công
  - [ ] Workflow GitHub Actions chạy xanh
- Không có secret thật trong repo, ảnh hay file zip.
