#Requires -Version 5.1

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$rootDirectory = Split-Path -Parent $PSScriptRoot
$packagesConfig = Join-Path $rootDirectory 'packages.config'
$logsDirectory = Join-Path $rootDirectory 'logs'
$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$logPath = Join-Path $logsDirectory "setup-$timestamp-$PID.log"
$expectedPackages = @(
    'vlc'
    'adobereader'
    'temurin21jre'
    'anydesk.install'
    'linkus-desktop-client'
)
$powerSchemesKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
$lidCloseSubGroupGuid = '4f971e89-eebd-4455-a8de-9e59040e7347'
$lidCloseSettingGuid = '5ca83367-6e45-459f-a27b-476b1d01c936'

New-Item -ItemType Directory -Path $logsDirectory -Force | Out-Null

function Write-Log {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [ValidateSet('INFO', 'WARN', 'ERROR')]
        [string]$Level = 'INFO'
    )

    $line = '{0:yyyy-MM-dd HH:mm:ss} [{1}] {2}' -f (Get-Date), $Level, $Message
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8

    $color = switch ($Level) {
        'WARN' { 'Yellow' }
        'ERROR' { 'Red' }
        default { 'Gray' }
    }

    Write-Host $line -ForegroundColor $color
}

function Assert-Preconditions {
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
        throw 'This setup only supports Windows.'
    }

    if (-not [Environment]::Is64BitOperatingSystem) {
        throw 'This setup only supports 64-bit Windows 11.'
    }

    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Administrator privileges are required.'
    }

    $operatingSystem = Get-CimInstance -ClassName Win32_OperatingSystem
    if ([int]$operatingSystem.ProductType -ne 1 -or [int]$operatingSystem.BuildNumber -lt 22000) {
        throw "Unsupported operating system: $($operatingSystem.Caption) build $($operatingSystem.BuildNumber). Windows 11 is required."
    }

    Write-Log "Detected $($operatingSystem.Caption) build $($operatingSystem.BuildNumber)."
}

function Assert-PackagesConfig {
    if (-not (Test-Path -LiteralPath $packagesConfig -PathType Leaf)) {
        throw "Package manifest not found: $packagesConfig"
    }

    [xml]$document = Get-Content -LiteralPath $packagesConfig -Raw
    if ($document.DocumentElement.Name -cne 'packages') {
        throw 'The package manifest root element must be <packages>.'
    }

    $packageNodes = @($document.packages.package)
    if ($packageNodes.Count -ne $expectedPackages.Count) {
        throw "The package manifest must contain exactly $($expectedPackages.Count) packages."
    }

    for ($index = 0; $index -lt $expectedPackages.Count; $index++) {
        $node = $packageNodes[$index]
        if ([string]$node.id -cne $expectedPackages[$index]) {
            throw "Unexpected package at position $($index + 1): '$($node.id)'."
        }

        foreach ($attribute in $node.Attributes) {
            if ($attribute.Name -cne 'id') {
                throw "Package '$($node.id)' contains unsupported attribute '$($attribute.Name)'."
            }
        }
    }

    Write-Log "Validated package manifest: $($expectedPackages -join ', ')."
}

function Format-LidCloseAction {
    param(
        [AllowNull()]
        [object]$Value
    )

    if ($null -eq $Value) {
        return 'not configured (Windows default)'
    }

    switch ([int]$Value) {
        0 { return 'Do nothing' }
        1 { return 'Sleep' }
        2 { return 'Hibernate' }
        3 { return 'Shut down' }
        default { return "unknown value $Value" }
    }
}

function Get-ActivePowerSchemeGuid {
    try {
        $property = Get-ItemProperty -LiteralPath $powerSchemesKey -Name 'ActivePowerScheme' -ErrorAction Stop
    }
    catch {
        throw 'The active power scheme could not be read from the registry.'
    }

    $schemeGuid = ([string]$property.ActivePowerScheme).Trim()
    if ($schemeGuid -notmatch '^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$') {
        throw "Unexpected active power scheme identifier: '$schemeGuid'."
    }

    return $schemeGuid
}

function Get-LidCloseActionOnAcPower {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SchemeGuid
    )

    $settingKey = '{0}\{1}\{2}\{3}' -f $powerSchemesKey, $SchemeGuid, $lidCloseSubGroupGuid, $lidCloseSettingGuid
    if (-not (Test-Path -LiteralPath $settingKey)) {
        return $null
    }

    $property = Get-ItemProperty -LiteralPath $settingKey -Name 'ACSettingIndex' -ErrorAction SilentlyContinue
    if ($null -eq $property) {
        return $null
    }

    return [int]$property.ACSettingIndex
}

function Invoke-PowerCfg {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    $powerCfgExecutable = Join-Path $env:SystemRoot 'System32\powercfg.exe'
    if (-not (Test-Path -LiteralPath $powerCfgExecutable -PathType Leaf)) {
        throw "powercfg.exe was not found: $powerCfgExecutable"
    }

    Write-Log ('Running: powercfg.exe {0}' -f ($Arguments -join ' '))
    $output = & $powerCfgExecutable @Arguments 2>&1
    $exitCode = [int]$LASTEXITCODE

    foreach ($line in @($output)) {
        $text = ([string]$line).Trim()
        if (-not [string]::IsNullOrWhiteSpace($text)) {
            Write-Log "powercfg: $text"
        }
    }

    if ($exitCode -ne 0) {
        throw ('powercfg.exe {0} failed with exit code {1}.' -f $Arguments[0], $exitCode)
    }
}

function Test-LaptopComputer {
    $battery = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue
    return ($null -ne $battery)
}

