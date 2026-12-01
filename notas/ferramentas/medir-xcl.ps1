# Uma rodada do XCL (C:\dev\xcl-nvidia, branch do PR #2057) no GTA VI, sem ninguém no controle.
# Aperta A a cada 5 s até -PressUntil, encerra sozinho depois de -Seconds (XCL_RUN_SECONDS),
# copia o xcl.log para <Name>.xcl.log aqui e lista as linhas de fps.
# Como o speedrun.ps1, espera a máquina ficar quieta e grava <Name>.busy se houver trabalho de fora.
param(
    [string]$Name,
    [int]$Seconds = 600,
    [int]$PressUntil = 150,
    [string]$Extra = '',   # "A=1;B=2"
    [string]$Exe = 'C:\dev\xcl-nvidia\target\release\xcl.exe',
    [string]$Game = $env:GTA6_DUMP
)
$s = Split-Path -Parent $MyInvocation.MyCommand.Path
# As chaves que o autor do PR #2057 usou nas rodadas dele (RTX 5090).
$common = @{
    XCL_NETWORK = '0'; XCL_RUN_SECONDS = "$Seconds"; XCL_ACTIVITY = '1'
    XCL_DIRECT_DXIL = '1'; XCL_HEAP_WINDOWS = '1'; XCL_UMA_SHADOW = '1'
    XCL_COHERENT_HEAPS = 'sparse:16'; XCL_LOOK_SKIP = '1'
    XCL_PRESS_A_AT = ((3..[int]($PressUntil / 5)) | ForEach-Object { $_ * 5 }) -join ','
}
$ext = @{}
foreach ($kv in ($Extra -split ';' | Where-Object { $_ })) { $k, $v = $kv -split '=', 2; $ext[$k] = $v }
$all = @{}; foreach ($k in $common.Keys) { $all[$k] = $common[$k] }; foreach ($k in $ext.Keys) { $all[$k] = $ext[$k] }
foreach ($k in $all.Keys) { Set-Item -Path "Env:$k" -Value $all[$k] }
"env: " + (($all.GetEnumerator() | Where-Object Name -ne 'XCL_PRESS_A_AT' | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ' ')
$noise = { @(Get-Process cargo, rustc, link, victory -ErrorAction SilentlyContinue).Count }
$waited = 0
while ((& $noise) -gt 0 -and $waited -lt 1200) { Start-Sleep 15; $waited += 15 }
"waited $waited s for a quiet machine; noisy processes now: $(& $noise)"
$busy = "$s\$Name.busy"
Remove-Item $busy -ErrorAction SilentlyContinue
$watch = Start-Job -ArgumentList $busy -ScriptBlock {
    param($busy)
    while ($true) {
        $p = @(Get-Process cargo, rustc, link, victory -ErrorAction SilentlyContinue | ForEach-Object { $_.Name } | Sort-Object -Unique)
        if ($p.Count) { Add-Content $busy "$(Get-Date -Format o) $($p -join ',')" }
        Start-Sleep 10
    }
}
$start = Get-Date
try {
    & $Exe run $Game *> "$s\$Name.xcl.out"
    "xcl exit code $LASTEXITCODE after $([int]((Get-Date) - $start).TotalSeconds) s"
} finally {
    Stop-Job $watch -ErrorAction SilentlyContinue; Remove-Job $watch -Force -ErrorAction SilentlyContinue
    if (Test-Path $busy) { "NOISY RUN: $((Get-Content $busy).Count) samples with other work, see $busy" } else { "quiet run" }
    foreach ($k in $all.Keys) { Remove-Item -Path "Env:$k" -ErrorAction SilentlyContinue }
}
$log = Get-ChildItem "$env:LOCALAPPDATA\XCL\*\logs\xcl.log" -ErrorAction SilentlyContinue |
    Where-Object LastWriteTime -gt $start | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($log) {
    Copy-Item $log.FullName "$s\$Name.xcl.log"
    $rep = Join-Path $log.DirectoryName 'report.json'
    if (Test-Path $rep) { Copy-Item $rep "$s\$Name.report.json" }
    "log: $s\$Name.xcl.log"
    Select-String -Path "$s\$Name.xcl.log" -Pattern 'frames presented|XCL_RUN_SECONDS|device removed|DEVICE_HUNG|panic' | Select-Object -Last 40 | ForEach-Object { $_.Line }
} else { "no xcl.log written after $start" }
