param (
    [Parameter(Mandatory=$false, Position=0)]
    [string]$MacAddress
)

$ErrorActionPreference = "Stop"

$ProjectRoot = $PSScriptRoot
$ScratchFile = "C:\Users\<Username>\AppData\Roaming\Google\AndroidStudio2026.2.2\scratches\BtL2capBondHelper.java"
$BuildDir = Join-Path $ProjectRoot "build_helper"
$DexFile = Join-Path $BuildDir "BtL2capBondHelper.dex"
$Javac = "C:\Program Files\Android\Android Studio\jbr\bin\javac.exe"
$AndroidJar = "C:\Users\<Username>\AppData\Local\Android\Sdk\platforms\android-37.0\android.jar"
$D8 = "C:\Users\SozeriEK\AppData\Local\Android\Sdk\build-tools\36.0.0\d8.bat"

# 1. Compile scratch file to DEX if needed
Write-Host "==> Checking build artifacts..." -ForegroundColor Cyan
if (!(Test-Path $BuildDir)) {
    New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null
}

Write-Host "==> Compiling BtL2capBondHelper.java..." -ForegroundColor Cyan
& $Javac -cp $AndroidJar -source 11 -target 11 $ScratchFile -d $BuildDir

$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
$classFiles = Get-ChildItem $BuildDir -Filter "*.class" | Select-Object -ExpandProperty FullName
& $D8 --lib $AndroidJar --output $BuildDir $classFiles
Copy-Item (Join-Path $BuildDir "classes.dex") $DexFile -Force
Write-Host "==> DEX ready at: $DexFile" -ForegroundColor Green

# 2. Check ADB connection
Write-Host "==> Checking for connected Android device via ADB..." -ForegroundColor Cyan
$rawDevices = adb devices
$connected = ($rawDevices | Select-Object -Skip 1) -match '\S+\s+device$'
if (!$connected) {
    Write-Host ""
    Write-Host "----------------------------------------------------------------------" -ForegroundColor Yellow
    Write-Host "No authorized Android device detected by ADB!" -ForegroundColor Yellow
    Write-Host "Please ensure:" -ForegroundColor Yellow
    Write-Host "  1. Your Pixel is connected via USB cable." -ForegroundColor Yellow
    Write-Host "  2. Developer Options & USB Debugging are enabled on the phone." -ForegroundColor Yellow
    Write-Host "  3. You accepted the 'Allow USB debugging' authorization prompt on the phone screen." -ForegroundColor Yellow
    Write-Host "----------------------------------------------------------------------" -ForegroundColor Yellow
    Write-Host ""
    exit 1
}

if ([string]::IsNullOrWhiteSpace($MacAddress)) {
    $MacAddress = Read-Host "Enter target Bluetooth device MAC address (e.g. 00:1E:DE:XX:XX:XX)"
}
$MacAddress = $MacAddress.Trim().ToUpper()

# 3. Push DEX to device
Write-Host "==> Pushing DEX to /data/local/tmp/..." -ForegroundColor Cyan
adb push $DexFile /data/local/tmp/BtL2capBondHelper.dex

# 4. Ensure hidden API policy allows reflection from shell
adb shell settings put global hidden_api_policy 1

# 5. Execute via app_process
Write-Host "==> Running BtL2capBondHelper on device for MAC: $MacAddress" -ForegroundColor Green
Write-Host "==> Keep your phone screen unlocked to enter the PIN when prompted!" -ForegroundColor Yellow
adb shell "CLASSPATH=/data/local/tmp/BtL2capBondHelper.dex app_process /data/local/tmp BtL2capBondHelper $MacAddress"
