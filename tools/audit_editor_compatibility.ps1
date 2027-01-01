# Run in PowerShell 7 from an imported project root. Test the real scripts without adding annotations.
param([string]$Godot = "Godot_v4.8-stable_win64_console.exe")
$ErrorActionPreference = 'Stop'
if (!(Test-Path tools/editor_compatibility.gd) -or !(Test-Path .godot/global_script_class_cache.cfg)) {
    throw "Import the project first and run from its root."
}
$dst = New-Item -ItemType Directory -Path (Join-Path .godot ("editor-audit-" + [guid]::NewGuid()))
Write-Host "Audit logs in $($dst.FullName)"

function Invoke-CompatibilityCheck([string]$Name, [string]$Project, [string[]]$Options) {
    $log = Join-Path $dst.FullName "$Name.log"
    & $Godot --headless --path $Project --log-file $log @Options *> $null
    $code = $LASTEXITCODE
    $lines = Get-Content -LiteralPath $log
    # A failed GDScript call can return an empty validation result and exit zero.
    $errors = $lines -match 'SCRIPT ERROR:|^ERROR:' | Where-Object { $_ -notmatch 'RID allocations .* leaked at exit' }
    if ($code -ne 0 -or $errors) { throw "$Name failed. See $log" }
    if ($Name -eq 'import') { return }
    $expected = if ($Name -eq 'editor') { 'true' } else { 'false' }
    if ("AUDIT editor=$expected" -notin $lines -or !($lines -match '^AUDIT rows=.* issues=0 samples=true$')) {
        throw "Incomplete $Name probe. See $log"
    }
    return ($lines -match '^AUDIT (?!editor=)') -join "`n"
}

$probe = @('--script','tools/editor_compatibility.gd')
$control = Invoke-CompatibilityCheck runtime . $probe
Invoke-CompatibilityCheck import . @('--editor','--import','--quit')
$editor = Invoke-CompatibilityCheck editor . (@('--editor','--quit') + $probe)
if ($control -cne $editor) { throw "Runtime and editor results differ. Compare runtime.log and editor.log." }
Write-Host $editor
