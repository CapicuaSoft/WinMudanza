# EJEMPLO. El archivo real lo genera Extraer en config
otepadpp.psd1 junto con
# config
otepadpp\ (plugins\<Nombre>\ y config\). Aqui no hay carpetas de ejemplo.
#
# Plugins: complementos que se copian a la carpeta plugins\ de Notepad++ si no estan ya.
# Configuracion: $true = copiar la configuracion de los complementos al usuario que ejecuta.

@{
    Plugins       = @(
        # 'ComparePlus'
        # 'JSTool'
    )
    Configuracion = $false
}
