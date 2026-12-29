@echo off
title Auto Reparador de Problemas - Lanzador

:: Verificar permisos de Administrador y auto-elevar si hace falta
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Solicitando permisos de Administrador...
    powershell -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

:: Cambiar al directorio donde vive este .bat y ejecutar el script PowerShell
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0src\auto_reparador.ps1"
