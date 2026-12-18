<#
.SYNOPSIS
PowerShell runner for standalone skill repository ops-github-actions-cicd-pipeline.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal', 'Playbook')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/ops-github-actions-cicd-pipeline'
)

$ErrorActionPreference = 'Stop'
$SkillId = '440'
$SkillSlug = 'ops-github-actions-cicd-pipeline'
$RepoUrl = 'https://github.com/vbc-official/ops-github-actions-cicd-pipeline.git'

$RequiredInputs = @(
    @{ Field = 'Cấu trúc dự án & Lệnh kiểm thử'; Detail = 'Ngôn ngữ/Framework, các lệnh lint, typecheck, unit test và cách đóng gói (Docker hoặc Node build).' },
    @{ Field = 'Container Registry (nếu dùng Docker)'; Detail = 'GitHub Container Registry (ghcr.io) hoặc Docker Hub.' },
    @{ Field = 'Thông tin triển khai VPS'; Detail = 'Host/IP VPS (hoặc Tailscale node), user deploy, đường dẫn thư mục dự án và lệnh reload (docker compose up -d / pm2 reload).' },
    @{ Field = 'Chiến lược nhánh (Branching)'; Detail = 'Nhánh kích hoạt Staging và nhánh kích hoạt Production (kèm yêu cầu reviewer duyệt).' }
)
$Checklist = @(
    'Tệp .github/workflows/ci.yml chạy tự động trên mọi PR (Lint + Test + Security Audit).',
    'Tệp .github/workflows/deploy.yml build image gắn tag SHA và đẩy lên Registry.',
    'Cấu hình GitHub Environment Production có Required Reviewers và Secrets tách biệt.',
    'Pipeline có bước kiểm tra Healthcheck sau deploy và thông báo kết quả về kênh chat.'
)

$WorkflowSteps = @(
    @{ Step = 'Xây dựng CI Workflow kiểm tra Pull Request'; Actions = @('Tạo .github/workflows/ci.yml chạy khi push/pull_request vào main: cài đặt phụ thuộc có cache (actions/setup-node với cache), chạy lint, typecheck và test.', 'Thêm bước quét lỗ hổng phụ thuộc (npm audit --audit-level=high hoặc Trivy) và giới hạn permissions: contents: read ở cấp workflow.') },
    @{ Step = 'Xây dựng luồng Build & Push Artifact (Docker/GHCR)'; Actions = @('Trong .github/workflows/deploy.yml, build Docker image một lần với tag theo commit SHA (${{ github.sha }}) và đẩy lên ghcr.io bằng GITHUB_TOKEN (permissions: packages: write).', 'Sử dụng Buildx cache (type=gha) để rút ngắn thời gian build xuống còn vài chục giây.') },
    @{ Step = 'Thiết lập GitHub Environments và bảo vệ Secrets'; Actions = @('Tạo hai Environments trên GitHub: staging và production; bật Required Reviewers cho production để bắt buộc có người duyệt trước khi chạy bước deploy thật.', 'Lưu SSH Private Key riêng chỉ dùng cho CI/CD (không dùng key cá nhân) và các biến môi trường vào Environment Secrets.') },
    @{ Step = 'Triển khai an toàn lên VPS không build trực tiếp trên server'; Actions = @('Dùng SSH (hoặc kết nối qua Tailscale action nếu đóng cổng SSH công khai) để pull image theo tag commit SHA mới nhất và chạy docker compose up -d --remove-orphans.', 'Thực hiện bước Healthcheck ngay trong pipeline (gọi curl tới /healthz với retry); nếu lỗi thì tự động roll back về tag commit SHA trước đó.') },
    @{ Step = 'Gửi thông báo trạng thái Deploy và dọn dẹp rác'; Actions = @('Gửi thông báo thành công/thất bại kèm tên người commit, phiên bản SHA và link log về Telegram/Slack/Zalo.', 'Thêm bước docker image prune -f định kỳ (giữ lại vài image gần nhất) để tránh đầy ổ cứng VPS.') }
)
$Rules = @(
    'Nguyên tắc Build Once, Deploy Many: Không chạy npm run build hay docker build trực tiếp trên VPS Production (dễ làm treo CPU/RAM VPS); hãy build trên GitHub Runner và chỉ pull artifact về VPS.',
    'Ghim phiên bản các GitHub Action quan trọng (ví dụ actions/checkout@v4 hoặc theo commit SHA đầy đủ) và đặt permissions tối thiểu cho GITHUB_TOKEN.',
    'Luôn đặt concurrency group để hủy các lượt chạy CI cũ nếu vừa có commit mới đẩy lên cùng một PR.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Xây dựng đường ống CI/CD tự động kiểm thử và triển khai trên GitHub Actions'
            Category = 'Hạ tầng Cloud, VPS, DevOps & SecOps'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Playbook' {
        Write-Output "Playbook for $SkillSlug ($SkillId)"
        for ($i = 0; $i -lt $WorkflowSteps.Count; $i++) {
            Write-Output ("{0}. {1}" -f ($i + 1), $WorkflowSteps[$i].Step)
            foreach ($act in $WorkflowSteps[$i].Actions) { Write-Output "   - $act" }
        }
        Write-Output "Rules:"
        foreach ($r in $Rules) { Write-Output "  * $r" }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
