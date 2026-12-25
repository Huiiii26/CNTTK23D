param(
    [ValidateSet('B2','B4','B6','B7','PT1','PT2','PT3','PT4','HTTP')]
    [string]$Ca = 'PT2',
    [switch]$NoClear
)
$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    $log = Join-Path $PSScriptRoot "minh-chung/$Ca.txt"
    if (-not (Test-Path -LiteralPath $log)) { throw "Khong tim thay $log" }
    if (-not $NoClear) { Clear-Host }
    Write-Host "BAI7 | $Ca | DUONG QUOC HUY"
    Write-Host 'MSSV: dtc245200173'
    Write-Host "WORKDIR: $((Get-Location).Path)"
    Write-Host 'PS> git rev-parse --short HEAD'
    $commit = git rev-parse --short HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Khong doc duoc commit' }
    Write-Host "COMMIT: $commit"
    Write-Host "PS> Hien thi nhat ky da luu: minh-chung/$Ca.txt"
    $lines = @(Get-Content -LiteralPath $log)
    $marker = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^--- Nhat ky ') { $marker = $i; break }
    }
    if ($marker -ge 0) {
        if ($marker + 1 -lt $lines.Count) { $lines | Select-Object -Skip ($marker + 1) }
    } else {
        $lines
    }
} finally {
    Pop-Location
}
