# Rodada automática do nosso fork-ours com as mesmas opções do jogar-gta6.ps1 (Series X) ou do
# jogar-gta6-series-s.ps1 (-SeriesS), com Enter automático pelos menus (as mesmas teclas do run-nv.ps1).
# Fecha o jogo depois de -Minutes. O log (stderr) sai em notas-gta6\ferramentas\<Name>.log.
#   .\run-ours.ps1 -Name ours-x -Minutes 12
#   .\run-ours.ps1 -Name ours-s -Minutes 12 -SeriesS
param([string]$Name = 'ours', [int]$Minutes = 12, [switch]$SeriesS)
if (Get-Process victory -ErrorAction SilentlyContinue) { 'victory.exe já está rodando: nada feito'; return }
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$play = if ($SeriesS) { 'C:\dev\VIctory\jogar-gta6-series-s.ps1' } else { 'C:\dev\VIctory\jogar-gta6.ps1' }
$keys = (((3..36) | ForEach-Object { "$($_ * 5):Enter" }) + ((19..36) | ForEach-Object { "$($_ * 10):Enter" })) -join ','
$log = Join-Path $here "$Name.log"
# O script de jogar, sem a linha que limpa VICTORY_KEYS e com o exe iniciado por Start-Process (log e tempo limite).
$lines = Get-Content -LiteralPath $play | Where-Object { $_ -notmatch '^\s*Remove-Item Env:VICTORY_KEYS' }
$launch = $lines | Where-Object { $_ -match "^\s*& '([^']+victory\.exe)' (.+)$" } | Select-Object -Last 1
if ($launch -notmatch "^\s*& '([^']+victory\.exe)' (.+)$") { "não achei a linha que inicia o victory.exe em $play"; return }
$exe = $Matches[1]; $argLine = $Matches[2] -replace "'", '"'
$body = ($lines | Where-Object { $_ -ne $launch }) -join "`r`n"
$tmp = Join-Path $env:TEMP "run-ours-$Name.ps1"
Set-Content -LiteralPath $tmp -Encoding utf8 -Value ($body + "`r`n" + @"
`$env:VICTORY_KEYS = '$keys'
`$env:VICTORY_KEYS_UNTIL_WORLD = '1'
Remove-Item Env:VICTORY_D3D12_DRED -ErrorAction SilentlyContinue
`$p = Start-Process -FilePath '$exe' -ArgumentList '$argLine' -RedirectStandardOutput '$log.out' -RedirectStandardError '$log' -PassThru -NoNewWindow
`$p.WaitForExit()
"@)
$t0 = Get-Date
$ps = Start-Process powershell -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $tmp) -PassThru -WindowStyle Minimized
$v = $null
for ($i = 0; $i -lt 120 -and -not $v; $i++) { Start-Sleep 1; $v = Get-Process victory -ErrorAction SilentlyContinue | Where-Object { $_.StartTime -ge $t0 } | Select-Object -First 1 }
if (-not $v) { 'victory.exe não iniciou em 2 min'; return }
"victory.exe pid=$($v.Id)"
if (-not $v.WaitForExit($Minutes * 60 * 1000)) {
    # Fecha a janela primeiro, para o jogo suspender e a biblioteca de pipelines ser salva.
    $null = $v.CloseMainWindow()
    if (-not $v.WaitForExit(90 * 1000)) { Stop-Process -Id $v.Id -Force; "morto depois de $Minutes min" } else { "fechado depois de $Minutes min" }
}
$null = $ps.WaitForExit(30 * 1000)
"elapsed=$((Get-Date) - $t0)"
$log
