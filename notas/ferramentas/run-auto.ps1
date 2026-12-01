param(
    [string]$Name = 'auto',
    [int]$Minutes = 10,
    [string]$Exe = 'C:\dev\VIctory-forkport\target\diag\victory.exe',
    [string]$Keys = '',
    [switch]$NoCapture,
    [string]$CacheDir = '',
    [string]$SkipFile = 'C:\dev\pix\bvh-hashes.txt',
    [string]$LoopLimit = '1024',
    [switch]$NoDred,
    [string[]]$ExtraArgs = @()
)
# Runs the title unattended: presses Enter through the menus, stops after $Minutes.
$s = Split-Path -Parent $MyInvocation.MyCommand.Path
$old = 'C:\Users\RHUAN_~1\AppData\Local\Temp\claude\86f4d9b25733f26d\3e4c935a-5533-46ba-b631-b887bf8b45f5\scratchpad'
if (-not $Keys) { $Keys = (((3..36) | ForEach-Object { "$($_ * 5):Enter" }) + ((19..36) | ForEach-Object { "$($_ * 10):Enter" })) -join ',' }
$cap = "$s\cap-$Name"
Remove-Item -Recurse -Force $cap -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $cap | Out-Null
if (-not $CacheDir) { $CacheDir = "$old\cache-352" }
New-Item -ItemType Directory -Force $CacheDir | Out-Null
$env:VICTORY_CACHE_DIR = $CacheDir
if ($LoopLimit) { $env:VICTORY_SHADER_LOOP_LIMIT = $LoopLimit } else { Remove-Item Env:VICTORY_SHADER_LOOP_LIMIT -ErrorAction SilentlyContinue }
$env:VICTORY_NO_WATCHDOG = '1'
if ($NoDred) { Remove-Item Env:VICTORY_D3D12_DRED -ErrorAction SilentlyContinue } else { $env:VICTORY_D3D12_DRED = '1' }
if ($SkipFile) { $env:VICTORY_SKIP_PIPELINES = (Get-Content $SkipFile -Raw).Trim() } else { Remove-Item Env:VICTORY_SKIP_PIPELINES -ErrorAction SilentlyContinue }
$env:VICTORY_KEYS = $Keys
if (-not $NoCapture) {
    $env:VICTORY_CAPTURE = $cap
    $env:VICTORY_CAPTURE_AFTER_MESH = '30,90'
    $env:VICTORY_DUMP_TARGETS = '1'
}
$log = "$s\$Name.log"
$game = "$env:GTA6_DUMP\game_scarlett_master.exe"
$t0 = Get-Date
$p = Start-Process -FilePath $Exe -ArgumentList (@('run', "`"$game`"", '--execute') + $ExtraArgs) -RedirectStandardOutput "$log.out" -RedirectStandardError $log -PassThru -NoNewWindow
if (-not $p.WaitForExit($Minutes * 60 * 1000)) {
    # Close the window first so the title suspends and the pipeline library is saved.
    $null = $p.CloseMainWindow()
    if (-not $p.WaitForExit(90 * 1000)) {
        Stop-Process -Id $p.Id -Force
        "killed after $Minutes min (window close did not end it)"
    } else {
        "closed after $Minutes min"
    }
}
"exit=$($p.ExitCode) elapsed=$((Get-Date) - $t0)"
