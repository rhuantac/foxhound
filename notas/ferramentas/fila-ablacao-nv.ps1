# Fila de rodadas (Series S, uma por vez): o build do nvidia1 com um grupo das opções do launcher deles desligado por
# rodada (valor vazio = opção não passada = o padrão do código), e o nosso fork-ours com VICTORY_LEVELS_ON_DEMAND=0.
# Os logs do build deles saem em %LOCALAPPDATA%\victory\logs\victory-nvidia-*.log; o resumo vai para fila-ablacao-nv.txt.
param([int]$Minutes = 10)
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$out = Join-Path $here 'fila-ablacao-nv.txt'
function Wait-NoGame { while (Get-Process victory -ErrorAction SilentlyContinue) { Start-Sleep 5 }; Start-Sleep 5 }
$runs = [ordered]@{
    'sem-thin'      = "VICTORY_THIN=''"
    'sem-heap-sync' = "VICTORY_HEAP_SYNC_FIRST='';VICTORY_SYNC_IN_PLACE='';VICTORY_SPANS_QUICK='';VICTORY_SYNC_FINE='';VICTORY_HEAP_SYNC_AT_SUBMIT=''"
    'sem-texturas'  = "VICTORY_LEVELS_ON_DEMAND='';VICTORY_TEXTURE_POOL='';VICTORY_UPLOAD_AHEAD='';VICTORY_PRELUDE_UPLOADS='';VICTORY_SHOW_NEW_LATER=''"
    'sem-leave-out' = "VICTORY_LEAVE_OUT='';VICTORY_EARLY_DEPTH=''"
    'sem-envio'     = "VICTORY_JOIN_PARTS='';VICTORY_RELAY_COPY='';VICTORY_CARD_STEPS='';VICTORY_CARD_AWAKE='';VICTORY_MAP_THREADS='';VICTORY_SHOW_AFTER='';VICTORY_SOFT_VIEWS=''"
}
foreach ($name in $runs.Keys) {
    Wait-NoGame
    $before = Get-Date
    $r = & (Join-Path $here 'run-nv.ps1') -Minutes $Minutes -SeriesS -More $runs[$name]
    $log = Get-ChildItem (Join-Path $env:LOCALAPPDATA 'victory\logs') -Filter 'victory-nvidia-*.log' | Where-Object { $_.LastWriteTime -ge $before } | Sort-Object LastWriteTime | Select-Object -Last 1 -ExpandProperty FullName
    Add-Content -LiteralPath $out -Value "$name`t$log`t$(($r | Out-String).Trim() -replace '\s+', ' ')"
}
# O nosso, só com a opção de textura deles.
Wait-NoGame
$env:VICTORY_LEVELS_ON_DEMAND = '0'
$r = & (Join-Path $here 'run-ours.ps1') -Name 'ours-s-niveis' -Minutes $Minutes -SeriesS
Remove-Item Env:VICTORY_LEVELS_ON_DEMAND
Add-Content -LiteralPath $out -Value "ours-s-niveis`t$(Join-Path $here 'ours-s-niveis.log')`t$(($r | Out-String).Trim() -replace '\s+', ' ')"
'fila terminada'
