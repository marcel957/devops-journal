#requires -Version 5.1
<#
journal.ps1 - helper commit untuk devops-journal.

Urutan sebelum commit (tidak ada yang dilewati):
  git status -> cek branch -> git diff --check -> git add -A
  -> cek staged (diff --check, file terlarang, rahasia, ukuran file)
  -> ringkasan diff --cached -> git commit -> git fetch -> git pull --rebase -> git push

Pemakaian:
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts\journal.ps1 -Message "note: topik"
  .\journal.cmd "note: topik"

Mode internal (dipakai .githooks/pre-commit):
  scripts\journal.ps1 -CheckStaged

Opsi lain:
  -NoPush   commit saja, jangan push
  -DryRun   jalankan semua cek & staging, jangan commit
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Message = "",
    [switch]$NoPush,
    [switch]$DryRun,
    [switch]$CheckStaged
)

Set-StrictMode -Version Latest
# "Continue": di PowerShell 5.1, stderr git (mis. warning LF/CRLF) akan jadi
# terminating error kalau pakai "Stop" + 2>&1. Semua kegagalan dicek via $LASTEXITCODE.
$ErrorActionPreference = "Continue"

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location -LiteralPath $RepoRoot

# Pola rahasia (case-sensitive kecuali yang punya (?i)).
$SecretPatterns = @(
    @{ Name = "GitHub token";              Regex = 'gh[pousr]_[A-Za-z0-9]{30,}' },
    @{ Name = "GitHub fine-grained token"; Regex = 'github_pat_[A-Za-z0-9_]{20,}' },
    @{ Name = "AWS access key";            Regex = 'AKIA[0-9A-Z]{16}' },
    @{ Name = "Private key";               Regex = '-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----' },
    @{ Name = "Anthropic API key";         Regex = 'sk-ant-[A-Za-z0-9_-]{20,}' },
    @{ Name = "OpenAI-style API key";      Regex = 'sk-[A-Za-z0-9]{32,}' },
    @{ Name = "Google API key";            Regex = 'AIza[0-9A-Za-z_-]{35}' },
    @{ Name = "Slack token";               Regex = 'xox[abprs]-[A-Za-z0-9-]{10,}' },
    @{ Name = "Generic secret assignment"; Regex = '(?i)(password|passwd|secret|api[_-]?key|access[_-]?token|auth[_-]?token)\s*[:=]\s*["'']?[A-Za-z0-9_+/=-]{16,}' }
)

$ForbiddenPatterns = @(
    @{ Name = "File .env";           Regex = '(^|/)\.env($|\.)' },
    @{ Name = "Private key / cert";  Regex = '\.(pem|key|p12|pfx|jks|keystore)$' },
    @{ Name = "SSH private key";     Regex = '(^|/)id_(rsa|dsa|ecdsa|ed25519)$' }
)

$MaxFileBytes = 1MB

function Show-Step([string]$Text) {
    Write-Host ""
    Write-Host "==> $Text" -ForegroundColor Cyan
}

function Get-StagedProblems {
    $problems = New-Object System.Collections.Generic.List[string]

    # 1. whitespace error / conflict marker di perubahan ter-stage
    $diffCheck = @(& git diff --cached --check 2>&1)
    if ($LASTEXITCODE -ne 0) {
        $first = @($diffCheck | Select-Object -First 5) -join " | "
        $problems.Add("git diff --cached --check: whitespace error / conflict marker ($first)")
    }

    # 2. file terlarang + ukuran file (hanya file yang ditambah/diubah/di-rename)
    $staged = @(& git diff --cached --name-only --diff-filter=ACMR)
    foreach ($file in $staged) {
        if (-not $file) { continue }
        $isEnvExample = $file -match '\.env\.(example|sample|template)$'
        foreach ($fp in $ForbiddenPatterns) {
            if ($isEnvExample -and $fp.Name -eq "File .env") { continue }
            if ($file -match $fp.Regex) {
                $problems.Add("File terlarang ($($fp.Name)): $file")
            }
        }
        $sizeText = @(& git cat-file -s ":$file" 2>$null | Select-Object -First 1)
        if ($LASTEXITCODE -eq 0 -and $sizeText -and $sizeText.Count -gt 0) {
            $size = [int64]$sizeText[0]
            if ($size -gt $MaxFileBytes) {
                $mb = [math]::Round($size / 1MB, 2)
                $problems.Add("File terlalu besar ($mb MB > 1 MB): $file")
            }
        }
    }

    # 3. scan baris yang ditambahkan di diff ter-stage
    $diff = @(& git diff --cached --unified=0 --no-color --no-ext-diff)
    $currentFile = "(unknown)"
    $seen = @{}
    foreach ($line in $diff) {
        if ($line -match '^\+\+\+ b/(.+)$') { $currentFile = $Matches[1]; continue }
        if ($line -match '^--- ') { continue }
        if ($line.StartsWith("+")) {
            $content = $line.Substring(1)
            foreach ($p in $SecretPatterns) {
                if ($content -cmatch $p.Regex) {
                    $key = "$currentFile :: $($p.Name)"
                    if (-not $seen.ContainsKey($key)) {
                        $seen[$key] = $true
                        $problems.Add("Kemungkinan rahasia ($($p.Name)) di $currentFile - ganti dengan placeholder, jangan commit nilai asli.")
                    }
                }
            }
        }
    }

    return $problems
}

