param([string]$Out, [int]$Seconds = 900)
# Amostra a cada segundo contadores do sistema (nomes de classe WMI nao mudam com o idioma do Windows).
"time,pages_in_s,avail_mb,commit_gb,disk_pct,disk_queue,disk_read_mb_s,pf_s,ws_gb" | Set-Content -Encoding utf8 $Out
$end = (Get-Date).AddSeconds($Seconds)
while ((Get-Date) -lt $end) {
    $m = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory
    $d = Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'"
    $p = Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -Filter "Name='victory'"
    $line = '{0},{1},{2},{3:F1},{4},{5},{6:F1},{7},{8:F1}' -f (Get-Date -Format o), $m.PagesInputPersec, $m.AvailableMBytes, ($m.CommittedBytes / 1GB), $d.PercentDiskTime, $d.CurrentDiskQueueLength, ($d.DiskReadBytesPersec / 1MB), $p.PageFaultsPersec, ($p.WorkingSet / 1GB)
    Add-Content -Encoding utf8 $Out $line
    Start-Sleep -Milliseconds 800
}
