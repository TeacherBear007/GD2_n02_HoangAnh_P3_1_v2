# WatchStore – triển khai lên server mới (Bài 1, n=02)

| Mục | Giá trị |
|---|---|
| Học viên / mã n | Hoàng Anh / n02 |
| Compose project | `ai5gd2n02` |
| Host port được giao | `18082` (chỉ bind `127.0.0.1`) |
| Thư mục trên server | `/srv/ai5_gd2/n02_hoanganh` |
| Server | `14.225.37.209` |
| Domain | `hoanganhproj2.hoanganhplus01.io.vn` |

## Kiến trúc

```
Trình duyệt ──HTTPS──> [Cloudflare] ──> Nginx HOST :443 (TLS, cert Let's Encrypt qua certbot --nginx)
                                              │ proxy_pass 127.0.0.1:18082
                                              ▼
                      ┌─────────────── Docker Compose (ai5gd2n02) ───────────────┐
                      │ nginx (container): file tĩnh React + proxy /api,/uploads │
                      │        │                                                 │
                      │        ▼                                                 │
                      │ backend (Express :5000)  ──(tên service "mongo")──>      │
                      │                                       mongo (named volume)│
                      └───────────────────────────────────────────────────────────┘
```
Chỉ có **một** cổng publish ra host: `127.0.0.1:18082` của service `nginx`. Backend và Mongo không publish cổng.

## Cấu trúc thư mục

```
compose.yaml                 # nginx + backend + mongo, project ai5gd2n02
.env.example                 # mẫu biến môi trường (KHÔNG chứa secret thật)
backend/                     # Express API (+ /api/health, /api/db-check)
frontend/                    # React (Vite) + nginx.conf (reverse proxy)
deploy/nginx/                # cấu hình Nginx NGOÀI host (bootstrap HTTP + HTTPS đầy đủ)
deploy/scripts/              # setup-server.sh, nginx-ssl.sh, check-port.sh, deploy.sh, verify-persistence.sh
.github/workflows/ci-cd.yml  # build/test -> deploy (SSH) -> verify -> rollback
docs/BAO_CAO.md              # báo cáo ngắn: đã sửa gì – vì sao – kiểm chứng thế nào
AI_USAGE.md                  # khai báo dùng AI
evidence/                    # ảnh minh chứng 01..04
```

## Triển khai (làm lần lượt)

### Bước 0 – DNS
Tạo bản ghi `A`: `hoanganhproj2` → `14.225.37.209` trên Cloudflare. Nếu bật mây cam (proxied), sau khi có chứng chỉ hãy đặt **SSL/TLS → Full (strict)** (nếu để *Flexible* sẽ bị lặp redirect).

### Bước 1 – Tạo SSH key cho GitHub Actions (trên máy bạn)
```bash
ssh-keygen -t ed25519 -f gha_deploy -C "github-actions" -N ""
ssh-copy-id -i gha_deploy.pub USER@14.225.37.209      # USER = tài khoản SSH trên server
```

### Bước 2 – Cài đặt server (chạy 1 lần)
```bash
scp -r deploy USER@14.225.37.209:~/
ssh USER@14.225.37.209
sudo EMAIL=email_cua_ban@gmail.com bash ~/deploy/scripts/setup-server.sh
```
Script sẽ: kiểm tra port 18082 (`check-port.sh`) → cài nginx, certbot + plugin nginx, docker → tạo thư mục + `.env` (mật khẩu sinh ngẫu nhiên, có `CERTBOT_EMAIL`) → `nginx-ssl.sh` (Nginx HTTP → `certbot --nginx`, không dùng `certonly` → ghi cấu hình HTTPS đầy đủ) → `certbot renew --dry-run`. Sau đó đăng xuất rồi đăng nhập lại để nhóm `docker` có hiệu lực.

### Bước 3 – Tạo GitHub Secrets
Repo → Settings → Secrets and variables → Actions → *New repository secret*:

