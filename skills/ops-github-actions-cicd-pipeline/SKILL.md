---
name: ops-github-actions-cicd-pipeline
description: >-
  Kích hoạt khi: Đội ngũ vẫn đang SSH vào VPS để git pull và build tay, dễ xảy ra lỗi quên bước hoặc sập server khi build. Thiết kế workflow GitHub Actions chuẩn mực cho quy trình CI (Lint, Typecheck, Unit Test, Security Scan, Build Docker Image đẩy lên GHCR) và CD (Triển khai tự động lên VPS qua SSH/Tailscale với Environment Approval và Rollback). Đầu ra: Tệp .github/workflows/ci.yml chạy tự động trên mọi PR (Lint + Test + Security Audit).
---

# Xây dựng đường ống CI/CD tự động kiểm thử và triển khai trên GitHub Actions

> **Nhóm chuyên môn:** Hạ tầng Cloud, VPS, DevOps & SecOps | **Repository:** `vbc-official/ops-github-actions-cicd-pipeline`

## 1. Khi nào kích hoạt
- Đội ngũ vẫn đang SSH vào VPS để git pull và build tay, dễ xảy ra lỗi quên bước hoặc sập server khi build.
- Cần tự động hóa kiểm tra chất lượng code (Test, Lint, Audit) trên mỗi Pull Request trước khi cho phép merge vào nhánh main.
- Muốn triển khai tự động lên Staging khi merge vào develop/main và yêu cầu phê duyệt thủ công trước khi đẩy lên Production.

## 2. Căn cứ pháp lý & Chuẩn nghiệp vụ
- GitHub Actions Security Hardening Guidelines (ghim SHA của action bên thứ 3, nguyên tắc Least Privilege cho GITHUB_TOKEN).
- Continuous Delivery Principles (Jez Humble): Build artifact một lần duy nhất (Build Once, Deploy Many).
- SLSA Framework (Supply-chain Levels for Software Artifacts) cơ bản cho quy trình build có thể kiểm chứng.

## 3. Dữ liệu đầu vào cần thu thập
| Thông tin cần có | Mô tả & Yêu cầu cụ thể |
| :--- | :--- |
| **Cấu trúc dự án & Lệnh kiểm thử** | Ngôn ngữ/Framework, các lệnh lint, typecheck, unit test và cách đóng gói (Docker hoặc Node build). |
| **Container Registry (nếu dùng Docker)** | GitHub Container Registry (ghcr.io) hoặc Docker Hub. |
| **Thông tin triển khai VPS** | Host/IP VPS (hoặc Tailscale node), user deploy, đường dẫn thư mục dự án và lệnh reload (docker compose up -d / pm2 reload). |
| **Chiến lược nhánh (Branching)** | Nhánh kích hoạt Staging và nhánh kích hoạt Production (kèm yêu cầu reviewer duyệt). |

## 4. Quy trình thực hiện từng bước
### Bước 1: Xây dựng CI Workflow kiểm tra Pull Request
  - Tạo .github/workflows/ci.yml chạy khi push/pull_request vào main: cài đặt phụ thuộc có cache (actions/setup-node với cache), chạy lint, typecheck và test.
  - Thêm bước quét lỗ hổng phụ thuộc (npm audit --audit-level=high hoặc Trivy) và giới hạn permissions: contents: read ở cấp workflow.

### Bước 2: Xây dựng luồng Build & Push Artifact (Docker/GHCR)
  - Trong .github/workflows/deploy.yml, build Docker image một lần với tag theo commit SHA (${{ github.sha }}) và đẩy lên ghcr.io bằng GITHUB_TOKEN (permissions: packages: write).
  - Sử dụng Buildx cache (type=gha) để rút ngắn thời gian build xuống còn vài chục giây.

### Bước 3: Thiết lập GitHub Environments và bảo vệ Secrets
  - Tạo hai Environments trên GitHub: staging và production; bật Required Reviewers cho production để bắt buộc có người duyệt trước khi chạy bước deploy thật.
  - Lưu SSH Private Key riêng chỉ dùng cho CI/CD (không dùng key cá nhân) và các biến môi trường vào Environment Secrets.

### Bước 4: Triển khai an toàn lên VPS không build trực tiếp trên server
  - Dùng SSH (hoặc kết nối qua Tailscale action nếu đóng cổng SSH công khai) để pull image theo tag commit SHA mới nhất và chạy docker compose up -d --remove-orphans.
  - Thực hiện bước Healthcheck ngay trong pipeline (gọi curl tới /healthz với retry); nếu lỗi thì tự động roll back về tag commit SHA trước đó.

### Bước 5: Gửi thông báo trạng thái Deploy và dọn dẹp rác
  - Gửi thông báo thành công/thất bại kèm tên người commit, phiên bản SHA và link log về Telegram/Slack/Zalo.
  - Thêm bước docker image prune -f định kỳ (giữ lại vài image gần nhất) để tránh đầy ổ cứng VPS.

## 5. Công thức & Quy tắc kiểm soát
- Nguyên tắc Build Once, Deploy Many: Không chạy npm run build hay docker build trực tiếp trên VPS Production (dễ làm treo CPU/RAM VPS); hãy build trên GitHub Runner và chỉ pull artifact về VPS.
- Ghim phiên bản các GitHub Action quan trọng (ví dụ actions/checkout@v4 hoặc theo commit SHA đầy đủ) và đặt permissions tối thiểu cho GITHUB_TOKEN.
- Luôn đặt concurrency group để hủy các lượt chạy CI cũ nếu vừa có commit mới đẩy lên cùng một PR.

## 6. Lỗi thường gặp & Checklist nghiệm thu
### Lỗi thực tế cần tránh
- [!] Chạy docker compose build trực tiếp trên VPS RAM 2GB-4GB khiến VPS treo cứng vì hết RAM trong lúc biên dịch TypeScript/Next.js.
- [!] Dùng tag :latest cho mọi lần deploy khiến không thể biết chính xác VPS đang chạy commit nào và khó rollback.
- [!] Cấp quyền write-all cho GITHUB_TOKEN hoặc dùng biến đầu vào từ PR fork không kiểm soát (Script Injection).

### Checklist đầu ra bắt buộc
- [ ] Tệp .github/workflows/ci.yml chạy tự động trên mọi PR (Lint + Test + Security Audit).
- [ ] Tệp .github/workflows/deploy.yml build image gắn tag SHA và đẩy lên Registry.
- [ ] Cấu hình GitHub Environment Production có Required Reviewers và Secrets tách biệt.
- [ ] Pipeline có bước kiểm tra Healthcheck sau deploy và thông báo kết quả về kênh chat.
