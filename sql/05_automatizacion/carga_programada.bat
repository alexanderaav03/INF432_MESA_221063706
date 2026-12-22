@echo off
REM Trabajo programado de la carga completa (lo ejecuta el Programador de tareas de Windows)
cd /d C:\INF432_MESA_221063706
call .venv\Scripts\activate.bat
python sql\05_automatizacion\carga_completa.py incremental >> sql\05_automatizacion\registro_cargas.log 2>&1