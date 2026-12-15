param(
 [string]$VivadoBin='C:/Xilinx/Vivado/2018.3/bin',
 [string]$PythonPath='C:/Users/27047/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/python.exe'
)
$ErrorActionPreference='Stop'
& $PythonPath (Join-Path $PSScriptRoot 'make_vision_fixtures.py')
if($LASTEXITCODE -ne 0){throw 'Unable to generate image fixtures'}
$caseSpecs=@(
 @{Name='vision_ocr';Sources=@('../../rtl/edge/shape_foreground_pipeline.v','../../rtl/ocr/clip_digit_scanner.v','../vision_ocr_tb.sv')},
 @{Name='vision_shape';Sources=@('../../rtl/shape/edge_shape_detector.v','../vision_shape_tb.sv')}
)
foreach($caseSpec in $caseSpecs){
 $caseDir=Join-Path $PSScriptRoot ($caseSpec.Name+'_work')
 New-Item -ItemType Directory -Path $caseDir -Force | Out-Null
 Push-Location -LiteralPath $caseDir
 try {
  $sources=$caseSpec.Sources
  & (Join-Path $VivadoBin 'xvlog.bat') -sv -i ../../rtl/edge -i ../../rtl/ocr @sources
  if($LASTEXITCODE -ne 0){throw 'RTL analysis failed'}
  & (Join-Path $VivadoBin 'xelab.bat') ($caseSpec.Name+'_tb') -s $caseSpec.Name -mt 2 -timescale 1ns/1ps
  if($LASTEXITCODE -ne 0){throw 'RTL elaboration failed'}
  & (Join-Path $VivadoBin 'xsim.bat') $caseSpec.Name -runall
  if($LASTEXITCODE -ne 0 -or !(Select-String -Path xsim.log -Pattern '^PASS ' -Quiet)){throw 'RTL simulation failed'}
 } finally {Pop-Location}
}
