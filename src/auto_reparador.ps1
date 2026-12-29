# ==============================================================================
# Auto Reparador de Problemas - Kit de Soporte Tecnico N1/N2
# Desarrollado para Windows 10/11 (PowerShell 5.1+)
# ==============================================================================

# Configuracion de reporte en memoria para exportar al ticket
$global:FechaInicio = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$global:NombreEquipo = $env:COMPUTERNAME
$global:UsuarioActual = $env:USERNAME
$global:RegistroAcciones = New-Object System.Collections.Generic.List[string]

function Registrar-Log {
    param([string]$Mensaje)
    $ts = Get-Date -Format "HH:mm:ss"
    $linea = "[$ts] $Mensaje"
    $global:RegistroAcciones.Add($linea)
    Write-Host $linea
}

function Mostrar-Encabezado {
    Clear-Host
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "           AUTO REPARADOR DE PROBLEMAS                    " -ForegroundColor Cyan
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "Equipo: $global:NombreEquipo | Usuario: $global:UsuarioActual" -ForegroundColor Gray
    Write-Host "----------------------------------------------------------" -ForegroundColor Gray
}

function Opcion-DiagnosticoRed {
    Mostrar-Encabezado
    Write-Host "[1] DIAGNOSTICO Y REPARACION DE RED POR CAPAS" -ForegroundColor Yellow
    Registrar-Log "Iniciando diagnostico de red..."

    # 1. Revisar configuracion IP y detectar APIPA (169.254.x.x)
    $adaptadores = Get-NetIPAddress -AddressFamily IPv4 | Where-Object {
        $_.IPAddress -ne "127.0.0.1" -and $_.PrefixOrigin -ne "WellKnown"
    }

    foreach ($ad in $adaptadores) {
        $ip = $ad.IPAddress
        $ifAlias = $ad.InterfaceAlias
        if ($ip -like "169.254.*") {
            Registrar-Log "ALERTA [$ifAlias]: IP APIPA detectada ($ip). Sin respuesta del servidor DHCP."
        } else {
            Registrar-Log "OK [$ifAlias]: IP asignada -> $ip"
        }
    }

    # 2. Probar Gateway por defecto
    $ruta = Get-NetRoute -DestinationPrefix "0.0.0.0/0" | Select-Object -First 1
    if ($ruta) {
        $gw = $ruta.NextHop
        $pingGw = Test-Connection -ComputerName $gw -Count 2 -Quiet -ErrorAction SilentlyContinue
        if ($pingGw) {
            Registrar-Log "OK: Ping al Gateway ($gw) exitoso."
        } else {
            Registrar-Log "FALLA: El Gateway ($gw) no responde. Revisar cable/Wi-Fi o switch."
        }
    } else {
        Registrar-Log "ALERTA: No se encontro Puerta de Enlace (Gateway) configurada."
    }

    # 3. Probar salida IP publica (8.8.8.8)
    $pingExt = Test-Connection -ComputerName "8.8.8.8" -Count 2 -Quiet -ErrorAction SilentlyContinue
    if ($pingExt) {
        Registrar-Log "OK: Salida a Internet por IP (8.8.8.8) operativa."
    } else {
        Registrar-Log "FALLA: Sin salida a Internet (8.8.8.8 no responde)."
    }

    # 4. Probar resolucion DNS
    try {
        $dns = Resolve-DnsName -Name "google.com" -ErrorAction Stop | Select-Object -First 1
        Registrar-Log "OK: Resolucion DNS operativa (google.com -> $($dns.IPAddress))."
    } catch {
        Registrar-Log "FALLA: Error de resolucion DNS. Posible problema con servidor DNS."
    }

    Write-Host ""
    $reparar = Read-Host "Deseas ejecutar limpieza DNS y renovacion DHCP? (S/N)"
    if ($reparar -match "^[sS]$") {
        Registrar-Log "Ejecutando ipconfig /flushdns, /release y /renew..."
        ipconfig /flushdns | Out-Null
        ipconfig /release | Out-Null
        ipconfig /renew | Out-Null
        Registrar-Log "OK: Cache DNS limpiada y concesion IP renovada."
    }

    Pause
}

function Opcion-RepararImpresion {
    Mostrar-Encabezado
    Write-Host "[2] REPARACION DE COLA DE IMPRESION (SPOOLER)" -ForegroundColor Yellow
    Registrar-Log "Iniciando reparacion de cola de impresion..."

    try {
        Write-Host "Deteniendo servicio Spooler..."
        Stop-Service -Name Spooler -Force -ErrorAction Stop
        Registrar-Log "OK: Servicio Spooler detenido."

        $rutaSpool = "$env:WINDIR\System32\spool\PRINTERS\*"
        Remove-Item -Path $rutaSpool -Force -ErrorAction SilentlyContinue
        Registrar-Log "OK: Archivos temporales de impresion eliminados."

        Start-Service -Name Spooler -ErrorAction Stop
        Registrar-Log "OK: Servicio Spooler iniciado nuevamente."
    } catch {
        Registrar-Log "ERROR: No se pudo reiniciar el Spooler. Verifica permisos de Administrador. Detalle: $($_.Exception.Message)"
    }

    Pause
}

