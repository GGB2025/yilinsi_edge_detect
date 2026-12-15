param([Parameter(Mandatory=$true)][int]$Seed,[int]$Effort=3,[int]$Threads=8)
$ErrorActionPreference='Stop'
Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
$source='outflow_blackhat_ccl_fit_v2'
$variant='outflow_blackhat_ccl_fit_seed'+$Seed
$work='work_blackhat_ccl_fit_seed'+$Seed
if ((Test-Path $variant) -or (Test-Path $work)) {throw 'Expected fresh variant paths'}
New-Item -ItemType Directory -Path $variant,$work | Out-Null
$build=(Get-Content -Raw "$source/native_pnr_completion.json" | ConvertFrom-Json)
$argsList=[string[]]$build.arguments
for($i=0;$i -lt $argsList.Length;$i++){
 $argsList[$i]=$argsList[$i].Replace($source,$variant).Replace('work_blackhat_ccl_fit_v2',$work)
}
$argsList[[array]::IndexOf($argsList,'--seed')+1]=[string]$Seed
$argsList[[array]::IndexOf($argsList,'--placer_effort_level')+1]=[string]$Effort
$argsList[[array]::IndexOf($argsList,'--max_threads')+1]=[string]$Threads
foreach($name in @('ti60f225_oob.vdb','ti60f225_oob.interface.csv')){
 Copy-Item -LiteralPath "$source/$name" -Destination $variant
}
@{stage='pnr';started=(Get-Date -Format o);seed=$Seed;effort=$Effort;source=$source} | ConvertTo-Json | Set-Content "$variant/build_status.json"
$env:EFINITY_HOME='C:/Efinity/2025.1'
$pnr=Start-Process 'C:/Efinity/2025.1/bin/efx_pnr.exe' -WindowStyle Hidden -ArgumentList $argsList -RedirectStandardOutput "$variant/pnr_console.log" -RedirectStandardError "$variant/pnr_console.err" -PassThru
$processHandle=$pnr.Handle
$pnr.WaitForExit()
if($pnr.ExitCode -eq 0){
 & 'C:/Users/27047/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/python.exe' tools/check_timing.py $variant > "$variant/timing_gate_console.log"
 $phase=if($LASTEXITCODE -eq 0){'timing_passed'}else{'timing_failed'}
}else{$phase='pnr_failed'}
@{stage=$phase;finished=(Get-Date -Format o);seed=$Seed;effort=$Effort;source=$source;exit_code=$pnr.ExitCode} | ConvertTo-Json | Set-Content "$variant/build_status.json"
Write-Output $phase
