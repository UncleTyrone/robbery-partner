# Validate, run the offline tests, and copy the script into the workspace builds folder.
$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$ViseManage = Join-Path $ProjectRoot '..\..\sources\VISE\scripts\vise-manage.py'
$ViseRepo = Join-Path $ProjectRoot '..\..\sources\VISE'
$Script = Join-Path $ProjectRoot 'robbery_partner.luau'
$Out = Join-Path $ProjectRoot '..\..\builds\robbery-partner'

python (Join-Path $PSScriptRoot 'check_script.py')
if ($LASTEXITCODE -ne 0) { throw 'script check failed' }
python $ViseManage validate $Script --strict --repo $ViseRepo
if ($LASTEXITCODE -ne 0) { throw 'validate failed' }
python $ViseManage test $ProjectRoot --repo $ViseRepo
if ($LASTEXITCODE -ne 0) { throw 'tests failed' }

New-Item -ItemType Directory -Force $Out | Out-Null
Copy-Item $Script (Join-Path $Out 'robbery_partner.luau') -Force
Write-Host "Output: $((Resolve-Path $Out).Path)" -ForegroundColor Green
