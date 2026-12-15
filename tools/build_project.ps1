param([string]$BuildFolder='', [string]$WorkFolder='', [string]$PythonPath='C:/Users/27047/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/python.exe', [switch]$CheckOnly, [int]$Seed=5, [ValidateRange(1,4)][int]$PlacerEffort=2, [int]$MaxThreads=8)
$ErrorActionPreference='Stop'
$taskRoot=Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $taskRoot
if(-not $BuildFolder){$BuildFolder='outflow_build_'+(Get-Date -Format 'yyyyMMdd_HHmmss')}
if(-not $WorkFolder){$WorkFolder='work_'+$BuildFolder}
foreach($taskFolder in @($BuildFolder,$WorkFolder)){
 $taskResolved=[System.IO.Path]::GetFullPath((Join-Path $taskRoot $taskFolder))
 if(-not $taskResolved.StartsWith($taskRoot+[System.IO.Path]::DirectorySeparatorChar,[System.StringComparison]::OrdinalIgnoreCase)){throw 'Build/work path must stay inside the project'}
 if((Test-Path -LiteralPath $taskResolved) -and -not $CheckOnly){throw 'Use a fresh build/work folder'}
}
$taskPython=$PythonPath
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
function Hash-TaskFile([string]$Path) {
 $hashEngine=[System.Security.Cryptography.SHA256]::Create()
 try {[BitConverter]::ToString($hashEngine.ComputeHash([System.IO.File]::ReadAllBytes((Join-Path (Get-Location) $Path)))).Replace('-','')}
 finally {$hashEngine.Dispose()}
}
function Invoke-NativeStage([string]$Stage,[string]$Executable,[string[]]$Arguments) {
 @{stage=$Stage;started=(Get-Date -Format o)} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $BuildFolder 'build_status.json') -Encoding UTF8
 $native=Start-Process $Executable -WindowStyle Hidden -ArgumentList ($Arguments | ForEach-Object {'"'+$_.Replace('"','\"')+'"'}) -RedirectStandardOutput (Join-Path $BuildFolder ($Stage+'_console.log')) -RedirectStandardError (Join-Path $BuildFolder ($Stage+'_console.err')) -PassThru
 $nativeHandle=$native.Handle
 $native.WaitForExit()
 $nativeExit=$native.ExitCode
 if($null -eq $nativeExit){throw ($Stage+' native exit unavailable')}
 $log=Join-Path $BuildFolder ($Stage+'_complete.log')
 # Direct native tools emit their actual run to the redirected console. The
 # shared project log can still contain the previous interface stage.
 Copy-Item -LiteralPath (Join-Path $BuildFolder ($Stage+'_console.log')) -Destination $log
 @{pid=$native.Id;exit_code=$nativeExit;finished=(Get-Date -Format o);log_sha256=(Hash-TaskFile $log);arguments=$Arguments} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $BuildFolder ('native_'+$Stage+'_completion.json')) -Encoding UTF8
 if($nativeExit -ne 0){throw ($Stage+' native exit '+$nativeExit)}
}
try {
 & $taskPython tools/verify_project.py --inputs-only
 if($LASTEXITCODE -ne 0){throw 'Final project input verification failed'}
 if($CheckOnly){Write-Output 'PASS final project build prerequisites';exit 0}
 if(Test-Path -LiteralPath (Join-Path $BuildFolder 'native_map_completion.json')){throw 'Use a fresh build directory'}
 New-Item -ItemType Directory -Path $BuildFolder -Force | Out-Null
 New-Item -ItemType Directory -Path $WorkFolder -Force | Out-Null
 $env:EFINITY_HOME='C:/Efinity/2025.1'
 $mapArgs=@('--project','ti60f225_oob','--family','Titanium','--device','Ti60F225','--output-dir',$BuildFolder,'--I',(Join-Path $taskRoot 'ip/csi_rx_controller'),'--I',(Join-Path $taskRoot 'ip/dsi_tx'),'--project-xml',(Join-Path $taskRoot 'ti60f225_oob.xml'),'--binary-db',(Join-Path $BuildFolder 'ti60f225_oob.vdb'),'--root=ti60f225_oob_top','--veri_options=verilog_mode=sv_09,vhdl_mode=vhdl_2008','--I=rtl/ocr','--I=rtl/menu','--I=rtl/edge',('--work-dir='+$WorkFolder),('--write-efx-verilog='+$BuildFolder+'/ti60f225_oob.map.v'),'--I=ip/csi_rx_controller','--I=ip/dsi_tx')
 Invoke-NativeStage 'map' 'C:/Efinity/2025.1/bin/efx_map.exe' $mapArgs
 Remove-Item Env:EFINITY_HOME -ErrorAction SilentlyContinue
 @{stage='interface';started=(Get-Date -Format o)} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $BuildFolder 'build_status.json') -Encoding UTF8
 & 'C:/Efinity/2025.1/bin/efx_run.bat' ti60f225_oob --prj -f interface --output_dir $BuildFolder --work_dir $WorkFolder *> (Join-Path $BuildFolder 'interface_console.log')
 if($LASTEXITCODE -ne 0){throw 'Interface generation failed'}
 Copy-Item -LiteralPath (Join-Path $BuildFolder 'ti60f225_oob.log') -Destination (Join-Path $BuildFolder 'interface_complete.log')
 $env:EFINITY_HOME='C:/Efinity/2025.1'
 $pnrArgs=@('--circuit','ti60f225_oob','--family','Titanium','--device','Ti60F225','--operating_conditions','I3','--vdb_file',(Join-Path $BuildFolder 'ti60f225_oob.vdb'),'--use_vdb_file','on','--output_dir',$BuildFolder,'--work_dir',$WorkFolder,'--log_file',(Join-Path $BuildFolder 'ti60f225_oob.log'),'--place_file',(Join-Path $BuildFolder 'ti60f225_oob.place'),'--route_file',(Join-Path $BuildFolder 'ti60f225_oob.route'),'--sync_file',(Join-Path $BuildFolder 'ti60f225_oob.interface.csv'),'--sdc_file','constr/j7_menu.sdc','--seed',[string]$Seed,'--optimization_level','TIMING_3','--placer_effort_level',[string]$PlacerEffort,'--max_threads',[string]$MaxThreads,'--beneficial_skew','on','--print_critical_path','10','--generate_prevpr_netlist','on')
 @{seed=$Seed;placer_effort_level=$PlacerEffort;max_threads=$MaxThreads;beneficial_skew='on';flow='full map/interface/pack/place/route';source_manifest='doc/FINAL_RELEASE.json'} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $BuildFolder 'variant.json') -Encoding UTF8
 Invoke-NativeStage 'pnr' 'C:/Efinity/2025.1/bin/efx_pnr.exe' $pnrArgs
 & $taskPython tools/check_timing.py $BuildFolder *> (Join-Path $BuildFolder 'timing_gate_console.log')
 if($LASTEXITCODE -ne 0){throw 'Timing gate rejected; bit generation skipped'}
 Remove-Item Env:EFINITY_HOME -ErrorAction SilentlyContinue
 @{stage='pgm';started=(Get-Date -Format o)} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $BuildFolder 'build_status.json') -Encoding UTF8
 & 'C:/Efinity/2025.1/bin/efx_run.bat' ti60f225_oob --prj -f pgm --output_dir $BuildFolder --work_dir $WorkFolder *> (Join-Path $BuildFolder 'pgm_console.log')
 $pgmExit=$LASTEXITCODE
 @{exit_code=$pgmExit;finished=(Get-Date -Format o)} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $BuildFolder 'pgm_completion.json') -Encoding UTF8
 if($pgmExit -ne 0 -or !(Test-Path -LiteralPath (Join-Path $BuildFolder 'ti60f225_oob.bit')) -or !(Test-Path -LiteralPath (Join-Path $BuildFolder 'ti60f225_oob.hex'))){throw 'Bitstream generation failed'}
 @{stage='complete';finished=(Get-Date -Format o);hardware_verified=$false} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $BuildFolder 'build_status.json') -Encoding UTF8
}catch {
 $_ | Out-String | Set-Content -LiteralPath (Join-Path $BuildFolder 'build_error.txt') -Encoding UTF8
 @{stage='failed';finished=(Get-Date -Format o)} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $BuildFolder 'build_status.json') -Encoding UTF8
 exit 1
}










