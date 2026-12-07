@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion

REM ============================================================
REM Python 3.12 — venv, requirements,
REM выбор онлайн/локальных моделей (.env),
REM скачивание Vosk (GitHub), Silero TTS (CDN),
REM paraphrase-multilingual-MiniLM-L12-v2 (hf-mirror.com),
REM запуск start.py
REM ============================================================

REM --- Настройки Python ---
set "PYTHON_VERSION=3.12"
set "VENV_DIR=.venv"
set "REQUIREMENTS_CPU=requirements_cpu.txt"
set "REQUIREMENTS_CUDA=requirements_cuda.txt"
set "MAIN_SCRIPT=start.py"
set "ENV_FILE=.env"

REM --- Общая папка моделей ---
set "MODELS_DIR=utils\models"

REM --- Модель Vosk (GitHub-зеркало) ---
set "VOSK_MODEL=vosk-model-small-ru-0.22"
set "VOSK_MODEL_PATH=%MODELS_DIR%\%VOSK_MODEL%"
set "VOSK_URL=https://github.com"
set "VOSK_ZIP=%TEMP%\%VOSK_MODEL%.zip"

REM --- Модель Silero TTS (официальный CDN) ---
set "SILERO_MODEL=v4_ru.pt"
set "SILERO_DIR=%MODELS_DIR%\silero"
set "SILERO_URL=https://silero.ai%"

REM --- Модель Sentence-Transformers (HF-зеркало) ---
set "HF_MODEL=sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2"
set "HF_LOCAL=%MODELS_DIR%\paraphrase-multilingual-MiniLM-L12-v2"

set "HF_ENDPOINT=https://hf-mirror.com"
set "HF_HUB_DISABLE_SYMLINKS_WARNING=1"

echo ============================================
echo  Шаг 1: Проверка Python %PYTHON_VERSION%
echo ============================================
set "PYTHON_CMD="
py -%PYTHON_VERSION% --version >nul 2>&1
if %errorlevel% equ 0 (
    set "PYTHON_CMD=py -%PYTHON_VERSION%"
) else (
    python --version >nul 2>&1
    if !errorlevel! equ 0 (
        set "PYTHON_CMD=python"
    ) else (
        echo ОШИБКА: Python не найден. Установите Python %PYTHON_VERSION% вручную.
        pause
        exit /b 1
    )
)
for /f "delims=" %%v in ('%PYTHON_CMD% --version') do echo Используем: %%v

echo.
echo ============================================
echo  Шаг 2: Создание виртуального окружения
echo ============================================
if exist "%VENV_DIR%\Scripts\activate.bat" (
    echo Виртуальное окружение уже существует.
) else (
    %PYTHON_CMD% -m venv "%VENV_DIR%"
    if errorlevel 1 (
        echo ОШИБКА: Не удалось создать виртуальное окружение.
        pause
        exit /b 1
    )
    echo venv создан.
)

echo.
echo ============================================
echo  Шаг 3: Активация venv и установка requirements
echo ============================================
call "%VENV_DIR%\Scripts\activate.bat"
python -m pip install --upgrade pip

REM Проверяем наличие NVIDIA GPU и доступность драйвера через nvidia-smi.
where nvidia-smi >nul 2>&1
if errorlevel 1 goto use_cpu_requirements
nvidia-smi -L >nul 2>&1
if errorlevel 1 goto use_cpu_requirements

echo Обнаружена NVIDIA GPU, доступная через CUDA.
:ask_cuda_choice
set "CUDA_CHOICE="
set /p "CUDA_CHOICE=Установить зависимости с поддержкой CUDA? [y/n]: "
if /i "%CUDA_CHOICE%"=="y" goto use_cuda_requirements
if /i "%CUDA_CHOICE%"=="yes" goto use_cuda_requirements
if /i "%CUDA_CHOICE%"=="д" goto use_cuda_requirements
if /i "%CUDA_CHOICE%"=="да" goto use_cuda_requirements
if /i "%CUDA_CHOICE%"=="n" goto use_cpu_requirements
if /i "%CUDA_CHOICE%"=="no" goto use_cpu_requirements
if /i "%CUDA_CHOICE%"=="н" goto use_cpu_requirements
if /i "%CUDA_CHOICE%"=="нет" goto use_cpu_requirements
echo Введите y (да) или n (нет).
goto ask_cuda_choice

