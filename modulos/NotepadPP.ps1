# Modulo NotepadPP: complementos (plugins) de Notepad++ y su configuracion.
# - Extraer: copia a config\notepadpp\plugins\ las carpetas de plugins\ de la instalacion de Notepad++
#   (las que tienen <Nombre>\<Nombre>.dll) salvo las que trae el instalador, y a config\notepadpp\config\
#   la configuracion de los complementos del usuario que ejecuta (%APPDATA%\Notepad++\plugins\config).
# - Aplicar (despues de Paquetes, que instala Notepad++): copia los complementos que falten en la carpeta
#   plugins\ de Notepad++ (para todos los usuarios) y la configuracion al usuario que ejecuta; si un archivo
#   de configuracion ya existe y es distinto, guarda antes <archivo>.wmud.bak.
#   Un complemento de otra arquitectura (32/64 bits, ARM) que la de Notepad++ no se copia: queda pendiente.

@{
    Nombre        = 'NotepadPP'
    Descripcion   = 'Complementos (plugins) de Notepad++ y su configuracion'
    Orden         = 49
    DependeDe     = @('Paquetes')
    ArchivoConfig = 'notepadpp.psd1'

    Extraer = {
        param($Ctx)
        $dirBase = Join-Path $Ctx.DirConfig 'notepadpp'
        if (Test-Path -LiteralPath $dirBase) { Remove-Item -LiteralPath $dirBase -Recurse -Force }
        $npp = Get-NotepadPPRuta
        $plugins = @()
        if (-not $npp) {
            Write-Omitido 'Notepad++ no esta instalado'
        } else {
            foreach ($d in Get-NotepadPPPlugins $npp -SinDeSerie) {
                New-Item -ItemType Directory -Path (Join-Path $dirBase 'plugins') -Force | Out-Null
                Copy-Item -LiteralPath $d.FullName -Destination (Join-Path $dirBase 'plugins') -Recurse -Force
                $plugins += $d.Name
            }
            if ($plugins.Count -gt 0) { Write-Ok "Complementos ($($plugins.Count)): $($plugins -join ', ')" }
            else { Write-Omitido "Notepad++ ($npp) solo tiene los complementos de serie" }
        }

        $cfgUsuario = Join-Path $env:APPDATA 'Notepad++\plugins\config'
        $config = $false
        $archivos = @(Get-ChildItem -LiteralPath $cfgUsuario -Recurse -File -Force -ErrorAction SilentlyContinue)
        if ($archivos.Count -gt 0) {
            New-Item -ItemType Directory -Path $dirBase -Force | Out-Null
            Copy-Item -LiteralPath $cfgUsuario -Destination (Join-Path $dirBase 'config') -Recurse -Force
            $config = $true
            Write-Ok "Configuracion de los complementos de ${env:USERNAME}: $($archivos.Count) archivos"
        }

        $ruta = Join-Path $Ctx.DirConfig 'notepadpp.psd1'
        Write-Psd1 -Ruta $ruta -Datos ([ordered]@{ Plugins = $plugins; Configuracion = $config }) -Cabecera @(
            "Complementos de Notepad++ de $env:COMPUTERNAME el $(Get-Date -Format 'yyyy-MM-dd HH:mm'):"
            ''
            'Plugins: carpetas de config\notepadpp\plugins\ que se copian a la carpeta plugins\ de Notepad++'
            '  si no estan ya instaladas (para todos los usuarios). Comenta (#) o borra las que no quieras.'
            'Configuracion: $true = copiar config\notepadpp\config\ a %APPDATA%\Notepad++\plugins\config'
            '  del usuario que ejecute WinMudanza (si un archivo existe y es distinto se guarda .wmud.bak).'
            'Notepad++ lo instala el modulo Paquetes (Notepad++.Notepad++ en paquetes.psd1).'
        )
        Write-Info "-> $ruta"
    }

    Aplicar = {
        param($Ctx)
        $cfg = Read-ConfigPsd1 (Join-Path $Ctx.DirConfig 'notepadpp.psd1')
        $dirBase = Join-Path $Ctx.DirConfig 'notepadpp'
        $plugins = @($cfg.Plugins | Where-Object { $_ })
        if ($plugins.Count -eq 0 -and -not $cfg.Configuracion) { Write-Omitido 'No hay nada que restaurar'; return }

        $npp = Get-NotepadPPRuta
        if (-not $npp) {
            Write-Aviso 'Notepad++ no esta instalado: no se restauran sus complementos'
            Add-Pendiente 'Notepad++: instalalo (o anade Notepad++.Notepad++ a paquetes.psd1) y vuelve a ejecutar -Solo NotepadPP'
            return
        }

        # Mientras Notepad++ esta abierto no carga complementos nuevos y al cerrarse reescribe su configuracion
        if (Get-Process -Name notepad++ -ErrorAction SilentlyContinue) {
            Write-Aviso 'Notepad++ esta abierto: cierralo y vuelve a ejecutar -Solo NotepadPP'
            return
        }

        $arqNpp = Get-ArquitecturaPE (Join-Path $npp 'notepad++.exe')
        $dirPlugins = Join-Path $npp 'plugins'
        foreach ($p in $plugins) {
            $origen = Join-Path (Join-Path $dirBase 'plugins') $p
            $dll = Join-Path $origen "$p.dll"
            if (-not (Test-Path -LiteralPath $dll)) { Write-Fallo "${p}: falta $dll"; continue }
            if (Test-Path -LiteralPath (Join-Path $dirPlugins "$p\$p.dll")) { Write-Omitido "$p (ya instalado)"; continue }
            $arq = Get-ArquitecturaPE $dll
            if ($arqNpp -and $arq -and $arq -ne $arqNpp) {
                Write-Aviso "${p}: es de $arq y Notepad++ es de $arqNpp; no se copia"
                Add-Pendiente "Notepad++: instala el complemento $p desde Plugins > Plugins Admin"
                continue
            }
            $null = Invoke-Cambio "Complemento $p -> $dirPlugins" {
                Copy-Item -LiteralPath $origen -Destination $dirPlugins -Recurse -Force -ErrorAction Stop
            }
        }

        if ($cfg.Configuracion) {
            $origen = Join-Path $dirBase 'config'
            $destino = Join-Path $env:APPDATA 'Notepad++\plugins\config'
            if (-not (Test-Path -LiteralPath $origen)) { Write-Fallo "Configuracion de los complementos: falta $origen"; return }
            $base = (Get-Item -LiteralPath $origen).FullName.TrimEnd('\')
            $copiados = 0
            foreach ($f in Get-ChildItem -LiteralPath $origen -Recurse -File -Force) {
                $d = Join-Path $destino $f.FullName.Substring($base.Length + 1)
                if ((Test-Path -LiteralPath $d) -and (Get-FileHash -LiteralPath $f.FullName).Hash -eq (Get-FileHash -LiteralPath $d).Hash) { continue }
                $desc = "Configuracion de complementos: $d"
                if (Test-Path -LiteralPath $d) { $desc += ' (el actual se guarda como .wmud.bak)' }
                if (Invoke-Cambio $desc { Copy-ArchivoSeguro -Origen $f.FullName -Destino $d -Respaldo }) { $copiados++ }
            }
            if ($copiados -eq 0) { Write-Omitido 'Configuracion de los complementos ya al dia' }
            Write-Info "La configuracion se ha restaurado para $env:USERNAME. Para otro usuario, ejecuta -Solo NotepadPP con su sesion."
        }
    }
}
