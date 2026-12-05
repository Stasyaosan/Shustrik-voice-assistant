#!/usr/bin/env bash

# Переходим в директорию, где находится сам скрипт
cd "$(dirname "$0")" || exit 1

if [ ! -f ".venv/bin/python" ]; then
    echo "[Ошибка] Виртуальное окружение .venv не найдено!"
    exit 1
fi

echo "Запуск ассистента..."
.venv/bin/python start.py