:use_cuda_requirements
set "REQUIREMENTS=%REQUIREMENTS_CUDA%"
goto install_requirements

:use_cpu_requirements
set "REQUIREMENTS=%REQUIREMENTS_CPU%"
echo NVIDIA GPU/CUDA не обнаружена или выбран режим CPU. Используем CPU-зависимости.

:install_requirements
if exist "%REQUIREMENTS%" (
    echo Устанавливаем зависимости из %REQUIREMENTS%...
    pip install -r "%REQUIREMENTS%"
    if errorlevel 1 (
        echo ОШИБКА: Ошибка при установке зависимостей из %REQUIREMENTS%.
        pause
        exit /b 1
    )
) else (
    echo ОШИБКА: Файл %REQUIREMENTS% не найден.
    pause
    exit /b 1
)

echo.
echo ============================================
echo  Выбор режима работы моделей
echo ============================================
:ask_mode
set "MODEL_CHOICE="
set /p "MODEL_CHOICE=Скачать модели локально или использовать онлайн? [1 - Скачать локально / 2 - Использовать онлайн]: "

if /i "%MODEL_CHOICE%"=="1" goto set_local
if /i "%MODEL_CHOICE%"=="л" goto set_local
if /i "%MODEL_CHOICE%"=="l" goto set_local
if /i "%MODEL_CHOICE%"=="d" goto set_local
if /i "%MODEL_CHOICE%"=="y" goto set_local

if /i "%MODEL_CHOICE%"=="2" goto set_online
if /i "%MODEL_CHOICE%"=="о" goto set_online
if /i "%MODEL_CHOICE%"=="o" goto set_online
if /i "%MODEL_CHOICE%"=="n" goto set_online

echo Неверный ввод. Введите 1 (локально) или 2 (онлайн).
goto ask_mode

:set_local
set "ONLINE_VAL=false"
set "DOWNLOAD_MODELS=1"
echo Выбрана локальная установка моделей (ONLINE_MODELS=false).
goto update_env

:set_online
set "ONLINE_VAL=true"
set "DOWNLOAD_MODELS=0"
echo Выбран онлайн-режим (ONLINE_MODELS=true).
goto update_env

:update_env
REM Безопасное обновление или добавление ONLINE_MODELS в .env через Python
python -c "import os, re; p = '%ENV_FILE%'; val = 'ONLINE_MODELS=%ONLINE_VAL%'; content = open(p, 'r', encoding='utf-8').read() if os.path.exists(p) else ''; new_content, count = re.subn(r'^ONLINE_MODELS=.*', val, content, flags=re.M); new_content = new_content if count > 0 else (content.rstrip('\r\n') + ('\n' if content.strip() else '') + val + '\n'); open(p, 'w', encoding='utf-8').write(new_content)"
echo Параметр ONLINE_MODELS=%ONLINE_VAL% записан в %ENV_FILE%.

if "%DOWNLOAD_MODELS%"=="0" (
    echo.
    echo Скачивание локальных моделей пропущено ^(используется онлайн-режим^).
    goto run_main
)

REM --- Гарантируем наличие huggingface_hub ---
pip show huggingface_hub >nul 2>&1
if errorlevel 1 (
    echo Устанавливаем huggingface_hub...
    pip install -U huggingface_hub
)

echo.
echo ============================================
echo  Шаг 3.5: Скачивание модели Vosk (GitHub)
echo  в %MODELS_DIR%
echo ============================================
if not exist "%MODELS_DIR%" mkdir "%MODELS_DIR%"

