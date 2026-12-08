# Modulo Inicio: menu Inicio (anclados), barra de tareas (anclados), Explorador (anclados a Acceso
# rapido y Favoritos), escritorio (accesos directos, iconos de Windows visibles y posicion de los
# iconos) y programas que se abren al iniciar sesion (carpeta Inicio del menu Inicio), de cada usuario.
# Windows 11 no tiene una forma oficial de cambiar los anclados de un usuario ya creado; se usa
# la copia exacta de sus archivos:
#   Menu Inicio   -> LocalState\start*.bin de StartMenuExperienceHost
#   Barra tareas  -> accesos de "User Pinned\TaskBar" + registro Explorer\Taskband
#   Explorador    -> se leen las listas de saltos de AutomaticDestinations y se guardan las rutas;
#                    al aplicar se anclan con el Shell (Anclar-Explorador.ps1): directamente para el
#                    usuario que ejecuta y con RunOnce, al iniciar sesion, para los demas
#   Escritorio    -> accesos (.lnk/.url) del escritorio del usuario y del publico,
#                    HideDesktopIcons\NewStartPanel (Este equipo, Papelera...) y Shell\Bags\1\Desktop
#   Al iniciar    -> carpeta Startup del usuario (y la comun de todos los usuarios)
#   Escritorios   -> escritorios virtuales: Explorer\VirtualDesktops (VirtualDesktopIDs y Desktops\{GUID}\Name);
#                    el Explorador los crea al arrancar (al iniciar sesion, o al reiniciarlo en la sesion que ejecuta)
# - Aplicar: menu Inicio, barra de tareas, Explorador, iconos de Windows, posiciones y escritorios virtuales se restauran UNA vez por
#   usuario (se marca en HKCU\Software\WinMudanza\Inicio) para no deshacer lo que cambie despues.
#   De los accesos del escritorio y de la carpeta Inicio solo se copian los que falten.
#   Un usuario con sesion abierta que no sea el que ejecuta se salta (su Explorador lo sobrescribiria).

