Auto Reparador de Problemas

Kit interactivo de diagnóstico y remediación rápida para Soporte Técnico desarrollado en PowerShell nativo para entornos Windows 10 y 11.

Su objetivo es reducir el tiempo medio de atención (MTTR) en incidencias cotidianas (conectividad de red, colas de impresión atascadas, saturación de recursos y políticas de grupo) y estandarizar la documentación generando reportes .txt listos para adjuntar al ticket en Jira, Zendesk o ServiceNow.

Características Principales

Lanzador Windows (Iniciar_Reparador.bat): Permite ejecutar la herramienta con un simple doble clic. Verifica automáticamente si existen privilegios de Administrador (solicitando elevación UAC si hace falta) y ejecuta el script con -ExecutionPolicy Bypass únicamente para esa sesión.

Diagnóstico y Reparación de Red por Capas:

Detecta direcciones APIPA (169.254.x.x) causadas por fallas de DHCP.

Valida conectividad local hacia el Gateway, salida pública (8.8.8.8) y resolución DNS (Resolve-DnsName).

Ofrece limpieza de caché DNS y renovación de concesión IP (flushdns, release, renew).

Reparación de Cola de Impresión (Spooler): Detiene el servicio, limpia trabajos corruptos en spool\PRINTERS y reinicia el servicio de forma segura.

Revisión de Rendimiento y Limpieza: Muestra espacio libre en disco C:, el Top 5 de procesos con mayor consumo de CPU/RAM y permite limpiar archivos temporales (%TEMP%).

Servicios Críticos y Políticas de Grupo: Verifica el estado de servicios clave (Dhcp, Dnscache, Spooler, wuauserv, EventLog) y permite ejecutar gpupdate /force.

Exportación de Reporte para Ticket: Guarda un archivo .txt en la carpeta reports/ con el nombre del equipo, usuario, hora y el historial completo de pruebas y resultados.