if exist "%VOSK_MODEL_PATH%\" (
    echo Модель Vosk уже установлена: %VOSK_MODEL_PATH%
) else (
    echo Модель Vosk не найдена. Скачиваем с GitHub-зеркала...
    echo URL: %VOSK_URL%
    curl -L --retry 5 --retry-delay 3 -C - -o "%VOSK_ZIP%" "%VOSK_URL%"
    if errorlevel 1 (
        echo ОШИБКА: не удалось скачать модель Vosk.
        pause
        exit /b 1
    )

    for %%A in ("%VOSK_ZIP%") do set "ZIP_SIZE=%%~zA"
    if !ZIP_SIZE! lss 1000000 (
        echo ОШИБКА: файл слишком мал ^(!ZIP_SIZE! байт^).
        del /f /q "%VOSK_ZIP%" >nul 2>&1
        pause
        exit /b 1
    )

    echo Распаковываем архив в %MODELS_DIR%...
    python -c "import zipfile; zipfile.ZipFile(r'%VOSK_ZIP%').extractall(r'%MODELS_DIR%')"
    if not exist "%VOSK_MODEL_PATH%\" (
        echo ОШИБКА: после распаковки папка %VOSK_MODEL_PATH% не найдена.
        pause
        exit /b 1
    )
    del /f /q "%VOSK_ZIP%" >nul 2>&1
    echo Модель Vosk установлена: %VOSK_MODEL_PATH%
)

echo.
echo ============================================
echo  Шаг 3.6: Скачивание модели Silero TTS
echo  в %SILERO_DIR%
echo ============================================
if not exist "%SILERO_DIR%" mkdir "%SILERO_DIR%"

if exist "%SILERO_DIR%\%SILERO_MODEL%" (
    echo Модель Silero уже скачана: %SILERO_DIR%\%SILERO_MODEL%
) else (
    echo Скачиваем Silero TTS...
    echo URL: %SILERO_URL%
    curl -L --retry 5 --retry-delay 3 -C - -o "%SILERO_DIR%\%SILERO_MODEL%" "%SILERO_URL%"
    if errorlevel 1 (
        echo ОШИБКА: не удалось скачать модель Silero.
        pause
        exit /b 1
    )

    for %%A in ("%SILERO_DIR%\%SILERO_MODEL%") do set "SILERO_SIZE=%%~zA"
    if !SILERO_SIZE! lss 10000000 (
        echo ОШИБКА: файл слишком мал ^(!SILERO_SIZE! байт^).
        del /f /q "%SILERO_DIR%\%SILERO_MODEL%" >nul 2>&1
        pause
        exit /b 1
    )
    echo Модель Silero установлена: %SILERO_DIR%\%SILERO_MODEL%
)

echo.
echo ============================================
echo  Шаг 3.7: Скачивание paraphrase-multilingual-MiniLM-L12-v2
echo  через зеркало %HF_ENDPOINT%
echo ============================================
if exist "%HF_LOCAL%\model.safetensors" (
    echo Модель Sentence-Transformers уже скачана: %HF_LOCAL%
) else (
    echo Скачиваем модель...
    echo Repo ID: %HF_MODEL%
    echo Куда: %HF_LOCAL%
    hf download "%HF_MODEL%" --local-dir "%HF_LOCAL%"
    if errorlevel 1 (
        echo.
        echo Зеркало %HF_ENDPOINT% не сработало. Пробуем оригинал...
        set "HF_ENDPOINT=https://huggingface.co"
        hf download "%HF_MODEL%" --local-dir "%HF_LOCAL%"
    )

    if not exist "%HF_LOCAL%\model.safetensors" (
        echo ОШИБКА: model.safetensors не найден. Скачивание не удалось.
        pause
        exit /b 1
    )
    echo Модель Sentence-Transformers установлена: %HF_LOCAL%
)

:run_main
echo.
echo ============================================
echo  Шаг 4: Запуск %MAIN_SCRIPT%
echo ============================================
if exist "%MAIN_SCRIPT%" (
    python "%MAIN_SCRIPT%"
    set "EXIT_CODE=!errorlevel!"
    echo.
    if !EXIT_CODE! neq 0 (
        echo ОШИБКА: %MAIN_SCRIPT% завершился с кодом !EXIT_CODE!
        pause
        exit /b !EXIT_CODE!
    ) else (
        echo %MAIN_SCRIPT% успешно выполнен.
    )
) else (
    echo Файл %MAIN_SCRIPT% не найден в текущей папке.
)

echo.
echo ============================================
echo  Готово. Для выхода из venv: deactivate
echo ============================================
pause
