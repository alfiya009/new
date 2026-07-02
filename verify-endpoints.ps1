Write-Host "=============================================" -ForegroundColor Green
Write-Host "   FoodBridge End-to-End API Verifier        " -ForegroundColor Green
Write-Host "=============================================" -ForegroundColor Green

$gatewayUrl = "http://localhost:8080"
$rand = Get-Random -Minimum 10000 -Maximum 99999
$resUsername = "ristorante_$rand"
$ngoUsername = "hopefood_$rand"

# 1. Register Restaurant Partner
Write-Host "1. Registering Restaurant Partner ($resUsername)..." -ForegroundColor Yellow
$resRegisterBody = @{
    username = $resUsername
    password = "password123"
    email = "contact@$resUsername.com"
    role = "RESTAURANT"
    orgName = "La Piazza Bistro"
    phone = "+1-555-0199"
    address = "123 Gourmet Ave, Food City"
    licenseNumber = "LIC-998822"
} | ConvertTo-Json

try {
    $regRes = Invoke-RestMethod -Uri "$gatewayUrl/api/auth/register" -Method Post -Body $resRegisterBody -ContentType "application/json"
    Write-Host "Response: $regRes" -ForegroundColor Green
} catch {
    Write-Host "Failed to register Restaurant: $_" -ForegroundColor Red
}

# 2. Register NGO Partner
Write-Host "2. Registering NGO Partner ($ngoUsername)..." -ForegroundColor Yellow
$ngoRegisterBody = @{
    username = $ngoUsername
    password = "password123"
    email = "donations@$ngoUsername.org"
    role = "NGO"
    orgName = "Hope Food Bank"
    phone = "+1-555-0777"
    address = "456 Care Street, Help Town"
    registrationNumber = "REG-501C3-88"
} | ConvertTo-Json

try {
    $regNgo = Invoke-RestMethod -Uri "$gatewayUrl/api/auth/register" -Method Post -Body $ngoRegisterBody -ContentType "application/json"
    Write-Host "Response: $regNgo" -ForegroundColor Green
} catch {
    Write-Host "Failed to register NGO: $_" -ForegroundColor Red
}

# 3. Login as Restaurant
Write-Host "3. Logging in as Restaurant..." -ForegroundColor Yellow
$resLoginBody = @{
    username = $resUsername
    password = "password123"
} | ConvertTo-Json

$resToken = ""
$resId = 0
try {
    $loginRes = Invoke-RestMethod -Uri "$gatewayUrl/api/auth/login" -Method Post -Body $resLoginBody -ContentType "application/json"
    $resToken = $loginRes.token
    $resId = $loginRes.userId
    Write-Host "Login Successful. Token: $($resToken.Substring(0, 15))... Restaurant ID: $resId" -ForegroundColor Green
} catch {
    Write-Host "Failed to login Restaurant: $_" -ForegroundColor Red
}

# 4. Login as NGO
Write-Host "4. Logging in as NGO..." -ForegroundColor Yellow
$ngoLoginBody = @{
    username = $ngoUsername
    password = "password123"
} | ConvertTo-Json

$ngoToken = ""
$ngoId = 0
try {
    $loginNgo = Invoke-RestMethod -Uri "$gatewayUrl/api/auth/login" -Method Post -Body $ngoLoginBody -ContentType "application/json"
    $ngoToken = $loginNgo.token
    $ngoId = $loginNgo.userId
    Write-Host "Login Successful. Token: $($ngoToken.Substring(0, 15))... NGO ID: $ngoId" -ForegroundColor Green
} catch {
    Write-Host "Failed to login NGO: $_" -ForegroundColor Red
}

# 5. Post surplus food listing
Write-Host "5. Posting available surplus food..." -ForegroundColor Yellow
$foodBody = @{
    foodName = "Fresh Garlic Bread & Pasta"
    category = "Veg"
    quantity = "5 Trays"
    meals = 25
    pickupLocation = "123 Gourmet Ave, Back Alley Entrance"
    availableTime = "20:00 - 22:00 Tonight"
    expiryTime = "23:00 Tonight"
    instructions = "Keep covered. Contains gluten and dairy."
    restaurantId = $resId
    restaurantName = "La Piazza Bistro"
} | ConvertTo-Json

