# Deploy Flutter Web to Cloudflare Pages
# Prerequisites:
#   1) flutter in PATH
#   2) npm i -g wrangler
#   3) wrangler login

$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)

Write-Host "==> flutter pub get" -ForegroundColor Cyan
flutter pub get

Write-Host "==> flutter build web --release" -ForegroundColor Cyan
flutter build web --release --base-href=/

if (-not (Test-Path "build\web\index.html")) {
  throw "build/web/index.html not found - build failed"
}

# Ensure SPA helpers exist in output
Copy-Item -Force "web\_headers" "build\web\_headers" -ErrorAction SilentlyContinue
Copy-Item -Force "web\_redirects" "build\web\_redirects" -ErrorAction SilentlyContinue

Write-Host "==> wrangler pages deploy" -ForegroundColor Cyan
npx --yes wrangler@4 pages deploy build/web --project-name=dengsazi-pro

Write-Host ""
Write-Host "Deploy done. Open Cloudflare Pages > Custom domains to attach your domain." -ForegroundColor Green