@{
    Nombre        = 'Inicio'
    Descripcion   = 'Menu Inicio, barra de tareas, anclados del Explorador, escritorio, escritorios virtuales y programas al iniciar sesion'
    Orden         = 58
    DependeDe     = @('Usuarios', 'Paquetes', 'Carpetas')
    ArchivoConfig = 'inicio.psd1'

    Extraer = {
        param($Ctx)
        $dirBase = Join-Path $Ctx.DirConfig 'inicio'
        if (Test-Path -LiteralPath $dirBase) { Remove-Item -LiteralPath $dirBase -Recurse -Force }
        $rutas = Get-RutasInicio
        $usuarios = New-Object System.Collections.ArrayList

        # Copia archivos a una carpeta de config y devuelve sus nombres
        function Copy-AConfig($Archivos, [string]$Destino) {
            if (@($Archivos).Count -eq 0) { return @() }
            New-Item -ItemType Directory -Path $Destino -Force | Out-Null
            foreach ($f in $Archivos) { Copy-Item -LiteralPath $f.FullName -Destination $Destino -Force }
            return @($Archivos | ForEach-Object { $_.Name })
        }
        function Get-Nombres($Archivos) { return (@($Archivos | ForEach-Object { $_.BaseName }) -join ', ') }

        Invoke-EnPerfiles {
            param($P)
            if ($P.EsDefault) { return }
            $destU = Join-Path $dirBase $P.Nombre
            $u = [ordered]@{
                Usuario = $P.Nombre; MenuInicio = $false; BarraTareas = @(); Taskband = [ordered]@{}
                AccesoRapido = @(); Favoritos = @(); Escritorio = @(); IconosSistema = [ordered]@{}; Posiciones = [ordered]@{}; Escritorios = @(); AlIniciar = @()
            }

            # Menu Inicio
            $bins = @(Get-ChildItem -LiteralPath (Join-Path $P.Ruta $rutas.MenuInicio) -Filter 'start*.bin' -File -ErrorAction SilentlyContinue)
            if ($bins.Count -gt 0) {
                $null = Copy-AConfig $bins (Join-Path $destU 'MenuInicio')
                $u.MenuInicio = $true
                Write-Ok "$($P.Nombre): menu Inicio ($(@($bins | ForEach-Object { $_.Name }) -join ', '))"
            }

            # Barra de tareas: accesos + Taskband
            $lnks = @(Get-ChildItem -LiteralPath (Join-Path $P.Ruta $rutas.BarraTareas) -Filter '*.lnk' -File -Force -ErrorAction SilentlyContinue)
            $u.Taskband = Export-RegValores "$($P.HKCU)\$($rutas.Taskband)"
            if ($lnks.Count -gt 0) {
                $u.BarraTareas = Copy-AConfig $lnks (Join-Path $destU 'BarraTareas')
                Write-Ok "$($P.Nombre): barra de tareas ($($lnks.Count) accesos: $(Get-Nombres $lnks))"
            }

            # Explorador: carpetas ancladas a Acceso rapido y archivos en Favoritos
            $anc = Get-AncladosExplorador $P
            $u.AccesoRapido = $anc.AccesoRapido
            $u.Favoritos = $anc.Favoritos
            if ($u.AccesoRapido.Count -gt 0) { Write-Ok "$($P.Nombre): Explorador, Acceso rapido ($($u.AccesoRapido.Count): $($u.AccesoRapido -join ', '))" }
            if ($u.Favoritos.Count -gt 0) { Write-Ok "$($P.Nombre): Explorador, Favoritos ($($u.Favoritos.Count) archivos)" }
            $enC = @(@($u.AccesoRapido) + @($u.Favoritos) | Where-Object { $_ -ne '%USERPROFILE%' -and (Test-EnUnidadSistema ($_ -replace '(?i)%USERPROFILE%', $P.Ruta)) })
            if ($enC.Count -gt 0) { Write-Info "   $($enC.Count) de ellos estan en $env:SystemDrive (si no existen en el equipo nuevo no se anclaran): $(($enC | Select-Object -First 3) -join ', ')$(if ($enC.Count -gt 3) { '...' })" }

            # Escritorio: accesos directos (si esta fuera del perfil, p. ej. en D:, ya se conserva)
            $esc = Get-EscritorioPerfil $P
            if (-not $esc.EnPerfil -or $esc.EnOneDrive) {
                Write-Omitido "$($P.Nombre): escritorio en $($esc.Ruta) (se conserva alli)"
            } else {
                $acc = @(Get-ChildItem -LiteralPath $esc.Ruta -File -Force -ErrorAction SilentlyContinue | Where-Object { Test-EsAcceso $_ })
                if ($acc.Count -gt 0) {
                    $u.Escritorio = Copy-AConfig $acc (Join-Path $destU 'Escritorio')
                    Write-Ok "$($P.Nombre): escritorio ($($acc.Count) accesos: $(Get-Nombres $acc))"
                }
                $otros = @(Get-ChildItem -LiteralPath $esc.Ruta -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' -and ($_.PSIsContainer -or -not (Test-EsAcceso $_)) })
                if ($otros.Count -gt 0) { Write-Aviso "$($P.Nombre): el escritorio tiene $($otros.Count) archivos o carpetas que no son accesos directos y no se copian; guardalos tu ($($esc.Ruta))" }
            }
            # Iconos de Windows en el escritorio y posicion de los iconos
            $u.IconosSistema = Export-RegValores "$($P.HKCU)\$($rutas.IconosSistema)"
            $u.Posiciones = Export-RegValores "$($P.HKCU)\$($rutas.Posiciones)"
            if ($u.IconosSistema.Count -gt 0 -or $u.Posiciones.Count -gt 0) { Write-Ok "$($P.Nombre): iconos de Windows y posiciones del escritorio" }

            # Escritorios virtuales (solo si tiene mas de uno)
            $vd = @(Get-EscritoriosNombres $P.HKCU)
            if ($vd.Count -gt 1) {
                $u.Escritorios = $vd
                $i = 0
                Write-Ok "$($P.Nombre): $($vd.Count) escritorios virtuales ($(($vd | ForEach-Object { $i++; if ($_) { $_ } else { "Escritorio $i" } }) -join ', '))"
            }

            # Al iniciar sesion
            $ini = @(Get-ChildItem -LiteralPath (Join-Path $P.Ruta $rutas.AlIniciar) -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' })
            if ($ini.Count -gt 0) {
                $u.AlIniciar = Copy-AConfig $ini (Join-Path $destU 'AlIniciar')
                Write-Ok "$($P.Nombre): al iniciar sesion: $(Get-Nombres $ini)"
            }
            if ($u.MenuInicio -or $u.BarraTareas.Count -gt 0 -or $u.AccesoRapido.Count -gt 0 -or $u.Favoritos.Count -gt 0 -or $u.Escritorio.Count -gt 0 -or $u.IconosSistema.Count -gt 0 -or $u.Posiciones.Count -gt 0 -or $u.Escritorios.Count -gt 0 -or $u.AlIniciar.Count -gt 0) {
                [void]$usuarios.Add($u)
            }
        }

        # Comunes (todos los usuarios): carpeta Inicio y escritorio publico
        $comun = @(Get-ChildItem -LiteralPath ([Environment]::GetFolderPath('CommonStartup')) -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' })
        $alIniciarComun = Copy-AConfig $comun (Join-Path $dirBase '_Comun\AlIniciar')
        if ($comun.Count -gt 0) { Write-Ok "Todos los usuarios: al iniciar sesion: $(Get-Nombres $comun)" }
        $pub = @(Get-ChildItem -LiteralPath ([Environment]::GetFolderPath('CommonDesktopDirectory')) -File -Force -ErrorAction SilentlyContinue | Where-Object { Test-EsAcceso $_ })
        $escritorioComun = Copy-AConfig $pub (Join-Path $dirBase '_Comun\Escritorio')
        if ($pub.Count -gt 0) { Write-Ok "Escritorio publico: $($pub.Count) accesos: $(Get-Nombres $pub)" }

        $ruta = Join-Path $Ctx.DirConfig 'inicio.psd1'
        Write-Psd1 -Ruta $ruta -Datos ([ordered]@{ Usuarios = @($usuarios); AlIniciarComun = $alIniciarComun; EscritorioComun = $escritorioComun }) -Cabecera @(
            "Menu Inicio, barra de tareas, escritorio y programas al iniciar sesion de $env:COMPUTERNAME el $(Get-Date -Format 'yyyy-MM-dd HH:mm'):"
            ''
            'Los archivos estan en config\inicio\<usuario>\ (MenuInicio, BarraTareas, Escritorio, AlIniciar)'
            'y en config\inicio\_Comun\ (escritorio publico y carpeta Inicio de todos los usuarios).'
            'MenuInicio = $false, BarraTareas = @() o Posiciones = @{} para no restaurarlos a ese usuario.'
            'AccesoRapido (carpetas) y Favoritos (archivos): anclados del Explorador, en orden; editables.'
            '  shell:Downloads = carpeta conocida del usuario; @() = no tocar los de ese usuario.'
            'Escritorios: escritorios virtuales en orden (nombre, o '''' = "Escritorio N"); @() = no crear ninguno.'
            '  Se crean los que falten y se nombran los que no tengan nombre.'
            'Menu Inicio, barra, Explorador, iconos de Windows, posiciones y escritorios se restauran una sola vez por usuario;'
            'de Escritorio y AlIniciar se copian los accesos que falten.'
            'Taskband, IconosSistema, Posiciones: valores del registro (binarios en base64). No editar.'
        )
        Write-Info "-> $ruta"
    }

    Aplicar = {
        param($Ctx)
        $cfg = Read-ConfigPsd1 (Join-Path $Ctx.DirConfig 'inicio.psd1')
        $dirBase = Join-Path $Ctx.DirConfig 'inicio'
        $rutas = Get-RutasInicio
        $config = @{}
        foreach ($u in @($cfg.Usuarios | Where-Object { $_ })) { $config[$u.Usuario] = $u }
        $yo = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $estadoInicio = @{ Reiniciar = $false }

        # Copia los archivos de una carpeta que falten en otra
        function Copy-Faltan([string]$Origen, [string]$Destino, [string]$Etiqueta) {
            $faltan = @(Get-ChildItem -LiteralPath $Origen -File -Force -ErrorAction SilentlyContinue |
                Where-Object { -not (Test-Path -LiteralPath (Join-Path $Destino $_.Name)) })
            if ($faltan.Count -eq 0) { Write-Omitido "$Etiqueta (ya estan)"; return }
            $null = Invoke-Cambio "${Etiqueta}: $(($faltan | ForEach-Object { $_.BaseName }) -join ', ')" {
                if (-not (Test-Path -LiteralPath $Destino)) { New-Item -ItemType Directory -Path $Destino -Force -ErrorAction Stop | Out-Null }
                foreach ($f in $faltan) { Copy-Item -LiteralPath $f.FullName -Destination $Destino -Force -ErrorAction Stop }
            }
        }

        $perfiles = @(Get-PerfilesUsuario | Where-Object { -not $_.EsDefault } | ForEach-Object { $_.Nombre })
        foreach ($n in $config.Keys) {
            if ($perfiles -notcontains $n) { Add-Pendiente "Menu Inicio, barra de tareas y escritorio de '$n': aun no tiene perfil. Inicia sesion con esa cuenta una vez y vuelve a ejecutar -Solo Inicio" }
        }

        Invoke-EnPerfiles {
            param($P)
            if ($P.EsDefault -or -not $config.ContainsKey($P.Nombre)) { return }
            $u = $config[$P.Nombre]
            $origenU = Join-Path $dirBase $P.Nombre
            $marca = "$($P.HKCU)\Software\WinMudanza\Inicio"
            $hecho = Get-ItemProperty -LiteralPath $marca -ErrorAction SilentlyContinue
            $esYo = $P.Sid -eq $yo
            $conSesion = $P.Sid -and $P.HKCU -eq "Registry::HKEY_USERS\$($P.Sid)"

            # ---- Lo que se restaura una vez ----
            $tocaMenu = $u.MenuInicio -and -not ($hecho -and $hecho.MenuInicio)
            $tocaBarra = (@($u.BarraTareas).Count -gt 0) -and -not ($hecho -and $hecho.BarraTareas)
            $hayExp = (@($u.AccesoRapido | Where-Object { $_ }).Count -gt 0) -or (@($u.Favoritos | Where-Object { $_ }).Count -gt 0)
            $tocaExp = $hayExp -and -not ($hecho -and $hecho.Explorador)
            if ($hayExp -and -not $tocaExp) { Write-Omitido "$($P.Nombre): anclados del Explorador ya restaurados por WinMudanza" }
            $tocaEsc = ($u.IconosSistema.Count -gt 0 -or $u.Posiciones.Count -gt 0) -and -not ($hecho -and $hecho.Escritorio)
            $vdQuiere = @($u.Escritorios | ForEach-Object { [string]$_ })
            $tocaVd = ($vdQuiere.Count -gt 1) -and -not ($hecho -and $hecho.Escritorios)
            if ($vdQuiere.Count -gt 1 -and -not $tocaVd) { Write-Omitido "$($P.Nombre): escritorios virtuales ya restaurados por WinMudanza" }
            if ($u.MenuInicio -and -not $tocaMenu) { Write-Omitido "$($P.Nombre): menu Inicio ya restaurado por WinMudanza" }
            if (@($u.BarraTareas).Count -gt 0 -and -not $tocaBarra) { Write-Omitido "$($P.Nombre): barra de tareas ya restaurada por WinMudanza" }
            if (($u.IconosSistema.Count -gt 0 -or $u.Posiciones.Count -gt 0) -and -not $tocaEsc) { Write-Omitido "$($P.Nombre): iconos del escritorio ya restaurados por WinMudanza" }
            if (($tocaMenu -or $tocaBarra -or $tocaEsc -or $tocaVd) -and $conSesion -and -not $esYo) {
                Write-Aviso "$($P.Nombre) tiene la sesion abierta: cierra su sesion y vuelve a ejecutar -Solo Inicio (su Explorador sobrescribiria el menu, la barra y el escritorio)"
                $tocaMenu = $false; $tocaBarra = $false; $tocaEsc = $false; $tocaVd = $false
            }

            if ($tocaMenu) {
                $dest = Join-Path $P.Ruta $rutas.MenuInicio
                $ok = Invoke-Cambio "$($P.Nombre): menu Inicio (anclados)" {
                    if ($esYo) { Get-Process -Name StartMenuExperienceHost -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq (Get-Process -Id $PID).SessionId } | Stop-Process -Force -ErrorAction SilentlyContinue }
                    if (-not (Test-Path -LiteralPath $dest)) { New-Item -ItemType Directory -Path $dest -Force -ErrorAction Stop | Out-Null }
                    foreach ($b in Get-ChildItem -LiteralPath (Join-Path $origenU 'MenuInicio') -File) {
                        $d = Join-Path $dest $b.Name
                        if (Test-Path -LiteralPath $d) { Copy-Item -LiteralPath $d -Destination "$d.wmud.bak" -Force -ErrorAction Stop }
                        Copy-Item -LiteralPath $b.FullName -Destination $d -Force -ErrorAction Stop
                    }
                }
                if ($ok) {
                    $null = Set-RegValor -Ruta $marca -Nombre 'MenuInicio' -Valor 1
                    if ($esYo) { $estadoInicio.Reiniciar = $true }
                }
            }

            if ($tocaBarra) {
                $dest = Join-Path $P.Ruta $rutas.BarraTareas
                $ok = Invoke-Cambio "$($P.Nombre): barra de tareas ($(@($u.BarraTareas) -join ', '))" {
                    if (-not (Test-Path -LiteralPath $dest)) { New-Item -ItemType Directory -Path $dest -Force -ErrorAction Stop | Out-Null }
                    foreach ($l in Get-ChildItem -LiteralPath (Join-Path $origenU 'BarraTareas') -Filter '*.lnk' -File -Force -ErrorAction SilentlyContinue) {
                        Copy-Item -LiteralPath $l.FullName -Destination $dest -Force -ErrorAction Stop
                    }
                }
                if ($ok -and (Import-RegValores "$($P.HKCU)\$($rutas.Taskband)" $u.Taskband)) {
                    $null = Set-RegValor -Ruta $marca -Nombre 'BarraTareas' -Valor 1
                    if ($esYo) { $estadoInicio.Reiniciar = $true }
                }
            }

            # ---- Explorador: Acceso rapido y Favoritos (el Shell solo ancla en la sesion del propio usuario) ----
            if ($tocaExp) {
                $acceso = @($u.AccesoRapido | Where-Object { $_ })
                $favs = @($u.Favoritos | Where-Object { $_ })
                $noHay = @($acceso + $favs | Where-Object { -not (Test-AncladoExiste $_ $P) })
                if ($noHay.Count -gt 0) {
                    Write-Aviso "$($P.Nombre): $($noHay.Count) anclados del Explorador no existen y no se anclaran: $(($noHay | Select-Object -First 3) -join ', ')$(if ($noHay.Count -gt 3) { '...' })"
                }
                $script = Join-Path $Ctx.Raiz 'modulos\Inicio\Anclar-Explorador.ps1'
                $desc = "$($P.Nombre): anclados del Explorador (Acceso rapido: $($acceso.Count), Favoritos: $($favs.Count))"
                if ($esYo) {
                    $ok = Invoke-Cambio $desc {
                        $salida = @(& $script -AccesoRapido $acceso -Favoritos $favs)
                        foreach ($l in $salida) {
                            if ("$l" -like 'NO ANCLADO*') { Write-Aviso "$($P.Nombre): $l" } elseif ("$l" -notlike 'FALTA*') { Write-Info "   $l" }
                        }
                    }
                } else {
                    $dirU = Join-Path $P.Ruta 'AppData\Local\WinMudanza'
                    $ok = Invoke-Cambio "$desc, al iniciar sesion" {
                        if (-not (Test-Path -LiteralPath $dirU)) { New-Item -ItemType Directory -Path $dirU -Force -ErrorAction Stop | Out-Null }
                        Copy-Item -LiteralPath $script -Destination $dirU -Force -ErrorAction Stop
                        Write-Psd1 -Ruta (Join-Path $dirU 'Anclados.psd1') -Datos ([ordered]@{ AccesoRapido = $acceso; Favoritos = $favs }) -Cabecera @('Anclados del Explorador que WinMudanza restaura al iniciar sesion')
                    }
                    if ($ok) {
                        $cmd = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}" -Config "{1}" -Log "{2}"' -f `
                            (Join-Path $dirU 'Anclar-Explorador.ps1'), (Join-Path $dirU 'Anclados.psd1'), (Join-Path $dirU 'Anclados.log')
                        $ok = Set-RunOnce $P.HKCU 'WMUD_Anclados' $cmd
                    }
                }
                if ($ok) { $null = Set-RegValor -Ruta $marca -Nombre 'Explorador' -Valor 1 }
            }

            # ---- Escritorio: accesos que falten (si el escritorio esta en el perfil) ----
            if (@($u.Escritorio).Count -gt 0) {
                $esc = Get-EscritorioPerfil $P
                Copy-Faltan (Join-Path $origenU 'Escritorio') $esc.Ruta "$($P.Nombre): escritorio"
            }
            # Iconos de Windows y posiciones (despues de copiar los accesos)
            if ($tocaEsc) {
                $ok = Import-RegValores "$($P.HKCU)\$($rutas.IconosSistema)" $u.IconosSistema
                if (-not (Import-RegValores "$($P.HKCU)\$($rutas.Posiciones)" $u.Posiciones)) { $ok = $false }
                if ($ok) {
                    $null = Set-RegValor -Ruta $marca -Nombre 'Escritorio' -Valor 1
                    if ($esYo) { $estadoInicio.Reiniciar = $true }
                }
            }

            # ---- Escritorios virtuales: se anaden los que falten y se nombran los que no tengan nombre ----
            if ($tocaVd) {
                $claveVd = "$($P.HKCU)\$($rutas.Escritorios)"
                $ids = @(Get-EscritoriosIds $P.HKCU)
                $nombres = @(Get-EscritoriosNombres $P.HKCU)
                $ok = $true
                $nuevos = 0
                if ($ids.Count -lt $vdQuiere.Count) {
                    # Sin lista, el escritorio inicial no tiene GUID guardado: se sustituye (no guarda nada)
                    while ($ids.Count -lt $vdQuiere.Count) { $ids += [Guid]::NewGuid(); $nuevos++ }
                    $bytes = [byte[]]@($ids | ForEach-Object { $_.ToByteArray() })
                    $ok = Set-RegValor -Ruta $claveVd -Nombre 'VirtualDesktopIDs' -Valor $bytes -Tipo Binary
                }
                $renombrados = @()
                for ($i = 0; $ok -and $i -lt $vdQuiere.Count; $i++) {
                    if (-not $vdQuiere[$i] -or ($i -lt $nombres.Count -and $nombres[$i])) { continue }
                    $g = '{' + $ids[$i].ToString().ToUpper() + '}'
                    if (Set-RegValor -Ruta "$claveVd\Desktops\$g" -Nombre 'Name' -Valor $vdQuiere[$i] -Tipo String) { $renombrados += $vdQuiere[$i] } else { $ok = $false }
                }
                if ($nuevos -eq 0 -and $renombrados.Count -eq 0) {
                    Write-Omitido "$($P.Nombre): ya tiene $($ids.Count) escritorios virtuales"
                } elseif ($ok -and -not (Test-Simulacion)) {
                    Write-Ok "$($P.Nombre): escritorios virtuales ($($ids.Count); nuevos: $nuevos$(if ($renombrados.Count) { "; nombres: $($renombrados -join ', ')" }))"
                }
                if ($ok -and ($nuevos -gt 0 -or $renombrados.Count -gt 0)) {
                    $null = Set-RegValor -Ruta $marca -Nombre 'Escritorios' -Valor 1
                    if ($esYo) { $estadoInicio.Reiniciar = $true }
                }
            }

            # ---- Al iniciar sesion: los que falten ----
            if (@($u.AlIniciar).Count -gt 0) {
                Copy-Faltan (Join-Path $origenU 'AlIniciar') (Join-Path $P.Ruta $rutas.AlIniciar) "$($P.Nombre): al iniciar sesion"
            }
        }

        if (@($cfg.AlIniciarComun | Where-Object { $_ }).Count -gt 0) {
            Copy-Faltan (Join-Path $dirBase '_Comun\AlIniciar') ([Environment]::GetFolderPath('CommonStartup')) 'Todos los usuarios: al iniciar sesion'
        }
        if (@($cfg.EscritorioComun | Where-Object { $_ }).Count -gt 0) {
            Copy-Faltan (Join-Path $dirBase '_Comun\Escritorio') ([Environment]::GetFolderPath('CommonDesktopDirectory')) 'Escritorio publico'
        }

        if ($estadoInicio.Reiniciar) {
            # Solo el Explorador de esta sesion (Windows lo vuelve a abrir solo). Se cierra a la fuerza
            # para que no guarde encima las posiciones de los iconos que tiene ahora.
            $null = Invoke-Cambio 'Reiniciar el Explorador (menu Inicio, barra de tareas, escritorio y escritorios virtuales)' {
                $sesion = (Get-Process -Id $PID).SessionId
                Get-Process -Name explorer -ErrorAction Stop | Where-Object { $_.SessionId -eq $sesion } | Stop-Process -Force -ErrorAction Stop
            }
        }
        Write-Info 'Los demas usuarios veran su menu Inicio, su barra de tareas y su escritorio al iniciar sesion.'
    }
}
