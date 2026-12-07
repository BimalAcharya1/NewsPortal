$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path

function Start-ServiceInWindow {
    param([string]$Title, [string]$WorkingDirectory, [string]$Command)
    Start-Process powershell.exe -ArgumentList @(
        '-NoExit',
        '-Command',
        "Set-Location '$WorkingDirectory'; `$host.UI.RawUI.WindowTitle='$Title'; $Command"
    ) -WorkingDirectory $WorkingDirectory | Out-Null
}

function Assert-Command {
    param([string]$Name)
    if (!(Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "$Name is required but was not found on PATH."
    }
}

Assert-Command php
Assert-Command node
Assert-Command npm

$phpCommand = (Get-Command php).Source
$npmCommand = if (Get-Command npm.cmd -ErrorAction SilentlyContinue) {
    (Get-Command npm.cmd).Source
} else {
    (Get-Command npm).Source
}

function Invoke-CheckedCommand {
    param([string]$FilePath, [string[]]$Arguments)
    & $FilePath @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "'$FilePath $($Arguments -join ' ')' failed with exit code $LASTEXITCODE."
    }
}

$postgresServices = Get-Service -Name 'postgresql*' -ErrorAction SilentlyContinue
if ($postgresServices) {
    $stoppedPostgres = $postgresServices | Where-Object { $_.Status -ne 'Running' }
    foreach ($service in $stoppedPostgres) {
        try {
            Start-Service -Name $service.Name
            Write-Host "Started PostgreSQL service: $($service.Name)"
        } catch {
            throw "Failed to start PostgreSQL service: $($service.Name). Error: $($_.Exception.Message)"
        }
    }
} 

Set-Location (Join-Path $root 'backend')

if (!(Test-Path '.env')) {
    if (!(Test-Path '.env.example')) {
        throw 'backend\.env.example is missing.'
    }
    Copy-Item '.env.example' '.env'
}

foreach ($directory in @(
    'bootstrap/cache',
    'storage/app/public',
    'storage/framework/cache/data',
    'storage/framework/sessions',
    'storage/framework/views',
    'storage/logs'
)) {
    if (!(Test-Path $directory)) {
        New-Item -ItemType Directory -Path $directory -Force | Out-Null
    }
}

if (!(Test-Path 'vendor/autoload.php')) {
    $composer = Get-Command composer -ErrorAction SilentlyContinue
    if ($composer) {
        Invoke-CheckedCommand -FilePath $composer.Source -Arguments @('install', '--no-interaction', '--prefer-dist', '--no-progress')
    } else {
        $composerPhar = Get-ChildItem -Path "$env:USERPROFILE\Downloads" -Filter 'composer*.phar' -File -ErrorAction SilentlyContinue |
            Sort-Object Name |
            Select-Object -First 1
        if ($composerPhar) {
            Invoke-CheckedCommand -FilePath $phpCommand -Arguments @($composerPhar.FullName, 'install', '--no-interaction', '--prefer-dist', '--no-progress')
        } else {
            throw 'Composer is required. Install Composer from https://getcomposer.org/'
        }
    }
}

if (!(Select-String -Path '.env' -Pattern '^APP_KEY=.+$' -Quiet)) {
    Invoke-CheckedCommand -FilePath $phpCommand -Arguments @('artisan', 'key:generate', '--force')
}
Invoke-CheckedCommand -FilePath $phpCommand -Arguments @('artisan', 'migrate', '--seed', '--force')
if (!(Test-Path 'public/storage')) {
    Invoke-CheckedCommand -FilePath $phpCommand -Arguments @('artisan', 'storage:link')
}
Invoke-CheckedCommand -FilePath $phpCommand -Arguments @('artisan', 'optimize:clear')

function Test-PortInUse {
    param([int]$Port)
    if (!(Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue)) {
        return $false
    }
    return [bool](Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
}

Set-Location (Join-Path $root 'frontend')
if (!(Test-Path 'node_modules/.bin/vite.cmd')) {
    if ((Test-Path 'node_modules') -or !(Test-Path 'package-lock.json')) {
        Invoke-CheckedCommand -FilePath $npmCommand -Arguments @('install')
    } else {
        Invoke-CheckedCommand -FilePath $npmCommand -Arguments @('ci')
    }
}

Set-Location (Join-Path $root 'signalling')
if (!(Test-Path 'node_modules/socket.io/package.json')) {
    if ((Test-Path 'node_modules') -or !(Test-Path 'package-lock.json')) {
        Invoke-CheckedCommand -FilePath $npmCommand -Arguments @('install')
    } else {
        Invoke-CheckedCommand -FilePath $npmCommand -Arguments @('ci')
    }
}

function Test-SchedulerRunning {
    $processes = Get-CimInstance Win32_Process -Filter "Name = 'php.exe'" -ErrorAction SilentlyContinue
    foreach ($process in $processes) {
        if ($process.CommandLine -like '*artisan schedule:work*') {
            return $true
        }
    }
    return $false
}

if (!(Test-PortInUse 8001)) {
    Start-ServiceInWindow 'NewsPortal API' (Join-Path $root 'backend') 'php artisan serve --host=0.0.0.0 --port=8001'
}
if (!(Test-SchedulerRunning)) {
    Start-ServiceInWindow 'NewsPortal Scheduler' (Join-Path $root 'backend') 'php artisan schedule:work'
}
if (!(Test-PortInUse 5176)) {
    Start-ServiceInWindow 'NewsPortal Frontend' (Join-Path $root 'frontend') 'npm.cmd run dev -- --host 0.0.0.0 --port 5176'
}
if (!(Test-PortInUse 6002)) {
    Start-ServiceInWindow 'NewsPortal Signalling' (Join-Path $root 'signalling') '$env:PORT=6002; npm.cmd start'
}
if (!(Test-PortInUse 3001)) {
    Start-ServiceInWindow 'NewsPortal Public Site' (Join-Path $root 'public-site') 'php -S 0.0.0.0:3001'
}
Start-Process 'http://localhost:5176'
