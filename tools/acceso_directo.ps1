# Deja en el escritorio el acceso directo «Octava» apuntando al programa exportado (build\Octava\Octava.exe), con su
# icono. El acceso directo anterior se guarda antes en build\anteriores\.
# Uso: powershell -ExecutionPolicy Bypass -File tools\acceso_directo.ps1
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent $PSScriptRoot
$exe = Join-Path $raiz 'build\Octava\Octava.exe'
if (-not (Test-Path $exe)) { Write-Output "ACCESO DIRECTO FALLA: no existe $exe (corre antes tools/exportar.sh)"; exit 1 }
$escritorio = [Environment]::GetFolderPath('Desktop')
$ruta = Join-Path $escritorio 'Octava.lnk'
$consola = New-Object -ComObject WScript.Shell
if (Test-Path $ruta) {
    $viejo = $consola.CreateShortcut($ruta)
    if ($viejo.TargetPath -ne $exe) {
        $copias = Join-Path $raiz 'build\anteriores'
        New-Item -ItemType Directory -Force -Path $copias | Out-Null
        Copy-Item $ruta (Join-Path $copias ("Octava-{0}.lnk" -f (Get-Date -Format 'yyyyMMdd-HHmmss')))
    }
}
$acceso = $consola.CreateShortcut($ruta)
$acceso.TargetPath = $exe
$acceso.Arguments = ''
$acceso.WorkingDirectory = Split-Path $exe
$acceso.IconLocation = "$exe,0"
$acceso.Description = 'OCTAVA - ajedrez'
$acceso.WindowStyle = 1
$acceso.Save()
$leido = $consola.CreateShortcut($ruta)
Write-Output ("Acceso directo: {0}" -f $ruta)
Write-Output ("  abre: {0}" -f $leido.TargetPath)
Write-Output ("  icono: {0}" -f $leido.IconLocation)
if ($leido.TargetPath -ne $exe) { Write-Output 'ACCESO DIRECTO FALLA: no quedo apuntando al programa exportado'; exit 1 }
Write-Output 'ACCESO DIRECTO OK'
