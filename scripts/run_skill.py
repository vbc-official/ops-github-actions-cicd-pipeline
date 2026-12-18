#!/usr/bin/env python3
"""Python runner and input validator for ops-github-actions-cicd-pipeline."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
  "id": "440",
  "slug": "ops-github-actions-cicd-pipeline",
  "title": "Xây dựng đường ống CI/CD tự động kiểm thử và triển khai trên GitHub Actions",
  "description": "Thiết kế workflow GitHub Actions chuẩn mực cho quy trình CI (Lint, Typecheck, Unit Test, Security Scan, Build Docker Image đẩy lên GHCR) và CD (Triển khai tự động lên VPS qua SSH/Tailscale với Environment Approval và Rollback).",
  "category": "Hạ tầng Cloud, VPS, DevOps & SecOps",
  "language": "vi",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Cấu trúc dự án & Lệnh kiểm thử",
      "detail": "Ngôn ngữ/Framework, các lệnh lint, typecheck, unit test và cách đóng gói (Docker hoặc Node build)."
    },
    {
      "field": "Container Registry (nếu dùng Docker)",
      "detail": "GitHub Container Registry (ghcr.io) hoặc Docker Hub."
    },
    {
      "field": "Thông tin triển khai VPS",
      "detail": "Host/IP VPS (hoặc Tailscale node), user deploy, đường dẫn thư mục dự án và lệnh reload (docker compose up -d / pm2 reload)."
    },
    {
      "field": "Chiến lược nhánh (Branching)",
      "detail": "Nhánh kích hoạt Staging và nhánh kích hoạt Production (kèm yêu cầu reviewer duyệt)."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Xây dựng CI Workflow kiểm tra Pull Request",
      "actions": [
        "Tạo .github/workflows/ci.yml chạy khi push/pull_request vào main: cài đặt phụ thuộc có cache (actions/setup-node với cache), chạy lint, typecheck và test.",
        "Thêm bước quét lỗ hổng phụ thuộc (npm audit --audit-level=high hoặc Trivy) và giới hạn permissions: contents: read ở cấp workflow."
      ]
    },
    {
      "stepTitle": "Xây dựng luồng Build & Push Artifact (Docker/GHCR)",
      "actions": [
        "Trong .github/workflows/deploy.yml, build Docker image một lần với tag theo commit SHA (${{ github.sha }}) và đẩy lên ghcr.io bằng GITHUB_TOKEN (permissions: packages: write).",
        "Sử dụng Buildx cache (type=gha) để rút ngắn thời gian build xuống còn vài chục giây."
      ]
    },
    {
      "stepTitle": "Thiết lập GitHub Environments và bảo vệ Secrets",
      "actions": [
        "Tạo hai Environments trên GitHub: staging và production; bật Required Reviewers cho production để bắt buộc có người duyệt trước khi chạy bước deploy thật.",
        "Lưu SSH Private Key riêng chỉ dùng cho CI/CD (không dùng key cá nhân) và các biến môi trường vào Environment Secrets."
      ]
    },
    {
      "stepTitle": "Triển khai an toàn lên VPS không build trực tiếp trên server",
      "actions": [
        "Dùng SSH (hoặc kết nối qua Tailscale action nếu đóng cổng SSH công khai) để pull image theo tag commit SHA mới nhất và chạy docker compose up -d --remove-orphans.",
        "Thực hiện bước Healthcheck ngay trong pipeline (gọi curl tới /healthz với retry); nếu lỗi thì tự động roll back về tag commit SHA trước đó."
      ]
    },
    {
      "stepTitle": "Gửi thông báo trạng thái Deploy và dọn dẹp rác",
      "actions": [
        "Gửi thông báo thành công/thất bại kèm tên người commit, phiên bản SHA và link log về Telegram/Slack/Zalo.",
        "Thêm bước docker image prune -f định kỳ (giữ lại vài image gần nhất) để tránh đầy ổ cứng VPS."
      ]
    }
  ],
  "rules": [
    "Nguyên tắc Build Once, Deploy Many: Không chạy npm run build hay docker build trực tiếp trên VPS Production (dễ làm treo CPU/RAM VPS); hãy build trên GitHub Runner và chỉ pull artifact về VPS.",
    "Ghim phiên bản các GitHub Action quan trọng (ví dụ actions/checkout@v4 hoặc theo commit SHA đầy đủ) và đặt permissions tối thiểu cho GITHUB_TOKEN.",
    "Luôn đặt concurrency group để hủy các lượt chạy CI cũ nếu vừa có commit mới đẩy lên cùng một PR."
  ],
  "pitfalls": [
    "Chạy docker compose build trực tiếp trên VPS RAM 2GB-4GB khiến VPS treo cứng vì hết RAM trong lúc biên dịch TypeScript/Next.js.",
    "Dùng tag :latest cho mọi lần deploy khiến không thể biết chính xác VPS đang chạy commit nào và khó rollback.",
    "Cấp quyền write-all cho GITHUB_TOKEN hoặc dùng biến đầu vào từ PR fork không kiểm soát (Script Injection)."
  ],
  "checklist": [
    "Tệp .github/workflows/ci.yml chạy tự động trên mọi PR (Lint + Test + Security Audit).",
    "Tệp .github/workflows/deploy.yml build image gắn tag SHA và đẩy lên Registry.",
    "Cấu hình GitHub Environment Production có Required Reviewers và Secrets tách biệt.",
    "Pipeline có bước kiểm tra Healthcheck sau deploy và thông báo kết quả về kênh chat."
  ]
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
