import os
import subprocess
import webbrowser
from threading import Thread
from main import Voice
import time

def start():
    v = Voice()
    v.start_listening()
    print("Ассистент активен. Нажмите Ctrl+C для остановки.")

    while v.is_listening:
        time.sleep(1)

    v.stop()
    print("Ассистент завершил работу")

def run_web():
    if os.name == "nt":  # Windows
        venv_python = os.path.join(".venv", "Scripts", "python.exe")
    else:  # Linux / macOS
        venv_python = os.path.join(".venv", "bin", "python")
    web_run = subprocess.Popen([venv_python, "-m", "web.app"])
    web_run.wait()

def run_parser():
    if os.name == "nt":  # Windows
        venv_python = os.path.join(".venv", "Scripts", "python.exe")
    else:  # Linux / macOS
        venv_python = os.path.join(".venv", "bin", "python")
    run_parser_ = subprocess.Popen([venv_python, "parsers/parser_schedule.py"])
    run_parser_.wait()


if __name__ == '__main__':
    web = Thread(target=run_web, daemon=True)
    web.start()
    parser = Thread(target=run_parser, daemon=True)
    parser.start()
    webbrowser.open('http://127.0.0.1:5000')
    start()