function Opcion-RendimientoYLimpieza {
    Mostrar-Encabezado
    Write-Host "[3] RENDIMIENTO, DISCO Y LIMPIEZA DE TEMPORALES" -ForegroundColor Yellow
    Registrar-Log "Consultando estado de disco y top procesos..."

    # Espacio en disco C:
    $disco = Get-PSDrive -Name C -ErrorAction SilentlyContinue
    if ($disco) {
        $libreGB = [math]::Round($disco.Free / 1GB, 2)
        $usadoGB = [math]::Round($disco.Used / 1GB, 2)
        Registrar-Log "Disco C: Usado = $usadoGB GB | Libre = $libreGB GB"
    }

    # Top 5 procesos por CPU
    Write-Host "`nTop 5 procesos con mayor uso de CPU:" -ForegroundColor Cyan
    Get-Process | Sort-Object CPU -Descending | Select-Object -First 5 Name, Id, @{Name="CPU_Seg";Expression={[math]::Round($_.CPU,2)}}, @{Name="RAM_MB";Expression={[math]::Round($_.WorkingSet64 / 1MB, 1)}} | Format-Table -AutoSize

    $limpiar = Read-Host "Deseas limpiar archivos temporales del usuario (%TEMP%)? (S/N)"
    if ($limpiar -match "^[sS]$") {
        $archivos = Get-ChildItem -Path $env:TEMP -Recurse -Force -ErrorAction SilentlyContinue
        $cantidad = ($archivos | Measure-Object).Count
        Remove-Item -Path "$env:TEMP\*" -Recurse -Force -ErrorAction SilentlyContinue
        Registrar-Log "OK: Limpieza de %TEMP% ejecutada ($cantidad elementos evaluados; archivos en uso fueron omitidos)."
    }

    Pause
}

function Opcion-PoliticasYSalud {
    Mostrar-Encabezado
    Write-Host "[4] POLITICAS DE GRUPO Y SERVICIOS CRITICOS" -ForegroundColor Yellow
    Registrar-Log "Revisando servicios criticos de Windows..."

    $servicios = @("Dhcp", "Dnscache", "Spooler", "wuauserv", "EventLog")
    foreach ($svc in $servicios) {
        $estado = Get-Service -Name $svc -ErrorAction SilentlyContinue
        if ($estado) {
            Registrar-Log "Servicio $($estado.Name): $($estado.Status)"
        }
    }

    Write-Host ""
    $gp = Read-Host "Deseas forzar actualizacion de politicas de grupo (gpupdate /force)? (S/N)"
    if ($gp -match "^[sS]$") {
        Registrar-Log "Ejecutando gpupdate /force..."
        gpupdate /force
        Registrar-Log "OK: Actualizacion de politicas solicitada."
    }

    Pause
}

function Opcion-ExportarReporte {
    Mostrar-Encabezado
    Write-Host "[5] EXPORTAR REPORTE PARA TICKET" -ForegroundColor Yellow

    $carpetaReportes = Join-Path (Split-Path $PSScriptRoot -Parent) "reports"
    if (-not (Test-Path $carpetaReportes)) {
        New-Item -ItemType Directory -Path $carpetaReportes -Force | Out-Null
    }

    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $archivoReporte = Join-Path $carpetaReportes "REPORTE_SOPORTE_${global:NombreEquipo}_${timestamp}.txt"

    $contenido = @(
        "=========================================================="
        "REPORTE DE DIAGNOSTICO - AUTO REPARADOR DE PROBLEMAS"
        "=========================================================="
        "Equipo:         $global:NombreEquipo"
        "Usuario:        $global:UsuarioActual"
        "Inicio sesion:  $global:FechaInicio"
        "Exportado:      $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
        "----------------------------------------------------------"
        "HISTORIAL DE PRUEBAS Y ACCIONES:"
        ""
    )
    $contenido += $global:RegistroAcciones

    $contenido | Out-File -FilePath $archivoReporte -Encoding UTF8
    Write-Host "`nReporte guardado exitosamente en:" -ForegroundColor Green
    Write-Host $archivoReporte -ForegroundColor White
    Pause
}

# Bucle principal del menu
do {
    Mostrar-Encabezado
    Write-Host "1. Diagnostico y reparacion de red (IP/APIPA, Gateway, DNS)"
    Write-Host "2. Reparar cola de impresion (Reiniciar Spooler y limpiar)"
    Write-Host "3. Rendimiento, disco y limpieza de temporales (%TEMP%)"
    Write-Host "4. Servicios criticos y politicas de grupo (gpupdate /force)"
    Write-Host "5. Exportar reporte .txt listo para adjuntar al ticket"
    Write-Host "0. Salir"
    Write-Host ""
    $opcion = Read-Host "Selecciona una opcion"

    switch ($opcion) {
        "1" { Opcion-DiagnosticoRed }
        "2" { Opcion-RepararImpresion }
        "3" { Opcion-RendimientoYLimpieza }
        "4" { Opcion-PoliticasYSalud }
        "5" { Opcion-ExportarReporte }
        "0" { Write-Host "Saliendo del Auto Reparador..." -ForegroundColor Green }
        default { Write-Host "Opcion invalida." -ForegroundColor Red; Start-Sleep -Seconds 1 }
    }
} while ($opcion -ne "0")