$foodId = 0
try {
    $postRes = Invoke-RestMethod -Uri "$gatewayUrl/api/food" -Method Post -Body $foodBody -ContentType "application/json" -Headers @{ Authorization = "Bearer $resToken" }
    $foodId = $postRes.id
    Write-Host "Food Posted Successfully. Food ID: $foodId, Status: $($postRes.status)" -ForegroundColor Green
} catch {
    Write-Host "Failed to post food: $_" -ForegroundColor Red
}

# 6. NGO searches available food
Write-Host "6. NGO searching available food..." -ForegroundColor Yellow
try {
    $searchRes = Invoke-RestMethod -Uri "$gatewayUrl/api/food/search?query=Garlic&category=Veg" -Method Get -Headers @{ Authorization = "Bearer $ngoToken" }
    Write-Host "Search Results Found: $($searchRes.Count) item(s)" -ForegroundColor Green
    foreach ($item in $searchRes) {
        Write-Host " - ID: $($item.id), Name: $($item.foodName), Status: $($item.status)" -ForegroundColor Cyan
    }
} catch {
    Write-Host "Failed to search food: $_" -ForegroundColor Red
}

# 7. NGO claims/reserves the food
Write-Host "7. NGO reserving the food..." -ForegroundColor Yellow
$reserveBody = @{
    foodId = $foodId
    foodName = "Fresh Garlic Bread & Pasta"
    ngoId = $ngoId
    ngoName = "Hope Food Bank"
    restaurantId = $resId
    restaurantName = "La Piazza Bistro"
} | ConvertTo-Json

$reservationId = 0
try {
    $reserveRes = Invoke-RestMethod -Uri "$gatewayUrl/api/reservations" -Method Post -Body $reserveBody -ContentType "application/json" -Headers @{ Authorization = "Bearer $ngoToken" }
    $reservationId = $reserveRes.id
    Write-Host "Food Reserved Successfully. Reservation ID: $reservationId, Status: $($reserveRes.status)" -ForegroundColor Green
} catch {
    Write-Host "Failed to reserve food: $_" -ForegroundColor Red
}

# 8. Restaurant approves reservation
Write-Host "8. Restaurant approving reservation..." -ForegroundColor Yellow
$approveBody = @{
    status = "APPROVED"
} | ConvertTo-Json

try {
    $approveRes = Invoke-RestMethod -Uri "$gatewayUrl/api/reservations/$reservationId/status" -Method Put -Body $approveBody -ContentType "application/json" -Headers @{ Authorization = "Bearer $resToken" }
    Write-Host "Reservation Approved. Status: $($approveRes.status)" -ForegroundColor Green
} catch {
    Write-Host "Failed to approve reservation: $_" -ForegroundColor Red
}

# 9. NGO schedules pickup
Write-Host "9. NGO scheduling pickup..." -ForegroundColor Yellow
$pickupBody = @{
    pickupTime = "Tonight at 20:30"
} | ConvertTo-Json

try {
    $pickupRes = Invoke-RestMethod -Uri "$gatewayUrl/api/reservations/$reservationId/pickup" -Method Put -Body $pickupBody -ContentType "application/json" -Headers @{ Authorization = "Bearer $ngoToken" }
    Write-Host "Pickup Scheduled. Time: $($pickupRes.scheduledPickupTime)" -ForegroundColor Green
} catch {
    Write-Host "Failed to schedule pickup: $_" -ForegroundColor Red
}

# 10. Restaurant completes pickup
Write-Host "10. Restaurant completing pickup..." -ForegroundColor Yellow
$completeBody = @{
    status = "PICKED_UP"
} | ConvertTo-Json

try {
    $completeRes = Invoke-RestMethod -Uri "$gatewayUrl/api/reservations/$reservationId/status" -Method Put -Body $completeBody -ContentType "application/json" -Headers @{ Authorization = "Bearer $resToken" }
    Write-Host "Pickup Completed. Reservation Status: $($completeRes.status)" -ForegroundColor Green

    # Double check food item status
    $checkFood = Invoke-RestMethod -Uri "$gatewayUrl/api/food/$foodId" -Method Get -Headers @{ Authorization = "Bearer $resToken" }
    Write-Host "Food Donation Status: $($checkFood.status)" -ForegroundColor Green
} catch {
    Write-Host "Failed to complete pickup: $_" -ForegroundColor Red
}

Write-Host "=============================================" -ForegroundColor Green
Write-Host "   API Integration Testing Completed!        " -ForegroundColor Green
Write-Host "=============================================" -ForegroundColor Green
