# Local checks before a push: the same as .github/workflows/ci.yml, plus the addon tests.
# Usage:  powershell -ExecutionPolicy Bypass -File tools\check.ps1
# Needs Lua 5.1 (lua5.1, luac5.1) and Go in the PATH. Exit code 0 = everything passed.
$root = Split-Path -Parent $PSScriptRoot

# an editor started before the installation does not know the new PATH yet
$env:Path += ';' + [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + [Environment]::GetEnvironmentVariable('Path', 'Machine')
$missing = 'luac5.1', 'lua5.1', 'go' | Where-Object { -not (Get-Command $_ -ErrorAction SilentlyContinue) }
if ($missing) {
    Write-Host "Not found: $($missing -join ', ')" -ForegroundColor Red
    exit 2
}

$checks = [ordered]@{
    'Lua syntax' = {
        param($root)
        Set-Location $root
        $bad = 0
        Get-Content TheGuildRegistrar.toc | Where-Object { $_ -match '^[A-Za-z].*\.lua\s*$' } | ForEach-Object {
            luac5.1 -p $_.Trim()
            if ($LASTEXITCODE -ne 0) { $bad++ }
        }
        "exit=$bad"
    }
    'Addon tests' = { param($root) Set-Location $root; lua5.1 tools/tests/run.lua; "exit=$LASTEXITCODE" }
    'Go vet' = { param($root) Set-Location "$root\peasant"; go vet ./...; "exit=$LASTEXITCODE" }
    'Go test' = { param($root) Set-Location "$root\peasant"; go test ./...; "exit=$LASTEXITCODE" }
}

# all checks are independent: run them at the same time
$jobs = foreach ($name in $checks.Keys) { Start-Job -Name $name -ScriptBlock $checks[$name] -ArgumentList $root }
$failed = 0
foreach ($job in $jobs) {
    $out = @($job | Wait-Job | Receive-Job 2>&1 | ForEach-Object { "$_" })
    if ($out -contains 'exit=0') {
        Write-Host "[ OK ] $($job.Name)" -ForegroundColor Green
    } else {
        $failed++
        Write-Host "[FAIL] $($job.Name)" -ForegroundColor Red
        $out | Where-Object { $_ -notmatch '^(exit=|  ok )' } | ForEach-Object { Write-Host "       $_" }
    }
}
$jobs | Remove-Job
if ($failed) { Write-Host "$failed check(s) failed - do not push." -ForegroundColor Red; exit 1 }
Write-Host 'All checks passed.' -ForegroundColor Green
exit 0