function Invoke-SafetyCheck {
    $problems = @(Get-StagedProblems)
    if ($problems.Count -gt 0) {
        Write-Host ""
        Write-Host "DIBLOKIR: cek perubahan ter-stage gagal." -ForegroundColor Red
        foreach ($p in $problems) { Write-Host "  - $p" -ForegroundColor Red }
        Write-Host ""
        Write-Host "Perbaiki dulu (pakai placeholder untuk rahasia, hapus file terlarang, kecilkan file), lalu jalankan ulang." -ForegroundColor Yellow
        Write-Host "Jangan pakai --no-verify untuk melewati cek ini." -ForegroundColor Yellow
        exit 1
    }
}

# Mode hook: hanya cek staged, tanpa output kalau lolos.
if ($CheckStaged) {
    Invoke-SafetyCheck
    exit 0
}

# --- Alur utama -------------------------------------------------------------

$top = @(& git rev-parse --show-toplevel 2>$null)
if ($LASTEXITCODE -ne 0 -or $top.Count -eq 0) {
    Write-Host "ERROR: '$RepoRoot' bukan repo Git." -ForegroundColor Red
    exit 1
}
$topPath = [System.IO.Path]::GetFullPath($top[0].Replace("/", "\"))
if ($topPath.TrimEnd("\") -ne $RepoRoot.TrimEnd("\")) {
    Write-Host "ERROR: root repo ($topPath) beda dengan lokasi script ($RepoRoot)." -ForegroundColor Red
    exit 1
}

Show-Step "1/8 git status"
& git status --short --branch
$porcelain = @(& git status --porcelain)
if ($porcelain.Count -eq 0) {
    Write-Host ""
    Write-Host "Tidak ada perubahan. Tidak ada commit dibuat." -ForegroundColor Green
    exit 0
}

Show-Step "2/8 cek branch (tidak detached)"
$branchOut = @(& git symbolic-ref --short -q HEAD)
if ($LASTEXITCODE -ne 0 -or $branchOut.Count -eq 0 -or -not $branchOut[0]) {
    Write-Host "DIBLOKIR: HEAD detached. Pindah ke branch dulu (mis. git switch main)." -ForegroundColor Red
    exit 1
}
$branch = $branchOut[0].Trim()
Write-Host "Branch: $branch"

Show-Step "3/8 git diff --check (perubahan belum di-stage)"
$diffCheck = @(& git diff --check 2>&1)
if ($LASTEXITCODE -ne 0) {
    Write-Host "DIBLOKIR: git diff --check menemukan whitespace error / conflict marker:" -ForegroundColor Red
    $diffCheck | Select-Object -First 10 | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    exit 1
}

Show-Step "4/8 git add -A"
& git add -A
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: git add -A gagal." -ForegroundColor Red
    exit 1
}

& git diff --cached --quiet
if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "Tidak ada perubahan ter-stage setelah git add (mungkin cuma file ter-ignore). Tidak ada commit." -ForegroundColor Green
    exit 0
}

Show-Step "5/8 cek perubahan ter-stage (diff --check, file terlarang, rahasia, ukuran)"
Invoke-SafetyCheck

Show-Step "6/8 ringkasan perubahan ter-stage"
& git diff --cached --stat

if (-not $Message -or $Message.Trim().Length -eq 0) {
    $Message = "journal: update " + (Get-Date -Format "yyyy-MM-dd HH:mm")
}
$Message = $Message.Trim()
Write-Host ""
Write-Host "Pesan commit: $Message"

if ($DryRun) {
    Write-Host "DryRun: cek selesai, tidak ada commit dibuat." -ForegroundColor Yellow
    exit 0
}

Show-Step "7/8 git commit"
& git commit -m $Message
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: git commit gagal. Baca pesan di atas." -ForegroundColor Red
    exit 1
}

if ($NoPush) {
    Write-Host "NoPush: commit tersimpan lokal, push dilewati." -ForegroundColor Yellow
    & git log -1 --oneline
    exit 0
}

Show-Step "8/8 fetch, pull --rebase, push"
$remotes = @(& git remote)
if ($remotes -notcontains "origin") {
    Write-Host "WARN: remote 'origin' belum ada. Commit tersimpan lokal; tambahkan remote lalu push manual." -ForegroundColor Yellow
    & git log -1 --oneline
    exit 0
}

& git fetch origin
if ($LASTEXITCODE -ne 0) {
    Write-Host "WARN: git fetch gagal (offline?). Commit tersimpan lokal; push nanti." -ForegroundColor Yellow
    & git log -1 --oneline
    exit 0
}

& git ls-remote --exit-code --heads origin $branch 2>&1 | Out-Null
if ($LASTEXITCODE -eq 0) {
    & git pull --rebase origin $branch
    if ($LASTEXITCODE -ne 0) {
        & git rebase --abort 2>$null
        Write-Host "ERROR: pull --rebase gagal/konflik. Commit lokal tetap ada; selesaikan manual lalu git push." -ForegroundColor Red
        exit 1
    }
}

& git push -u origin HEAD
if ($LASTEXITCODE -ne 0) {
    Write-Host "WARN: push gagal (offline/token?). Commit tersimpan lokal; jalankan git push nanti." -ForegroundColor Yellow
    & git log -1 --oneline
    exit 0
}

Write-Host ""
Write-Host "OK: commit + push selesai." -ForegroundColor Green
& git log -1 --oneline
& git status --short --branch
exit 0
