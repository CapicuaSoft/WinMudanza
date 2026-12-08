# Cambios

## 1.3.0 — 2026-12-07

### Módulos
- **Inicio**: guarda los escritorios virtuales de cada usuario (cuántos y su nombre) y, una vez por usuario, crea los que falten y les pone nombre. Campo `Escritorios` en `inicio.psd1`.
- **Desarrollo**: guarda los orígenes de paquetes de NuGet (`%APPDATA%\NuGet\NuGet.Config` y `%APPDATA%\NuGet\config\`).
- **NotepadPP** (nuevo): complementos de Notepad++ que no trae el instalador y su configuración (`notepadpp.psd1` y `config\notepadpp\`). Copia los que falten; avisa si Notepad++ no está instalado o está abierto, o si un complemento es de otra arquitectura.

## 1.2.0 — 2026-12-04

### Acciones
- **Extraer**: si un archivo de configuración (`config\*.psd1`, `paquetes_no_reinstalables.txt`) ya existe y su contenido no cambia, no se reescribe y conserva su fecha. La fecha y hora de extracción de la cabecera no cuenta como cambio.

### Módulos
- **Usuarios**: extrae la imagen de cada cuenta (locales y Microsoft) a `config\usuarios\<usuario>\` y la restaura en el equipo nuevo si la cuenta aún no tiene imagen. Campo `Imagen` en `usuarios.psd1`.
- **Menus**: `QuitarVisualStudio` oculta (sin borrar) «Abrir con Visual Studio» de Visual Studio 2022/2026 (verbo `AnyCode`). VS Code no se toca.

## 1.1.1 — 2026-11-30

### Módulos
- **Ajustes 04 Explorador**: `OcultarOneDriveNavegacion` también oculta OneDrive en la vista de 32 bits del registro (`Wow6432Node`). Sin esto seguía apareciendo en los diálogos Abrir/Guardar de los programas de 32 bits, y a veces en el propio panel del Explorador.

## 1.1.0 — 2026-11-23

### Proyecto
- El repositorio pasa a la organización **CapicuaSoft**: https://github.com/CapicuaSoft/WinMudanza (la dirección anterior redirige aquí).
- **Acerca de** (opción 9 del menú, o `-Accion AcercaDe`): versión, licencia LGPL 2.1, enlace al proyecto y donativo opcional.
- README con la última versión para descargar, el donativo y el copyright.

### Módulos
- **Ajustes 04 Explorador**: `OcultarGaleriaNavegacion` quita Galería del panel lateral del Explorador, y `OcultarOneDriveNavegacion` quita también las cuentas de OneDrive de trabajo o escuela, no solo la personal. Ambos para todos los perfiles.

## 1.0.0 — 2026-11-22

Primera versión. Sustituye a OptimizarHP (v1), que queda solo como referencia.

### Acciones
- **Extraer** (equipo actual → `config\*.psd1` editables) y **Aplicar** (configuración → equipo nuevo).
- **Revisar** (también al final de Extraer): avisa de lo que la configuración necesita y está en C: (carpetas compartidas, juegos no-Steam, la propia configuración).
- **Copiar** y `CopiarA` en `perfil.psd1`: copia WinMudanza con su configuración fuera de C: (por defecto `D:\WinMudanza`, automáticamente tras Extraer).
- **Comparar**: diferencias entre la configuración y el equipo (Aplicar simulado).
- Simulación de Aplicar (`-WhatIf`) sin cambiar nada; `Set-RegValor` solo escribe (y solo muestra) diferencias reales.
- **Continuar tras reiniciar**: si un módulo lo necesita (Características), Aplicar se detiene, programa la continuación y sigue sola al iniciar sesión. `ContinuarTrasReinicio` en `perfil.psd1` y `-SinReiniciar`.

### Módulos
- **Ajustes**: 01 menú contextual clásico, 02 terminales (incluye `.bat`), 03 Edge (con opción de directivas **recomendadas**), 04 Explorador (incluye «Finalizar tarea» en la barra de tareas), 05 energía, 06 PowerShell (`RemoteSigned`, NuGet + PSGallery de confianza, TLS 1.2 en .NET, doble clic en `.ps1` ejecuta), 07 Escritorio remoto (permitir conexiones, NLA y reglas del Firewall; avisa en Windows Home), 08 rutas largas (`LongPathsEnabled`). Los ajustes de usuario se aplican a **todos los perfiles** y al perfil **Default**.
- **Usuarios**: cuentas locales con sus grupos; las contraseñas `'CAMBIAR'` se piden por pantalla. Las cuentas Microsoft quedan como pendientes.
- **Carpetas**: Descargas, Documentos, Música… de cada usuario que no están en su sitio por defecto (p. ej. en `D:`); se vuelven a apuntar ahí sin mover archivos.
- **Compartidas**: recursos compartidos y permisos NTFS.
- **Características**: activa las características de Windows que falten (Hyper-V, WSL, Sandbox, .NET 3.5…). Nunca desactiva ninguna.
- **Paquetes**: winget, npm, pip, dotnet tool y módulos PowerShell. winget instala para todos los usuarios (`--scope machine`) si el paquete lo permite; si no, para el usuario y avisa. Extraer lista lo instalado solo para un usuario y sugiere comentado el equivalente en winget de lo instalado con Chocolatey o Scoop. Si se instala Git y `git flow` no funciona (Git for Windows ya no lo incluye desde la 2.51.1), instala git-flow-next (`GitTower.GitFlowNext`) y lo comprueba. También configura Git para todos los usuarios: `core.autocrlf false` (no cambia los saltos de línea) y `core.longpaths true` (`Winget.GitConfig`).
- **Menus**: menús contextuales que winget no añade, solo si el programa está instalado: «Abrir en Claude» (Claude Code), «Abrir con Code», «Buscar con Everything...», la extensión de WinMerge y «Abrir en Sourcetree». También oculta, tras instalar Git y Windows Terminal, «Abrir en Terminal», «Open Git GUI here» y «Open Git Bash here».
- **Office**: instala Microsoft 365 / Office en silencio con la Office Deployment Tool oficial (`setup.exe` verificado por firma). La activación queda como pendiente manual. Paquetes no instala `Microsoft.Office` con winget si este módulo se encarga.
- **UniGetUI**: su configuración, en todos los perfiles y Default. Si lo inicia una tarea programada (por ejemplo, como administrador al iniciar sesión, trasladada por Tareas), quita su inicio automático normal (`QuitarInicioAutomatico`).
- **Steam**: imágenes, juegos no-Steam, colecciones y opciones de lanzamiento, con respaldos `*.wmud.bak`.
- **Wifi**, **UnidadesRed**, **Impresoras**, **Hosts**, **Entorno** (variables y PATH) y **Desarrollo** (`.gitconfig`, `.ssh`, perfiles de PowerShell, Windows Terminal, VS Code).
- **Navegadores**: favoritos de Edge, Chrome, Brave, Vivaldi, Opera y Firefox de cada usuario; se restauran si el perfil del navegador no tiene, y si no, queda un `favoritos.html` para importar.
- **Outlook**: firmas de Outlook clásico; las cuentas de correo (con servidores IMAP/POP) y los `.pst` quedan como pendientes.
- **Tareas**: tareas programadas de `\Personal\` (configurable con `CarpetasTareas`), con las cuentas por nombre para que funcionen en el equipo nuevo.
- **Inicio**: anclados del menú Inicio, de la barra de tareas y del Explorador (carpetas de Acceso rápido y archivos en Favoritos, de todos los usuarios), iconos del escritorio (accesos, iconos de Windows visibles y su posición) y programas de la carpeta Inicio de cada usuario.

### Uso
- Menú interactivo y parámetros `-Accion`, `-Solo`, `-Omitir` (también como lista separada por comas), `-WhatIf`, `-DirConfig`, `-SinConfirmar`, `-SinReiniciar`.
- **`WinMudanza.cmd`**: lanzador de doble clic que pide Administrador y evita la directiva de ejecución.
- `config\perfil.psd1` elige los módulos y `config\ajustes.psd1` los ajustes; lo extraído queda fuera de git.
- Resumen final por módulo con errores, avisos y **pendientes**; log por ejecución en `logs\`.
- Documentación en `docs\`, ejemplos en `ejemplos\`, `Get-Help`.
- Pruebas: `pruebas\Probar-Sintaxis.ps1` y `pruebas\Abrir-Sandbox.ps1` (`-Probar`: prueba automática en Sandbox con `config\sandbox` generado).

### Respecto a OptimizarHP (v1)
- Los errores de cada paso llegan al resumen (antes siempre mostraba "OK").
- Ya no se usa `New-Item -Force` sobre claves existentes (borraba directivas de Edge al repetir).
- El plan Alto Rendimiento oculto se crea con su GUID estándar, de modo que se puede activar, y se muestra como activado solo después de activarlo.
- Se eliminan bloatware, servicios, tareas, telemetría, Copilot y seguridad (05 de v1), privacidad de aplicaciones (06 de v1) y los modos Personal / Empresarial.
