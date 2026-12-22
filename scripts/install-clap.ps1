# Copies a built .clap into the system-wide CLAP folder that DAWs scan:
#   C:\Program Files\Common Files\CLAP
# Runs after every CLAP build (turn off with -DMODLANES_INSTALL_CLAP=OFF). The folder
# needs admin rights, so Windows asks for permission when the file has changed.
param(
    [Parameter(Mandatory)] [string] $Source,
    [switch] $Elevated
)

$ErrorActionPreference = 'Stop'
$common = if ($env:CommonProgramW6432) { $env:CommonProgramW6432 } else { $env:CommonProgramFiles }
$folder = Join-Path $common 'CLAP'
$target = Join-Path $folder (Split-Path -Leaf $Source)

function Test-Installed {
    (Test-Path -LiteralPath $target) -and
        (Get-FileHash -LiteralPath $target).Hash -eq (Get-FileHash -LiteralPath $Source).Hash
}

function Copy-Plugin {
    New-Item -ItemType Directory -Force $folder | Out-Null
    Copy-Item -LiteralPath $Source -Destination $target -Force
}

if ($Elevated) {
    try { Copy-Plugin; exit 0 } catch { exit 1 }
}

if (-not (Test-Installed)) {
    try { Copy-Plugin }
    catch {
        try {
            $arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Source `"$Source`" -Elevated"
            Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -Wait -ArgumentList $arguments
        }
        catch { } # permission declined; reported below
    }
}

if (-not (Test-Installed)) {
    # A warning, so the build itself still succeeds.
    Write-Host "install-clap : warning : $target was not updated. Approve the Windows prompt, and close the DAW if it has the plugin loaded."
    exit 0
}
Write-Host "Installed $target"

# Earlier builds installed to the per-user folder. Two copies with the same plugin ID
# would clash, so that one is renamed and DAWs no longer pick it up.
$old = Join-Path $env:LOCALAPPDATA "Programs\Common\CLAP\$(Split-Path -Leaf $Source)"
if (Test-Path -LiteralPath $old) {
    try {
        Move-Item -LiteralPath $old -Destination "$old.old" -Force
        Write-Host "Renamed the earlier per-user copy to $old.old"
    }
    catch { Write-Host "install-clap : warning : could not rename the earlier copy $old. Remove it, or the DAW may load the old version." }
}
