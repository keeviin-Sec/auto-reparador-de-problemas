#!/usr/bin/env bash
# ==============================================================================
# Auto Reparador de Problemas - Kit de Soporte Tecnico N1/N2 (Linux & macOS)
# Detecta automaticamente el SO via `uname -s` y ejecuta comandos nativos.
# ==============================================================================

SO_RAW="$(uname -s)"
if [ "$SO_RAW" = "Darwin" ]; then
    SO="macOS"
else
    SO="Linux"
fi

NOMBRE_EQUIPO="$(hostname)"
USUARIO_ACTUAL="$(whoami)"
FECHA_INICIO="$(date '+%Y-%m-%d %H:%M:%S')"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
REPORT_DIR="$ROOT_DIR/reports"
HISTORIAL=()

registrar_log() {
    local msg="$1"
    local ts
    ts="$(date '+%H:%M:%S')"
    local linea="[$ts] $msg"
    HISTORIAL+=("$linea")
    echo "$linea"
}

mostrar_encabezado() {
    clear
    echo "=========================================================="
    echo "      AUTO REPARADOR DE PROBLEMAS (N1 / N2) - $SO"
    echo "=========================================================="
    echo "Equipo: $NOMBRE_EQUIPO | Usuario: $USUARIO_ACTUAL"
    echo "----------------------------------------------------------"
}

pausar() {
    echo ""
    read -r -p "Presiona Enter para continuar..." _
}

opcion_diagnostico_red() {
    mostrar_encabezado
    echo "[1] DIAGNOSTICO Y REPARACION DE RED POR CAPAS ($SO)"
    registrar_log "Iniciando diagnostico de red en $SO..."

    # 1. Revisar IPs locales y detectar APIPA (169.254.x.x)
    if [ "$SO" = "Linux" ]; then
        ips=$(ip -4 -o addr show | awk '$2 != "lo" {print $2 ": " $4}')
    else
        ips=$(ifconfig | awk '/^[a-z0-9]+:/{iface=$1} /inet / && $2!="127.0.0.1"{print iface " " $2}')
    fi

    if [ -n "$ips" ]; then
        while IFS= read -r linea_ip; do
            if echo "$linea_ip" | grep -q "169\.254\."; then
                registrar_log "ALERTA APIPA ($linea_ip): Sin respuesta del servidor DHCP."
            else
                registrar_log "OK IP -> $linea_ip"
            fi
        done <<< "$ips"
    else
        registrar_log "ALERTA: No se detectaron interfaces IPv4 activas."
    fi

    # 2. Probar Gateway por defecto
    if [ "$SO" = "Linux" ]; then
        gw=$(ip route show default | awk '/default/ {print $3; exit}')
    else
        gw=$(route -n get default 2>/dev/null | awk '/gateway:/ {print $2; exit}')
    fi

    if [ -n "$gw" ]; then
        if ping -c 2 -W 2 "$gw" >/dev/null 2>&1; then
            registrar_log "OK: Ping al Gateway ($gw) exitoso."
        else
            registrar_log "FALLA: El Gateway ($gw) no responde. Revisar cable/Wi-Fi."
        fi
    else
        registrar_log "ALERTA: No se encontro Puerta de Enlace (Gateway)."
    fi

    # 3. Probar salida IP publica (8.8.8.8)
    if ping -c 2 -W 2 8.8.8.8 >/dev/null 2>&1; then
        registrar_log "OK: Salida a Internet por IP (8.8.8.8) operativa."
    else
        registrar_log "FALLA: Sin salida a Internet (8.8.8.8 no responde)."
    fi

    # 4. Probar resolucion DNS
    if command -v nslookup >/dev/null 2>&1; then
        if nslookup google.com >/dev/null 2>&1; then
            registrar_log "OK: Resolucion DNS operativa (nslookup google.com)."
        else
            registrar_log "FALLA: Error de resolucion DNS."
        fi
    elif [ "$SO" = "Linux" ] && getent hosts google.com >/dev/null 2>&1; then
        registrar_log "OK: Resolucion DNS operativa (getent hosts google.com)."
    elif [ "$SO" = "macOS" ] && dscacheutil -q host -a name google.com | grep -q "ip_address"; then
        registrar_log "OK: Resolucion DNS operativa (dscacheutil)."
    else
        registrar_log "FALLA: No se pudo resolver google.com."
    fi

    echo ""
    read -r -p "Deseas limpiar la cache DNS ahora? (S/N): " resp
    if [[ "$resp" =~ ^[sS]$ ]]; then
        if [ "$SO" = "Linux" ]; then
            if command -v resolvectl >/dev/null 2>&1; then
                sudo resolvectl flush-caches && registrar_log "OK: Cache DNS limpiada (resolvectl)."
            elif command -v systemd-resolve >/dev/null 2>&1; then
                sudo systemd-resolve --flush-caches && registrar_log "OK: Cache DNS limpiada (systemd-resolve)."
            else
                registrar_log "INFO: Este Linux no usa systemd-resolved; revisa NetworkManager o dnsmasq."
            fi
        else
            sudo dscacheutil -flushcache
            sudo killall -HUP mDNSResponder 2>/dev/null
            registrar_log "OK: Cache DNS limpiada en macOS (mDNSResponder)."
        fi
    fi

    pausar
}

