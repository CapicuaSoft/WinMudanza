# CLAUDE.md

Guía para Claude Code al trabajar en este repositorio.

## Propósito

WinMudanza (antes OptimizarHP2; v2 de `C:\Proyectos\OptimizarHP`, que queda solo como referencia) configura un Windows 11 recién instalado y traslada configuración entre equipos: **Extraer** (equipo actual → `config\*.psd1` editables) y **Aplicar** (`config\` → equipo nuevo). Debe poder usarlo otra persona: nada específico de un equipo en el código.

## Comandos

```powershell
.\pruebas\Probar-Sintaxis.ps1                                  # SIEMPRE tras editar: sintaxis + BOM + .psd1
.\WinMudanza.ps1 -Accion Aplicar -WhatIf -DirConfig .\ejemplos
.\WinMudanza.ps1 -Accion Extraer -DirConfig <scratchpad>\config   # solo lee el equipo
```

No ejecutar `Aplicar` real en el equipo del usuario: usar `-WhatIf`, o Windows Sandbox (`pruebas\Abrir-Sandbox.ps1`). Al probar módulos con rutas redirigidas (p. ej. `RutaSteam`), **verificar antes de aplicar** que la ruta apunta a la copia de prueba.

## Arquitectura

Ver `docs\DESARROLLO.md`. Resumen:
- `modulos\*.ps1` devuelven una tabla `@{ Nombre; Descripcion; Orden; DependeDe; ArchivoConfig; Extraer = {param($Ctx)}; Aplicar = {param($Ctx)} }`.
- `modulos\Ajustes\NN_*.ps1` (hijos del módulo Ajustes) devuelven `@{ Clave; Nombre; Aplicar = {param($Cfg,$Ctx)} }`, activados por `config\ajustes.psd1`.
- `lib\Comun.psm1`: `Invoke-Cambio`, `Set-RegValor`, `Invoke-EnPerfiles`, mensajes, `Add-Pendiente`, cuentas portables.
- `lib\Psd1.psm1` (escribir .psd1). En `lib\` solo lo común a varios módulos.
- Lo que usa un solo módulo va en `modulos\<Módulo>\` (hijos): `modulos\Steam\Vdf.psm1` (VDF binario/texto). Los `modulos\*\*.psm1` se importan automáticamente.

## Reglas

- **Todo cambio del sistema pasa por `Invoke-Cambio` o `Set-RegValor`** (si no, la simulación lo ejecutaría).
- Nunca `New-Item -Force` sobre una clave de registro existente (la vacía): usar `Set-RegValor`.
- Módulos repetibles: detectar lo ya aplicado y mostrarlo con `Write-Omitido`.
- Windows PowerShell 5.1: sin `??`, `?:`, `&&`, `ConvertFrom-Json -AsHashtable`.
- **UTF-8 con BOM** en `.ps1/.psm1/.psd1`. Tras editar con herramientas que no lo garanticen:
  ```powershell
  Get-ChildItem -Recurse -Include *.ps1,*.psm1,*.psd1 | ? FullName -notmatch '\\(config|logs)\\' |
    % { $t=[IO.File]::ReadAllText($_.FullName,[Text.Encoding]::UTF8); [IO.File]::WriteAllText($_.FullName,$t,(New-Object Text.UTF8Encoding $true)) }
  ```
- Mensajes de consola sin tildes; documentación (`.md`) en español con tildes.
- Cada cambio de funcionalidad se documenta en `docs\` (MODULOS, CONFIGURACION) y `CHANGELOG.md`, con ejemplo en `ejemplos\` si cambia un formato.
- En `config\` solo se versionan `perfil.psd1` y `ajustes.psd1`; lo extraído y `logs\` están en `.gitignore` (contraseñas en texto plano). Nunca usar `git add -f` en `config\`. Commits solo cuando el usuario lo pida.

## Decisiones del usuario (no reabrir sin que lo pida)

- Se conservan los ajustes 01–04 y 07 de v1 (aquí 01–05); se descartaron bloatware/servicios/telemetría (05 v1) y privacidad (06 v1) y los modos Personal/Empresarial.
- Contraseñas de usuarios en texto plano en `usuarios.psd1`. Cuentas Microsoft: pendientes manuales.
- Paquetes: winget (solo fuente winget) + npm, pip, dotnet tool, módulos PowerShell.
- Ajustes de usuario, UniGetUI: todos los perfiles + Default. Steam: cuentas detectadas; Steam y emuladores se instalan a mano.
- Edge: si las directivas obligatorias no aplican sin dominio, usar `TipoDirectiva = 'Recomendada'`.
- Versión 1.0.0 publicada el 2026-11-22, 1.1.0 el 2026-11-23, 1.1.1 el 2026-11-30, 1.2.0 el 2026-12-04 y 1.3.0 el 2026-12-07 (tags y releases en GitHub); los cambios siguientes van en una versión nueva del CHANGELOG. «Acerca de» (menú 9, `-Accion AcercaDe`) con licencia LGPL 2.1 y donativo (PayPal), como en ModoSofá. Incluye, a pedido del usuario: Revisar antes de formatear, Copiar fuera de C: (`CopiarA = 'D:\WinMudanza'`), lanzador `.cmd`, continuar tras reiniciar, contraseñas por pantalla, Comparar, Sandbox automático; módulos Wifi, UnidadesRed, Impresoras, Hosts, Entorno, Desarrollo; ajuste 06 PowerShell (RemoteSigned, NuGet+PSGallery, TLS 1.2, doble clic); ajuste 07 Escritorio remoto (permitir, NLA, reglas del Firewall por recurso; en Home solo avisa). Wi-Fi y claves SSH en texto plano en `config\` (como las contraseñas).
- Características de Windows: solo activar, nunca desactivar. Sin capacidades (OpenSSH, Paint, idiomas…) ni distribuciones de WSL.
- Office: módulo propio con la Office Deployment Tool, instalación silenciosa; activación manual. `C:\Proyectos\InstalarOffice` queda intacto como referencia.
- Ejecución por menú y por parámetros; formato `.psd1`. Repositorio público en GitHub, en la organización CapicuaSoft: https://github.com/CapicuaSoft/WinMudanza (rama `main`; commits con el email noreply de GitHub, nunca el personal).
- Paquetes: winget con `--scope machine` y, si no hay instalador para todos (`0x8A150010`), por usuario con aviso. npm y dotnet tool se quedan por usuario. Lo de Chocolatey/Scoop que winget no reconoce se sugiere **comentado** en `paquetes.psd1`.
- git-flow: git-flow-next (`GitTower.GitFlowNext`, winget, `--scope machine`) si se instala Git y `git flow` no funciona; interruptor `Winget.GitFlow` en `paquetes.psd1`. Probado en el equipo del usuario: funciona. Con Git, también `git config --system core.autocrlf false` y `core.longpaths true` (`Winget.GitConfig`). Ajuste 08 Rutas largas (`LongPathsEnabled`). Ajuste 04: «Finalizar tarea» en la barra (`FinalizarTareaEnBarra`).
- UniGetUI como administrador: tarea `\Personal\UniGetUI` (al iniciar sesión, privilegios más altos, `--daemon`; la traslada Tareas) y el módulo UniGetUI quita la entrada `Run` (`QuitarInicioAutomatico`).
- Módulo Menus (tras Paquetes, config en `ajustes.psd1` sección `Menus`): «Abrir en Claude» (Claude Code), VS Code, Everything, WinMerge, Sourcetree («Abrir en Sourcetree», `SourceTree.exe -f`). Sin menú de Claude Desktop (probado: `claude-desktop.exe` no abre carpetas). También oculta (sin borrar) «Abrir en Terminal» (CLSID en `Shell Extensions\Blocked`) «Open Git GUI/Bash here» y «Abrir con Visual Studio» de VS 2022/2026 (verbo `AnyCode`) con `LegacyDisable`, después de instalar Git.
- Extraer no reescribe un archivo de `config\` si su contenido no cambia (conserva la fecha; la fecha de la cabecera no cuenta).
- Módulos Navegadores (favoritos Chromium + Firefox, todos los perfiles; solo se restauran si el perfil del navegador está vacío, si no HTML como pendiente) y Outlook (firmas; cuentas y .pst solo como pendientes: no se copia el perfil ni contraseñas).
- Módulo Inicio: menú Inicio (copia exacta de `start2.bin`) y barra de tareas (accesos + `Taskband`), una vez por usuario (marca en `HKCU\Software\WinMudanza\Inicio`); carpeta Inicio y accesos del escritorio del usuario y comunes (solo lo que falte; documentos del escritorio no); iconos de Windows y posiciones del escritorio una vez. Sin entradas `Run`. Todos los perfiles. Revisar no avisa de carpetas no estándar de C: (decidido: no).
- Usuarios: imagen de la cuenta (locales y Microsoft) en `config\usuarios\<usuario>\`; se restaura solo si la cuenta no tiene ya una.
- Inicio también crea los escritorios virtuales (cantidad y nombres, vía `VirtualDesktopIDs`, una vez por usuario). Desarrollo guarda `NuGet.Config`. Módulo NotepadPP: complementos no de serie (carpeta `plugins\` de Notepad++, solo los que falten) y su configuración del usuario.
- Módulos Carpetas (User Shell Folders fuera del perfil y no OneDrive; no mueve archivos) y Tareas (carpetas de `CarpetasTareas` en `perfil.psd1`, por defecto `\Personal\`; cuentas por nombre).
