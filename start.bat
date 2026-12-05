@echo off
chcp 65001 > nul
cd /d "%~dp0"

if not exist ".venv\Scripts\python.exe" (
    echo [Ошибка] Виртуальное окружение .venv не найдено!
    pause
    exit /b 1
)

echo Запуск ассистента...
".venv\Scripts\python.exe" start.py

pause
