<#
.SYNOPSIS
  Helper script to verify MySQL, launch the CivicEase FastAPI backend (port 8000),
  and serve the compiled Flutter Web app (port 8080).
#>

Write-Host "=== Starting CivicEase Platform ===" -ForegroundColor Cyan

# 1. Check MySQL on 3306 (start XAMPP MySQL if present and not running)
$tcp = Test-NetConnection -ComputerName 127.0.0.1 -Port 3306 -WarningAction SilentlyContinue
if (-not $tcp.TcpTestSucceeded) {
    if (Test-Path "C:\xampp\mysql\bin\mysqld.exe") {
        Write-Host "Starting XAMPP MySQL..." -ForegroundColor Yellow
        Start-Process -FilePath "C:\xampp\mysql\bin\mysqld.exe" -ArgumentList '--defaults-file="C:\xampp\mysql\bin\my.ini"', "--standalone" -WindowStyle Hidden
        Start-Sleep -Seconds 3
    } else {
        Write-Host "WARNING: MySQL is not listening on 127.0.0.1:3306. Please start your MySQL server first." -ForegroundColor Red
    }
}

# 2. Ensure backend/.env exists
if (-not (Test-Path "backend\.env")) {
    Copy-Item "backend\.env.example" "backend\.env"
    Write-Host "Created backend\.env from backend\.env.example" -ForegroundColor Green
}

# 3. Launch FastAPI backend in a new PowerShell window
Write-Host "Launching FastAPI backend at http://127.0.0.1:8000 ..." -ForegroundColor Green
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$PWD\backend'; .\.venv\Scripts\uvicorn.exe app.main:app --host 127.0.0.1 --port 8000 --reload"

# 4. Serve compiled Flutter Web build if available, otherwise run flutter run -d chrome
if (Test-Path "frontend\build\web\index.html") {
    Write-Host "Serving Flutter Web build at http://127.0.0.1:8080 ..." -ForegroundColor Green
    Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$PWD\frontend\build\web'; python -m http.server 8080"
    Start-Sleep -Seconds 2
    Start-Process "http://127.0.0.1:8080"
} else {
    Write-Host "Launching Flutter Web dev server in Chrome at http://localhost:8080 ..." -ForegroundColor Green
    Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$PWD\frontend'; flutter run -d chrome --web-port 8080 --dart-define=API_BASE_URL=http://127.0.0.1:8000"
}