function Set-LidCloseActionOnAcPower {
    if (-not (Test-LaptopComputer)) {
        Write-Log 'No battery detected: the computer has no lid, the lid-close action is left untouched.'
        return
    }

    $schemeGuid = Get-ActivePowerSchemeGuid
    $currentValue = Get-LidCloseActionOnAcPower -SchemeGuid $schemeGuid

    if ($currentValue -eq 0) {
        Write-Log "Lid close action on AC power is already 'Do nothing'."
        return
    }

    Write-Log ("Lid close action on AC power is currently '{0}'. Applying 'Do nothing'." -f (Format-LidCloseAction -Value $currentValue))

    Invoke-PowerCfg -Arguments @('/setacvalueindex', $schemeGuid, 'SUB_BUTTONS', 'LIDACTION', '0')
    Invoke-PowerCfg -Arguments @('/setactive', $schemeGuid)

    $updatedValue = Get-LidCloseActionOnAcPower -SchemeGuid $schemeGuid
    if ($updatedValue -ne 0) {
        throw ("The lid close action on AC power could not be applied. Current value: '{0}'." -f (Format-LidCloseAction -Value $updatedValue))
    }

    Write-Log "Lid close action on AC power is now 'Do nothing'. The battery (DC) action is unchanged."
}

function Get-ChocolateyPath {
    $candidates = New-Object System.Collections.Generic.List[string]
    $command = Get-Command choco.exe -ErrorAction SilentlyContinue

    if ($null -ne $command) {
        $candidates.Add($command.Source)
    }

    if (-not [string]::IsNullOrWhiteSpace($env:ChocolateyInstall)) {
        $candidates.Add((Join-Path $env:ChocolateyInstall 'bin\choco.exe'))
    }

    $candidates.Add((Join-Path $env:ProgramData 'chocolatey\bin\choco.exe'))

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return $candidate
        }
    }

    return $null
}

function Install-Chocolatey {
    $installerUrl = 'https://community.chocolatey.org/install.ps1'
    $temporaryInstaller = Join-Path ([IO.Path]::GetTempPath()) "chocolatey-install-$PID.ps1"

    Write-Log "Chocolatey was not found. Downloading the official installer from $installerUrl."

    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
        Invoke-WebRequest -Uri $installerUrl -UseBasicParsing -OutFile $temporaryInstaller

        if ((Get-Item -LiteralPath $temporaryInstaller).Length -eq 0) {
            throw 'The downloaded Chocolatey installer is empty.'
        }

        $powershellExecutable = Join-Path $PSHOME 'powershell.exe'
        $arguments = @(
            '-NoProfile'
            '-ExecutionPolicy'
            'Bypass'
            '-File'
            ('"{0}"' -f $temporaryInstaller)
        )

        $process = Start-Process -FilePath $powershellExecutable -ArgumentList $arguments -Wait -PassThru
        if ($process.ExitCode -ne 0) {
            throw "The Chocolatey installer exited with code $($process.ExitCode)."
        }
    }
    finally {
        Remove-Item -LiteralPath $temporaryInstaller -Force -ErrorAction SilentlyContinue
    }

    $chocolateyPath = Get-ChocolateyPath
    if ([string]::IsNullOrWhiteSpace($chocolateyPath)) {
        throw 'Chocolatey installation completed, but choco.exe was not found.'
    }

    Write-Log "Chocolatey installed at $chocolateyPath."
    return $chocolateyPath
}

function Install-Packages {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ChocolateyPath
    )

    foreach ($package in $expectedPackages) {
        $packageLogName = 'chocolatey-{0}-{1}-{2}.log' -f $package.Replace('.', '-'), $timestamp, $PID
        $packageLogPath = Join-Path $logsDirectory $packageLogName

        Write-Log "Installing package '$package'."
        Write-Log "Chocolatey log for '$package': $packageLogPath"

        $arguments = @(
            'install'
            $package
            '--yes'
            '--execution-timeout=900'
            '--use-package-exit-codes'
            "--log-file=$packageLogPath"
        )

        & $ChocolateyPath @arguments
        $exitCode = [int]$LASTEXITCODE

        switch ($exitCode) {
            0 {
                Write-Log "Package '$package' completed successfully."
            }
            1641 {
                Write-Log -Level 'WARN' -Message "Package '$package' reported that a restart was initiated. No additional restart will be requested by this setup."
                return 3010
            }
            3010 {
                Write-Log -Level 'WARN' -Message "Package '$package' requires a manual restart."
                return 3010
            }
            default {
                throw "Package '$package' failed with Chocolatey exit code $exitCode."
            }
        }
    }

    Write-Log 'All Chocolatey packages completed successfully.'
    return 0
}

Write-Log 'Windows 11 software setup started.'
Write-Log "Log file: $logPath"

try {
    Assert-Preconditions
    Assert-PackagesConfig
}
catch {
    Write-Log -Level 'ERROR' -Message $_.Exception.Message
    exit 10
}

try {
    $chocolateyPath = Get-ChocolateyPath
    if ([string]::IsNullOrWhiteSpace($chocolateyPath)) {
        $chocolateyPath = Install-Chocolatey
    }
    else {
        Write-Log "Using Chocolatey at $chocolateyPath."
    }
}
catch {
    Write-Log -Level 'ERROR' -Message $_.Exception.Message
    exit 20
}

try {
    $installExitCode = Install-Packages -ChocolateyPath $chocolateyPath
}
catch {
    Write-Log -Level 'ERROR' -Message $_.Exception.Message
    exit 30
}

try {
    Set-LidCloseActionOnAcPower
}
catch {
    Write-Log -Level 'ERROR' -Message $_.Exception.Message
    exit 40
}

if ($installExitCode -eq 3010) {
    Write-Log -Level 'WARN' -Message 'Setup completed. Restart Windows manually when convenient.'
    exit 3010
}

Write-Log 'Setup completed successfully.'
exit 0