opcion_reparar_impresion() {
    mostrar_encabezado
    echo "[2] REPARACION DE COLA DE IMPRESION (CUPS)"
    registrar_log "Iniciando reparacion de cola de impresion ($SO)..."

    if command -v cancel >/dev/null 2>&1; then
        cancel -a 2>/dev/null && registrar_log "OK: Trabajos atascados cancelados (cancel -a)."
    fi

    if [ "$SO" = "Linux" ]; then
        if command -v systemctl >/dev/null 2>&1; then
            sudo systemctl stop cups 2>/dev/null
            sudo rm -f /var/spool/cups/d* /var/spool/cups/c* 2>/dev/null
            sudo systemctl start cups 2>/dev/null && registrar_log "OK: Servicio CUPS reiniciado y cola limpia." \
                || registrar_log "ERROR: No se pudo reiniciar CUPS (verifica si esta instalado)."
        else
            registrar_log "INFO: systemctl no disponible en este entorno."
        fi
    else
        sudo rm -f /var/spool/cups/d* /var/spool/cups/c* 2>/dev/null
        sudo killall -HUP cupsd 2>/dev/null || sudo launchctl kickstart -k system/org.cups.cupsd 2>/dev/null
        registrar_log "OK: Cola de impresion CUPS limpiada y reiniciada en macOS."
    fi

    pausar
}

opcion_rendimiento_limpieza() {
    mostrar_encabezado
    echo "[3] RENDIMIENTO, DISCO Y TEMPORALES"
    registrar_log "Consultando uso de disco y top procesos..."

    disco_info=$(df -h / | awk 'NR==2 {print "Usado=" $3 " | Libre=" $4 " | Uso=" $5}')
    registrar_log "Disco /: $disco_info"

    echo ""
    echo "Top 5 procesos con mayor uso de CPU:"
    if [ "$SO" = "Linux" ]; then
        ps aux --sort=-%cpu | head -n 6
    else
        ps aux -r | head -n 6
    fi

    echo ""
    read -r -p "Deseas limpiar archivos temporales propios en /tmp (>1 dia)? (S/N): " resp
    if [[ "$resp" =~ ^[sS]$ ]]; then
        cantidad=$(find /tmp -maxdepth 2 -user "$USUARIO_ACTUAL" -type f -mtime +0 2>/dev/null | wc -l | tr -d ' ')
        find /tmp -maxdepth 2 -user "$USUARIO_ACTUAL" -type f -mtime +0 -delete 2>/dev/null
        registrar_log "OK: Limpieza segura de /tmp ejecutada ($cantidad archivos propios evaluados)."
    fi

    pausar
}

opcion_salud_sistema() {
    mostrar_encabezado
    echo "[4] SERVICIOS CRITICOS Y SALUD DEL SISTEMA ($SO)"
    registrar_log "Revisando estado de servicios y errores recientes..."

    if [ "$SO" = "Linux" ]; then
        for svc in NetworkManager systemd-resolved cups ssh; do
            if systemctl list-unit-files | grep -q "^${svc}\.service"; then
                estado=$(systemctl is-active "$svc" 2>/dev/null)
                registrar_log "Servicio $svc: $estado"
            fi
        done
        echo ""
        echo "Ultimos 5 errores del sistema (journalctl):"
        journalctl -p err -n 5 --no-pager 2>/dev/null || echo "(Requiere permisos sudo o journalctl no disponible)"
    else
        echo "Version macOS:"
        sw_vers
        echo ""
        registrar_log "Uptime: $(uptime)"
        registrar_log "macOS $(sw_vers -productVersion) verificado."
    fi

    pausar
}

opcion_exportar_reporte() {
    mostrar_encabezado
    echo "[5] EXPORTAR REPORTE PARA TICKET"
    mkdir -p "$REPORT_DIR"

    local ts archivo
    ts="$(date '+%Y%m%d_%H%M%S')"
    archivo="$REPORT_DIR/REPORTE_SOPORTE_${SO}_${NOMBRE_EQUIPO}_${ts}.txt"

    {
        echo "=========================================================="
        echo "REPORTE DE DIAGNOSTICO - AUTO REPARADOR ($SO)"
        echo "=========================================================="
        echo "Equipo:         $NOMBRE_EQUIPO"
        echo "Usuario:        $USUARIO_ACTUAL"
        echo "Inicio sesion:  $FECHA_INICIO"
        echo "Exportado:      $(date '+%Y-%m-%d %H:%M:%S')"
        echo "----------------------------------------------------------"
        echo "HISTORIAL DE PRUEBAS Y ACCIONES:"
        echo ""
        for linea in "${HISTORIAL[@]}"; do
            echo "$linea"
        done
    } > "$archivo"

    echo ""
    echo "Reporte guardado exitosamente en:"
    echo "$archivo"
    pausar
}

while true; do
    mostrar_encabezado
    echo "1. Diagnostico y reparacion de red (IP/APIPA, Gateway, DNS)"
    echo "2. Reparar cola de impresion (CUPS)"
    echo "3. Rendimiento, disco y limpieza de temporales"
    echo "4. Servicios criticos y salud del sistema"
    echo "5. Exportar reporte .txt listo para adjuntar al ticket"
    echo "0. Salir"
    echo ""
    read -r -p "Selecciona una opcion: " opcion

    case "$opcion" in
        1) opcion_diagnostico_red ;;
        2) opcion_reparar_impresion ;;
        3) opcion_rendimiento_limpieza ;;
        4) opcion_salud_sistema ;;
        5) opcion_exportar_reporte ;;
        0) echo "Saliendo del Auto Reparador..."; exit 0 ;;
        *) echo "Opcion invalida."; sleep 1 ;;
    esac
done
