# Abre el programa exportado en modo de humo, guarda lo que se ve en su ventana durante el arranque (la imagen de
# carga sale antes de que el programa pueda fotografiarse a si mismo) y espera a que cierre solo.
# Uso: powershell -File tools/humo_ventana.ps1 -Exe <Octava.exe> -Salida <carpeta>
param([Parameter(Mandatory = $true)][string]$Exe, [Parameter(Mandatory = $true)][string]$Salida)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class VentanaHumo {
    [StructLayout(LayoutKind.Sequential)] public struct Rect { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out Rect r);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
}
"@
[void][VentanaHumo]::SetProcessDPIAware()
New-Item -ItemType Directory -Force -Path $Salida | Out-Null
# Sonido de verdad pero callado (--silencio): con el controlador Dummy la musica quedaba sin soltar al cerrar.
$argumentos = @('--resolution', '1280x720', '--', "--humo=$Salida", '--silencio')
$proceso = Start-Process -FilePath $Exe -ArgumentList $argumentos -WorkingDirectory (Split-Path $Exe) -PassThru
$reloj = [Diagnostics.Stopwatch]::StartNew()
$fotos = 0
while (-not $proceso.HasExited -and $reloj.ElapsedMilliseconds -lt 90000) {
    if ($fotos -lt 10 -and $reloj.ElapsedMilliseconds -lt 5000) {
        $proceso.Refresh()
        $ventana = $proceso.MainWindowHandle
        $marco = New-Object VentanaHumo+Rect
        # Solo si la ventana del programa esta delante: si no, la foto seria de lo que el usuario tenga abierto encima.
        if ($ventana -ne [IntPtr]::Zero -and $ventana -eq [VentanaHumo]::GetForegroundWindow() -and [VentanaHumo]::GetWindowRect($ventana, [ref]$marco)) {
            $ancho = $marco.Right - $marco.Left
            $alto = $marco.Bottom - $marco.Top
            if ($ancho -gt 200 -and $alto -gt 200) {
                $imagen = New-Object System.Drawing.Bitmap $ancho, $alto
                $lienzo = [System.Drawing.Graphics]::FromImage($imagen)
                $lienzo.CopyFromScreen($marco.Left, $marco.Top, 0, 0, $imagen.Size)
                $imagen.Save((Join-Path $Salida ("arranque_{0}_{1}ms.png" -f $fotos, $reloj.ElapsedMilliseconds)))
                $lienzo.Dispose(); $imagen.Dispose()
                $fotos++
            }
        }
        Start-Sleep -Milliseconds 220
    } else {
        Start-Sleep -Milliseconds 250
    }
}
if (-not $proceso.HasExited) {
    $proceso.Kill()
    Write-Output "HUMO: el programa no cerro solo en 90 s; lo cerre."
    exit 3
}
Write-Output ("HUMO: cerro solo en {0:N1} s con codigo {1}; {2} imagenes del arranque." -f ($reloj.ElapsedMilliseconds / 1000), $proceso.ExitCode, $fotos)
exit $proceso.ExitCode
