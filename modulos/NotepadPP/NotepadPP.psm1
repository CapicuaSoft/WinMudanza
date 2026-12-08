# Utilidades del modulo NotepadPP (complementos de Notepad++).

# Complementos que trae el instalador de Notepad++: no se guardan
$script:PluginsDeSerie = @('mimeTools', 'NppConverter', 'NppExport')

# Carpeta de instalacion de Notepad++ ($null si no esta instalado)
function Get-NotepadPPRuta {
    $candidatas = @()
    foreach ($vista in 'Registry64', 'Registry32') {
        try {
            $hklm = [Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine', $vista)
            $k = $hklm.OpenSubKey('SOFTWARE\Notepad++')
            if ($k) { $candidatas += [string]$k.GetValue(''); $k.Close() }
            $hklm.Close()
        } catch { }
    }
    $candidatas += (Join-Path $env:ProgramFiles 'Notepad++')
    if (${env:ProgramFiles(x86)}) { $candidatas += (Join-Path ${env:ProgramFiles(x86)} 'Notepad++') }
    foreach ($c in $candidatas) {
        if ($c -and (Test-Path -LiteralPath (Join-Path $c 'notepad++.exe'))) { return $c.TrimEnd('\') }
    }
    return $null
}

# Carpetas de complementos instalados (plugins\<Nombre>\<Nombre>.dll)
function Get-NotepadPPPlugins([string]$Ruta, [switch]$SinDeSerie) {
    return @(Get-ChildItem -LiteralPath (Join-Path $Ruta 'plugins') -Directory -ErrorAction SilentlyContinue | Where-Object {
        (Test-Path -LiteralPath (Join-Path $_.FullName "$($_.Name).dll")) -and -not ($SinDeSerie -and $script:PluginsDeSerie -contains $_.Name)
    })
}

# Arquitectura de un .exe/.dll segun su cabecera PE: 'x64', 'x86', 'ARM64' o $null si no se reconoce
function Get-ArquitecturaPE([string]$Archivo) {
    try {
        $fs = [IO.File]::OpenRead($Archivo)
        try {
            $br = New-Object IO.BinaryReader $fs
            $fs.Position = 0x3C
            $fs.Position = $br.ReadInt32() + 4
            switch ($br.ReadUInt16()) {
                0x8664 { return 'x64' }
                0x014C { return 'x86' }
                0xAA64 { return 'ARM64' }
            }
        } finally { $fs.Dispose() }
    } catch { }
    return $null
}

Export-ModuleMember -Function Get-NotepadPPRuta, Get-NotepadPPPlugins, Get-ArquitecturaPE
