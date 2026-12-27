@echo off
setlocal
chcp 65001 >nul
title HUG APP DEPLOY - sadece Flutter web
cd /d "%~dp0"

echo ======================================
echo  HUG APP DEPLOY - SADECE UYGULAMA
echo  SEO YOK - hug-web'e DOKUNMAZ
echo ======================================
echo.

echo [1/4] Temizlik...
call flutter clean
if errorlevel 1 (
    echo HATA: FLUTTER CLEAN BASARISIZ!
    pause
    exit /b 1
)

echo [2/4] Flutter web build...
call flutter build web --release --tree-shake-icons --no-wasm-dry-run
if errorlevel 1 (
    echo HATA: FLUTTER BUILD BASARISIZ!
    pause
    exit /b 1
)

echo [3/4] Cache ve yonlendirme ayarlari...
del /f /q "build\web\_worker.js" >nul 2>&1
del /f /q "build\web\_routes.json" >nul 2>&1

(
echo /*.js
echo   Cache-Control: public, max-age=31536000, immutable
echo /*.mjs
echo   Cache-Control: public, max-age=31536000, immutable
echo /*.wasm
echo   Cache-Control: public, max-age=31536000, immutable
echo /*.webp
echo   Cache-Control: public, max-age=31536000, immutable
echo /*.png
echo   Cache-Control: public, max-age=31536000, immutable
echo /flutter_bootstrap.js
echo   Cache-Control: public, max-age=0, must-revalidate
echo /index.html
echo   Cache-Control: public, max-age=0, must-revalidate
echo /*.html
echo   Cache-Control: public, max-age=0, must-revalidate
) > "build\web\_headers"

(
echo /home / 301!
echo /home/ / 301!
echo /* /index.html 200
) > "build\web\_redirects"

echo [4/4] Cloudflare deploy - ustam-web-deploy...
call wrangler pages deploy build/web --project-name=ustam-web-deploy --branch=main --commit-dirty=true
if errorlevel 1 (
    echo HATA: CLOUDFLARE DEPLOY BASARISIZ!
    pause
    exit /b 1
)

echo.
echo ======================================
echo  APP DEPLOY TAMAM!
echo ======================================
pause
endlocal