| Secret | Giá trị |
|---|---|
| `SERVER_HOST` | `14.225.37.209` |
| `SERVER_USER` | tài khoản SSH ở Bước 1 |
| `SSH_PRIVATE_KEY` | toàn bộ nội dung file `gha_deploy` (gồm dòng BEGIN/END) |

Các secret của ứng dụng (Mongo, JWT, VNPAY, Google) nằm trong `/srv/ai5_gd2/n02_hoanganh/.env` **trên server**, không đưa lên GitHub. Nếu dùng VNPAY / Google đăng nhập, điền thêm `VNP_TMN_CODE`, `VNP_HASH_SECRET`, `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` vào file đó, rồi thêm callback `https://hoanganhproj2.hoanganhplus01.io.vn/api/users/auth/google/callback` ở Google Console.

### Bước 4 – Push lên `main`
Workflow tự chạy: `build-test` (compose config, build, chạy stack, curl health + db-check) → `deploy` (rsync → `nginx-ssl.sh` cấu hình Nginx host + SSL/TLS → `deploy.sh`: kiểm tra cổng 18082 → build → verify → rollback nếu lỗi).

`SERVER_USER` phải là `root` hoặc user có `sudo` không hỏi mật khẩu (`NOPASSWD`), vì bước Nginx/certbot cần quyền root.

## Kiểm tra cổng 18082 (không đoán)
```bash
bash deploy/scripts/check-port.sh 18082      # script gộp các kiểm tra dưới đây
ss -ltnp | grep 18082                        # có tiến trình nào đang nghe không
docker ps -a --filter publish=18082          # container nào đã khai báo cổng này
grep -rn 18082 /srv /etc/nginx 2>/dev/null   # file cấu hình nào nhắc tới cổng
```
Cổng đang bị người khác dùng thì `setup-server.sh` và `deploy.sh` dừng ngay, chưa đổi gì trên server. Khi đó hỏi giám thị cổng khác, không tự đổi hay dừng container của người khác.

## Lệnh kiểm chứng (chụp ảnh minh chứng)

| Ảnh | Lệnh (trên server, trong `/srv/ai5_gd2/n02_hoanganh`) |
|---|---|
| `01-server.png` | `pwd; ls; bash deploy/scripts/check-port.sh 18082; docker compose ps` |
| `02-health.png` | `curl -i http://127.0.0.1:18082/api/health` và `curl -i https://hoanganhproj2.hoanganhplus01.io.vn/api/health` |
| `03-db.png` | `curl -s http://127.0.0.1:18082/api/db-check` rồi `bash deploy/scripts/verify-persistence.sh` |
| `04-ci.png` | Trang GitHub Actions: run xanh của `CI-CD watchstore` |

Ảnh phải hiện mã n (ví dụ đường dẫn `n02_hoanganh` hoặc project `ai5gd2n02`), lệnh và kết quả. **Không** chụp nội dung `.env` hay secret.

## Lưu ý
- Mongo 5+ cần CPU có AVX. Nếu container `mongo` thoát với lỗi `Illegal instruction`, đổi `image: mongo:7` thành `mongo:4.4` trong `compose.yaml`.
- `MONGO_PASSWORD` chỉ có tác dụng ở lần khởi tạo volume đầu tiên; đổi sau đó phải đổi trong Mongo hoặc xóa volume (mất dữ liệu).
- Dữ liệu mẫu (`backend/data`, đang bị `.gitignore`) không có trên GitHub nên không tự nạp. Nếu cần, copy thư mục `backend/data` lên server rồi chạy `docker compose exec backend node seeder.js`. Seeder **xóa** dữ liệu cũ và tạo admin mặc định, nên chỉ chạy khi DB còn trống và đổi mật khẩu admin ngay sau đó.
- Tên miền khác: sửa `server_name`, đường dẫn chứng chỉ trong `deploy/nginx/*.conf`, `DOMAIN` trong `.env` và workflow.
