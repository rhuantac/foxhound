param(
    [string]$Name,
    [string]$Extra = '',   # "A=1;B=2"
    [int]$Minutes = 13,
    [string]$Exe = 'C:\dev\VIctory-forkport\target\diag\victory.exe',
    [string[]]$ExtraArgs = @(),
    [string]$SkipFile = '',   # arquivo com hashes de pipeline a pular (VICTORY_SKIP_PIPELINES); vazio = nenhum
    [switch]$Dred,   # liga VICTORY_D3D12_DRED (custa 50-90 ms por frame; so para rodadas de diagnostico)
    [string]$CacheDir = 'C:\dev\victory-cache-fork'   # outro diretorio para tradutor modificado, sem estragar o cache do usuario
)
$s = Split-Path -Parent $MyInvocation.MyCommand.Path
$common = @{
    VICTORY_KEYS_UNTIL_WORLD = '1'; VICTORY_DRIVER_WATCH = '0'; VICTORY_SCENE_FRAME_CLOCK = '4'
    VICTORY_NO_WATCHDOG = '1'; VICTORY_POOL_WATCH = '5'
}
$ext = @{}
foreach ($kv in ($Extra -split ';' | Where-Object { $_ })) { $k, $v = $kv -split '=', 2; $ext[$k] = $v }
$all = @{}; foreach ($k in $common.Keys) { $all[$k] = $common[$k] }; foreach ($k in $ext.Keys) { $all[$k] = $ext[$k] }
foreach ($k in $all.Keys) { Set-Item -Path "Env:$k" -Value $all[$k] }
"env: " + (($all.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ' ')
$keys = ((3..80) | ForEach-Object { "$($_ * 5):Enter" }) -join ','
# A clean measurement needs a quiet machine: wait (up to 20 min) for compilers and test binaries to finish,
# then record every 10 s what else was busy during the run in <Name>.busy.
$noise = { @(Get-Process cargo, rustc, link, 'victory_*' -ErrorAction SilentlyContinue).Count }
$waited = 0
while ((& $noise) -gt 0 -and $waited -lt 1200) { Start-Sleep 15; $waited += 15 }
"waited $waited s for a quiet machine; noisy processes now: $(& $noise)"
$busy = "$s\$Name.busy"
Remove-Item $busy -ErrorAction SilentlyContinue
$watch = Start-Job -ArgumentList $busy -ScriptBlock {
    param($busy)
    while ($true) {
        $p = @(Get-Process cargo, rustc, link, 'victory_*' -ErrorAction SilentlyContinue | ForEach-Object { $_.Name } | Sort-Object -Unique)
        if ($p.Count) { Add-Content $busy "$(Get-Date -Format o) $($p -join ',')" }
        Start-Sleep 10
    }
}
try {
    & "$s\run-auto.ps1" -Name $Name -Minutes $Minutes -Exe $Exe -NoDred:(-not $Dred) -ExtraArgs $ExtraArgs `
        -CacheDir $CacheDir -SkipFile $SkipFile -LoopLimit '' -NoCapture -Keys $keys
} finally {
    Stop-Job $watch -ErrorAction SilentlyContinue; Remove-Job $watch -Force -ErrorAction SilentlyContinue
    if (Test-Path $busy) { "NOISY RUN: $((Get-Content $busy).Count) samples with other work, see $busy" } else { "quiet run" }
    foreach ($k in $all.Keys) { Remove-Item -Path "Env:$k" -ErrorAction SilentlyContinue }
    foreach ($k in 'VICTORY_KEYS','VICTORY_CACHE_DIR','VICTORY_D3D12_DRED') { Remove-Item -Path "Env:$k" -ErrorAction SilentlyContinue }
}
