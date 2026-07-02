Write-Host "=============================================" -ForegroundColor Green
Write-Host "   FoodBridge Microservices Launcher         " -ForegroundColor Green
Write-Host "=============================================" -ForegroundColor Green

# 1. Kill java processes to release file locks
Write-Host "Stopping any running Java processes..." -ForegroundColor Yellow
Get-Process -Name java -ErrorAction SilentlyContinue | Stop-Process -Force

# 2. Force remove target folders in PowerShell to avoid maven-clean plugin lock issues
Write-Host "Forcing clean of target directories..." -ForegroundColor Yellow
Get-ChildItem -Path ".\foodbridge-backend" -Directory -Filter "target" -Recurse | ForEach-Object {
    Write-Host "Deleting $($_.FullName)" -ForegroundColor DarkGray
    Remove-Item -Path $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
}

# 3. Package services without clean phase
Write-Host "Packaging microservices with Maven..." -ForegroundColor Yellow
& ".\maven\bin\mvn.cmd" package -DskipTests -f .\foodbridge-backend\pom.xml

if ($LASTEXITCODE -ne 0) {
    Write-Host "Maven build failed! Exiting..." -ForegroundColor Red
    exit 1
}

Write-Host "Maven build succeeded. Starting microservices..." -ForegroundColor Green

# Helper function to start a service and redirect output to log files
function Start-ServiceJar($name, $port, $jarPath) {
    Write-Host "Starting $name on port $port..." -ForegroundColor Cyan
    $logOut = ".\logs-$name-out.log"
    $logErr = ".\logs-$name-err.log"
    # Create or clear files
    New-Item -ItemType File -Path $logOut -Force | Out-Null
    New-Item -ItemType File -Path $logErr -Force | Out-Null
    Start-Process java -ArgumentList "-jar", $jarPath -RedirectStandardOutput $logOut -RedirectStandardError $logErr -NoNewWindow
}

# Start Eureka first and wait for it
Start-ServiceJar "eureka-server" "8761" ".\foodbridge-backend\eureka-server\target\eureka-server-1.0.0.jar"
Write-Host "Waiting 12 seconds for Eureka Server to warm up..." -ForegroundColor Yellow
Start-Sleep -Seconds 12

# Start other microservices
Start-ServiceJar "api-gateway" "8080" ".\foodbridge-backend\api-gateway\target\api-gateway-1.0.0.jar"
Start-ServiceJar "user-service" "8081" ".\foodbridge-backend\user-service\target\user-service-1.0.0.jar"
Start-ServiceJar "food-service" "8082" ".\foodbridge-backend\food-service\target\food-service-1.0.0.jar"
Start-ServiceJar "reservation-service" "8083" ".\foodbridge-backend\reservation-service\target\reservation-service-1.0.0.jar"

Write-Host "=============================================" -ForegroundColor Green
Write-Host "All backend services launched in background!" -ForegroundColor Green
Write-Host "You can verify the services on:" -ForegroundColor Green
Write-Host " - Eureka Dashboard: http://localhost:8761" -ForegroundColor Cyan
Write-Host " - API Gateway: http://localhost:8080" -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Green
Write-Host "Keeping launcher process active to preserve microservice runtimes..." -ForegroundColor Yellow

# Sleep indefinitely to keep parent process (and children) alive
while ($true) {
    Start-Sleep -Seconds 60
}
