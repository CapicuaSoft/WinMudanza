# Modulo Usuarios: usuarios locales y sus grupos.
# - Las contrasenas NO se pueden extraer de Windows: se escriben a mano en config\usuarios.psd1.
# - Las cuentas Microsoft no se pueden crear por script: quedan como pendientes. Si ya existen
#   en el equipo destino (alguien inicio sesion con ellas) se les asignan sus grupos.
# - Los grupos se guardan con su SID cuando son de Windows, para funcionar en cualquier idioma.
# - Imagen de la cuenta: Windows la guarda en C:\Users\Public\AccountPictures\<SID>\{GUID}-ImageNNN.jpg
#   (un archivo por tamano) y la apunta en HKLM\...\AccountPicture\Users\<SID>\ImageNNN. Se copia a
#   config\usuarios\<usuario>\ImageNNN.jpg y se restaura con el SID nuevo solo si la cuenta no tiene imagen.

@{
    Nombre        = 'Usuarios'
    Descripcion   = 'Usuarios locales y grupos'
    Orden         = 20
    DependeDe     = @()
    ArchivoConfig = 'usuarios.psd1'

    Extraer = {
        param($Ctx)
        # RID de cuentas integradas: 500 Administrador, 501 Invitado, 503 DefaultAccount, 504 WDAGUtilityAccount
        $integradas = '-(500|501|503|504)$'
        $sistema = @('WsiAccount', 'defaultuser0', 'defaultuser100000')

        # Imagen de la cuenta: copia sus tamanos a config\usuarios\<usuario>\ImageNNN.jpg
        $dirImg = Join-Path $Ctx.DirConfig 'usuarios'
        if (Test-Path -LiteralPath $dirImg) { Remove-Item -LiteralPath $dirImg -Recurse -Force }
        function Save-ImagenCuenta($Usuario) {
            $clave = Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AccountPicture\Users\$($Usuario.SID.Value)" -ErrorAction SilentlyContinue
            if (-not $clave) { return $false }
            $dest = Join-Path $dirImg $Usuario.Name
            $n = 0
            foreach ($p in @($clave.PSObject.Properties | Where-Object { $_.Name -match '^Image\d+$' })) {
                $f = [string]$p.Value
                if (-not $f -or -not (Test-Path -LiteralPath $f)) { continue }
                if (-not (Test-Path -LiteralPath $dest)) { New-Item -ItemType Directory -Path $dest -Force | Out-Null }
                $copia = Join-Path $dest ($p.Name + [IO.Path]::GetExtension($f))
                Copy-Item -LiteralPath $f -Destination $copia -Force
                # Windows las marca ocultas y de sistema: en config\ se dejan visibles
                (Get-Item -LiteralPath $copia -Force).Attributes = 'Normal'
                $n++
            }
            return ($n -gt 0)
        }

        # Miembros de cada grupo local (via ADSI: evita el fallo de Get-LocalGroupMember con SID huerfanos)
        $miembros = @{}
        $grupos = [ordered]@{}
        foreach ($g in Get-LocalGroup) {
            $grupos[$g.Name] = $g.SID.Value
            try {
                foreach ($n in Get-MiembrosGrupo $g.Name) {
                    if (-not $miembros.ContainsKey($n)) { $miembros[$n] = @() }
                    $miembros[$n] += $g.Name
                }
            } catch {
                Write-Aviso "No se pudieron leer los miembros del grupo $($g.Name): $($_.Exception.Message)"
            }
        }

        $usuarios = @()
        $cuentasMs = @()
        $gruposUsados = @{}
        foreach ($u in Get-LocalUser) {
            if ($u.SID.Value -match $integradas -or $sistema -contains $u.Name) {
                Write-Omitido "$($u.Name) (cuenta del sistema)"
                continue
            }
            $susGrupos = @()
            if ($miembros.ContainsKey($u.Name)) { $susGrupos = @($miembros[$u.Name]) }
            foreach ($g in $susGrupos) { $gruposUsados[$g] = $true }

            $imagen = Save-ImagenCuenta $u
            $txtImg = ''
            if ($imagen) { $txtImg = ', con imagen' }

            if ([string]$u.PrincipalSource -eq 'MicrosoftAccount') {
                $cuentasMs += [ordered]@{ Nombre = $u.Name; NombreCompleto = [string]$u.FullName; Grupos = $susGrupos; Imagen = $imagen }
                Write-Aviso "$($u.Name): cuenta Microsoft -> quedara como pendiente manual (grupos: $($susGrupos -join ', ')$txtImg)"
                continue
            }
            $usuarios += [ordered]@{
                Nombre             = $u.Name
                NombreCompleto     = [string]$u.FullName
                Descripcion        = [string]$u.Description
                Password           = 'CAMBIAR'
                PasswordNuncaExpira = ($null -eq $u.PasswordExpires)
                Activo             = [bool]$u.Enabled
                Grupos             = $susGrupos
                Imagen             = $imagen
            }
            Write-Ok ("{0} (local) grupos: {1}{2}" -f $u.Name, ($susGrupos -join ', '), $txtImg)
        }

        # SID de los grupos usados (solo los integrados de Windows, S-1-5-32-*, son portables)
        $sids = [ordered]@{}
        foreach ($g in $grupos.Keys) {
            if ($gruposUsados.ContainsKey($g) -and $grupos[$g] -match '^S-1-5-32-') { $sids[$g] = $grupos[$g] }
        }

        $datos = [ordered]@{
            Usuarios       = $usuarios
            CuentasMicrosoft = $cuentasMs
            GruposSid      = $sids
        }
        $ruta = Join-Path $Ctx.DirConfig 'usuarios.psd1'
        Write-Psd1 -Ruta $ruta -Datos $datos -Cabecera @(
            "Usuarios locales extraidos de $env:COMPUTERNAME el $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
            ''
            'Usuarios: se crean si no existen. Si ya existen solo se ajustan sus grupos.'
            "  Password = 'CAMBIAR' -> se pedira por pantalla al aplicar (Windows no permite extraerla);"
            "                          tambien puedes escribirla aqui."
            "  Password = ''        -> usuario sin contrasena."
            '  Para no crear un usuario, borra o comenta (#) su bloque.'
            'CuentasMicrosoft: no se pueden crear por script. Inicia sesion con su email en el equipo'
            '  nuevo y vuelve a ejecutar Usuarios para asignarles sus grupos.'
            'GruposSid: SID de los grupos de Windows, para encontrarlos en cualquier idioma. No editar.'
            'Imagen: imagen de la cuenta, en config\usuarios\<usuario>\. Se pone solo si la cuenta no tiene'
            '  ya una; Imagen = $false para no ponerla.'
            ''
            'ATENCION: este archivo contiene contrasenas en texto plano. No lo compartas.'
        )
        Write-Info "-> $ruta"
        if ($usuarios.Count -gt 0) { Write-Info "Contrasenas: escribelas en $ruta o se pediran al aplicar (Password = 'CAMBIAR')" }
    }

    Revisar = {
        param($Ctx)
        $cfg = Read-ConfigPsd1 (Join-Path $Ctx.DirConfig 'usuarios.psd1')
        $sin = @($cfg.Usuarios | Where-Object { $_ -and $_.Password -eq 'CAMBIAR' } | ForEach-Object { $_.Nombre })
        if ($sin.Count -gt 0) { Write-Info "Usuarios sin contrasena en usuarios.psd1 ($($sin -join ', ')): se pediran al aplicar. Asegurate de recordarlas." }
        $ms = @($cfg.CuentasMicrosoft | Where-Object { $_ } | ForEach-Object { $_.Nombre })
        if ($ms.Count -gt 0) { Write-Info "Cuentas Microsoft ($($ms -join ', ')): necesitaras su email y contrasena para iniciar sesion en el equipo nuevo." }
    }

    Aplicar = {
        param($Ctx)
        $cfg = Read-ConfigPsd1 (Join-Path $Ctx.DirConfig 'usuarios.psd1')
        $sids = @{}
        if ($cfg.GruposSid) { $sids = $cfg.GruposSid }

        function Resolve-Grupo([string]$Nombre) {
            if ($sids.ContainsKey($Nombre)) {
                $g = Get-LocalGroup -SID $sids[$Nombre] -ErrorAction SilentlyContinue
                if ($g) { return $g.Name }
            }
            $g = Get-LocalGroup -Name $Nombre -ErrorAction SilentlyContinue
            if ($g) { return $g.Name }
            return $null
        }

        # Imagen de la cuenta: se copia con el SID de este equipo, solo si la cuenta no tiene una
        $dirImg = Join-Path $Ctx.DirConfig 'usuarios'
        function Set-ImagenCuenta([string]$Usuario) {
            $origen = Join-Path $dirImg $Usuario
            $imgs = @(Get-ChildItem -LiteralPath $origen -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.BaseName -match '^Image\d+$' })
            if ($imgs.Count -eq 0) { Write-Aviso "${Usuario}: no esta su imagen de cuenta en $origen"; return }
            $cuenta = Get-LocalUser -Name $Usuario -ErrorAction SilentlyContinue
            if (-not $cuenta) {
                # Solo en simulacion: el usuario aun no se ha creado
                if (Test-Simulacion) { Write-Simulado "${Usuario}: imagen de la cuenta" }
                return
            }
            $sid = $cuenta.SID.Value
            $clave = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AccountPicture\Users\$sid"
            $mayor = $imgs | Sort-Object { [int]($_.BaseName -replace '\D') } | Select-Object -Last 1
            $actual = Get-ItemProperty -LiteralPath $clave -ErrorAction SilentlyContinue
            if ($actual) {
                $f = [string]$actual.($mayor.BaseName)
                if ($f -and (Test-Path -LiteralPath $f)) {
                    if ((Get-FileHash -LiteralPath $f).Hash -eq (Get-FileHash -LiteralPath $mayor.FullName).Hash) {
                        Write-Omitido "${Usuario}: ya tiene su imagen de cuenta"
                    } else {
                        Write-Omitido "${Usuario}: ya tiene otra imagen de cuenta (no se cambia)"
                    }
                    return
                }
            }
            $dirPub = Join-Path $env:PUBLIC "AccountPictures\$sid"
            $guid = [guid]::NewGuid().ToString('B').ToUpper()
            $ok = Invoke-Cambio "${Usuario}: imagen de la cuenta ($($imgs.Count) tamanos)" {
                if (-not (Test-Path -LiteralPath $dirPub)) { New-Item -ItemType Directory -Path $dirPub -Force -ErrorAction Stop | Out-Null }
                foreach ($i in $imgs) {
                    $d = Join-Path $dirPub "$guid-$($i.Name)"
                    Copy-Item -LiteralPath $i.FullName -Destination $d -Force -ErrorAction Stop
                    (Get-Item -LiteralPath $d -Force).Attributes = 'Hidden, System, Archive'   # como las deja Windows
                }
            }
            if (-not $ok) { return }
            foreach ($i in $imgs) { $null = Set-RegValor -Ruta $clave -Nombre $i.BaseName -Valor (Join-Path $dirPub "$guid-$($i.Name)") -Tipo String }
        }

        function Set-Grupos([string]$Usuario, [string[]]$Grupos) {
            foreach ($gNombre in @($Grupos | Where-Object { $_ })) {
                $g = Resolve-Grupo $gNombre
                if (-not $g) { Write-Aviso "${Usuario}: el grupo '$gNombre' no existe en este equipo"; continue }
                $yaEsta = $false
                try { $yaEsta = (Get-MiembrosGrupo $g) -contains $Usuario } catch { }
                if ($yaEsta) { Write-Omitido "$Usuario ya pertenece a $g"; continue }
                $null = Invoke-Cambio "$Usuario -> grupo $g" {
                    Add-LocalGroupMember -Group $g -Member $Usuario -ErrorAction Stop
                }
            }
        }

        foreach ($u in @($cfg.Usuarios)) {
            if (-not $u -or -not $u.Nombre) { continue }
            $existe = Get-LocalUser -Name $u.Nombre -ErrorAction SilentlyContinue
            if ($existe) {
                Write-Omitido "$($u.Nombre) ya existe (no se cambia su contrasena)"
            } else {
                # Contrasena: la del archivo, o se pide por pantalla si es 'CAMBIAR'
                $segura = $null
                if ($u.Password -eq 'CAMBIAR') {
                    if (Test-Simulacion) {
                        Write-Info "$($u.Nombre): la contrasena se pedira por pantalla al aplicar (Password = 'CAMBIAR')"
                    } elseif ($Ctx.Interactivo) {
                        for ($intento = 1; $intento -le 3 -and -not $segura; $intento++) {
                            $p1 = Read-Host "  Contrasena para $($u.Nombre)" -AsSecureString
                            $p2 = Read-Host "  Repitela" -AsSecureString
                            $t1 = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($p1))
                            $t2 = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($p2))
                            if ($t1 -ne $t2) { Write-Host '  No coinciden, prueba otra vez.' -ForegroundColor Yellow; continue }
                            if (-not $t1) { Write-Host '  Vacia no: si no quieres contrasena pon Password = '''' en usuarios.psd1.' -ForegroundColor Yellow; continue }
                            $segura = $p1
                        }
                        if (-not $segura) { Write-Fallo "$($u.Nombre): no se indico la contrasena; no se crea"; continue }
                    } else {
                        Write-Fallo "$($u.Nombre): falta la contrasena en usuarios.psd1 (Password = 'CAMBIAR') y -SinConfirmar impide pedirla"
                        continue
                    }
                } elseif (-not [string]::IsNullOrEmpty($u.Password)) {
                    $segura = ConvertTo-SecureString $u.Password -AsPlainText -Force
                }
                $creado = Invoke-Cambio "Crear usuario $($u.Nombre)" {
                    $param = @{ Name = $u.Nombre; ErrorAction = 'Stop' }
                    if ($u.NombreCompleto) { $param.FullName = $u.NombreCompleto }
                    if ($u.Descripcion)    { $param.Description = $u.Descripcion }
                    if (-not $segura) {
                        $param.NoPassword = $true
                    } else {
                        $param.Password = $segura
                        if ($u.PasswordNuncaExpira) { $param.PasswordNeverExpires = $true }
                    }
                    $nuevo = New-LocalUser @param
                    if ($u.Activo -eq $false) { Disable-LocalUser -Name $u.Nombre -ErrorAction Stop }
                }
                if (-not $creado) { continue }
            }
            Set-Grupos $u.Nombre $u.Grupos
            if ($u.Imagen) { Set-ImagenCuenta $u.Nombre }
        }

        foreach ($ms in @($cfg.CuentasMicrosoft)) {
            if (-not $ms -or -not $ms.Nombre) { continue }
            if (Get-LocalUser -Name $ms.Nombre -ErrorAction SilentlyContinue) {
                Write-Info "$($ms.Nombre) (cuenta Microsoft) ya existe en este equipo: se ajustan sus grupos"
                Set-Grupos $ms.Nombre $ms.Grupos
                if ($ms.Imagen) { Set-ImagenCuenta $ms.Nombre }
            } else {
                Add-Pendiente ("Cuenta Microsoft '{0}': inicia sesion con su email y vuelve a ejecutar -Solo Usuarios,Carpetas,Compartidas,Ajustes,Navegadores,Outlook,Tareas,Inicio (grupos: {1})" -f $ms.Nombre, ($ms.Grupos -join ', '))
            }
        }
    }
}
