#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="440"
SKILL_SLUG="ops-github-actions-cicd-pipeline"
REPO_URL="https://github.com/vbc-official/ops-github-actions-cicd-pipeline.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Cấu trúc dự án & Lệnh kiểm thử" "Ngôn ngữ/Framework, các lệnh lint, typecheck, unit test và cách đóng gói (Docker hoặc Node build)."
  printf '  - %s: %s\n' "Container Registry (nếu dùng Docker)" "GitHub Container Registry (ghcr.io) hoặc Docker Hub."
  printf '  - %s: %s\n' "Thông tin triển khai VPS" "Host/IP VPS (hoặc Tailscale node), user deploy, đường dẫn thư mục dự án và lệnh reload (docker compose up -d / pm2 reload)."
  printf '  - %s: %s\n' "Chiến lược nhánh (Branching)" "Nhánh kích hoạt Staging và nhánh kích hoạt Production (kèm yêu cầu reviewer duyệt)."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Tệp .github/workflows/ci.yml chạy tự động trên mọi PR (Lint + Test + Security Audit)."
  printf '%s\n' "2. [ ] Tệp .github/workflows/deploy.yml build image gắn tag SHA và đẩy lên Registry."
  printf '%s\n' "3. [ ] Cấu hình GitHub Environment Production có Required Reviewers và Secrets tách biệt."
  printf '%s\n' "4. [ ] Pipeline có bước kiểm tra Healthcheck sau deploy và thông báo kết quả về kênh chat."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
