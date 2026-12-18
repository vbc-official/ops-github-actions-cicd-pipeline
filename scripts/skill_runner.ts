import fs from "node:fs";
import path from "node:path";

export interface SkillInputSpec {
  field: string;
  detail: string;
}

export interface WorkflowStepSpec {
  stepTitle: string;
  actions: string[];
}

export interface SkillSpecification {
  id: string;
  slug: string;
  title: string;
  description: string;
  category: string;
  language: string;
  inputsRequired: SkillInputSpec[];
  workflowSteps: WorkflowStepSpec[];
  rules: string[];
  pitfalls: string[];
  checklist: string[];
}

export interface ValidationSummary {
  slug: string;
  ready: boolean;
  readinessPercent: number;
  presentFields: string[];
  missingFields: string[];
}

export const SKILL_SPEC: SkillSpecification = {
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
};

export function createInputTemplate(): Record<string, string> {
  const template: Record<string, string> = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    template[item.field] = "";
  }
  return template;
}

export function validateSkillInput(payload: Record<string, unknown>): ValidationSummary {
  const presentFields: string[] = [];
  const missingFields: string[] = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const raw = payload[item.field];
    const hasValue = raw !== undefined && raw !== null && String(raw).trim().length > 0;
    if (hasValue) presentFields.push(item.field);
    else missingFields.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const readinessPercent = total > 0 ? Math.round((presentFields.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missingFields.length === 0, readinessPercent, presentFields, missingFields };
}

function runCli(): void {
  const args = process.argv.slice(2);
  if (args.includes("--checklist")) {
    console.log(SKILL_SPEC.checklist.map((item, idx) => `${idx + 1}. [ ] ${item}`).join("\n"));
    return;
  }
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const outPath = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(outPath, JSON.stringify(createInputTemplate(), null, 2) + "\n", "utf8");
    console.log("Wrote template:", outPath);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const parsed = JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")) as Record<string, unknown>;
    const result = validateSkillInput(parsed);
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    inputs: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (process.argv[1] && process.argv[1].endsWith("skill_runner.ts")) {
  runCli();
}
