param([switch]$ProbarMCP)
. "$PSScriptRoot\Comun.ps1"
$godot = Buscar-Godot
Write-Host "Raiz $Raiz / PowerShell $($PSVersionTable.PSVersion)"
Write-Host "Godot $godot"
$version = Iniciar-ProcesoLocal $godot @('--version') -Limite 15
if (!$version) { $version = (Get-Item -LiteralPath $godot).VersionInfo.ProductVersion }
Write-Host "Version $version"
foreach ($comando in 'python.exe','node.exe','npm.cmd','git.exe','codex.cmd') {
    $cmd = Get-Command $comando -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) {
        Write-Host "$comando $($cmd.Source) $(& $cmd.Source --version 2>$null)"
    } else { Write-Warning "Ausente $comando" }
}
if (Get-Command git.exe -ErrorAction SilentlyContinue) { git.exe lfs version }
$biblioteca = Join-Path (Split-Path $Raiz -Parent) 'UNSCRIPTED_Libraries'
foreach ($repo in 'Effekseer','EffekseerForGodot4','FastNoise2','godot-3d-pixel-art','godot-demo-projects',
    'GodotExplosionVFX','GodotSimpleExplosionVFX','godot_voxel','material-maker','meshoptimizer','ozz-animation','Sky3D','Terrain3D') {
    $dir = Join-Path $biblioteca $repo
    if (Test-Path -LiteralPath (Join-Path $dir '.git')) {
        Write-Host "$repo $(git.exe -C $dir describe --tags --always)"
    } else { Write-Warning "Biblioteca opcional ausente $repo" }
}
if (Get-Command codex.cmd -ErrorAction SilentlyContinue) {
    $servidores = (codex.cmd mcp list --json 2>$null | ConvertFrom-Json)
    $servidores | Select-Object name,enabled | Format-Table
    if (!($servidores | Where-Object { $_.name -eq 'godot' -and $_.enabled })) { Write-Warning 'MCP godot sin registrar o desactivado' }
}
$servidor = Join-Path $Local 'mcp-0.19.0\godot-mcp-x86_64-pc-windows-msvc.zip.files\godot-mcp.exe'
Write-Host "Binario MCP local $(Test-Path -LiteralPath $servidor)"
Write-Host "Complemento $(Test-Path -LiteralPath (Join-Path $Raiz 'addons/godot_mcp/plugin.cfg'))"
if ($ProbarMCP) {
    $prev = $env:GODOT_PATH
    try {
        $env:GODOT_PATH = $godot
        Iniciar-ProcesoLocal (Get-Command python.exe).Source @((Join-Path $PSScriptRoot 'mcp_client.py')) -Limite 65
    } finally { $env:GODOT_PATH = $prev }
}
