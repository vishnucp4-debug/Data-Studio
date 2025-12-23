
# Start local Python server in the background
Write-Host "Starting Python Backend Server..."
$serverProcess = Start-Process -FilePath "python" -ArgumentList "server.py" -PassThru -WindowStyle Hidden

# Wait a moment for the server to initialize
Start-Sleep -Seconds 3

# Check if the server started successfully
if ($serverProcess.HasExited) {
    Write-Error "Failed to start Python server. Please check your Python configuration and requirements."
    Exit 1
}

Write-Host "Server running on http://127.0.0.1:5000"
Write-Host "Starting Flutter App..."

# Run Flutter App
flutter run -d chrome

# Cleanup: Stop the server when Flutter app exits
Write-Host "Stopping Python Server..."
Stop-Process -Id $serverProcess.Id -Force
