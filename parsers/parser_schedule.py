import threading

import schedule
from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.chrome.options import Options
from selenium.webdriver.support.ui import Select, WebDriverWait
from selenium.webdriver.support import expected_conditions as EC
from selenium.common.exceptions import TimeoutException
import pandas as pd
import time
from dotenv import load_dotenv
import os
from datetime import datetime

load_dotenv()
link = os.getenv('SCHEDULE_LINK')
clas = os.getenv('class')
time_parse = int(os.getenv('PARSER_TIME'))
parse_lock = threading.Lock()

def parse_schedule():
    options = Options()
    options.add_argument("--headless=new")
    options.add_argument("--disable-gpu")
    options.add_argument("--no-sandbox")
    options.add_argument("--disable-dev-shm-usage")

    driver = webdriver.Chrome(options=options)
    driver.get(link)

    wait = WebDriverWait(driver, 20)

    wait.until(EC.frame_to_be_available_and_switch_to_it((By.ID, "sandboxFrame")))
    wait.until(EC.frame_to_be_available_and_switch_to_it((By.ID, "userHtmlFrame")))

    class_select_el = wait.until(
        EC.presence_of_element_located((By.ID, "classSelect"))
    )
    wait.until(
        EC.presence_of_element_located((By.XPATH, f"//select[@id='classSelect']/option[normalize-space()='{clas}']"))
    )

    select = Select(class_select_el)
    select.select_by_visible_text(clas)

    day_buttons = wait.until(
        EC.presence_of_all_elements_located((By.CSS_SELECTOR, "button.day-tab"))
    )
    days = [btn.text.strip() for btn in day_buttons if btn.text.strip()]

    all_lessons = []

    for day in days:
        day_btn = wait.until(
            EC.element_to_be_clickable((By.XPATH, f"//button[contains(@class,'day-tab') and normalize-space()='{day}']"))
        )
        day_btn.click()
        time.sleep(0.5)

        try:
            wait.until(
                EC.presence_of_all_elements_located((By.CSS_SELECTOR, "#studentSchedule article.lesson"))
            )
        except TimeoutException:
            continue

        for art in driver.find_elements(By.CSS_SELECTOR, "#studentSchedule article.lesson"):
            time_raw = art.find_element(By.CSS_SELECTOR, ".lesson-time").text
            subject = art.find_element(By.CSS_SELECTOR, ".lesson-subject").text
            meta = art.find_element(By.CSS_SELECTOR, ".lesson-meta").text
            teacher = art.find_element(By.TAG_NAME, "strong").text
            try:
                zoom_link = art.find_element(By.CSS_SELECTOR, "a.zoom-link").get_attribute("href")
            except Exception:
                zoom_link = None

            all_lessons.append({
                "day": day,
                "time": time_raw.replace("\n", " "),
                "subject": subject,
                "meta": meta,
                "teacher": teacher,
                "zoom": zoom_link,
            })

    driver.quit()

    if all_lessons:
        df = pd.DataFrame(all_lessons)
        df.to_csv("schedule.csv", index=False, encoding="utf-8-sig")
        print(f"Сохранено {len(all_lessons)} уроков в schedule.csv")
    else:
        print("Уроки не найдены — CSV не создан")

def run_threaded_job():
    def worker():
        if not parse_lock.acquire(blocking=False):
            print(f"[{datetime.now().strftime('%H:%M:%S')}] Предыдущий парсинг ещё идёт, пропуск.")
            return
        try:
            parse_schedule()
        except Exception as e:
            print(f"[{datetime.now().strftime('%H:%M:%S')}] Ошибка при парсинге: {e}")
        finally:
            parse_lock.release()

    thread = threading.Thread(target=worker, daemon=True)
    thread.start()


if __name__ == "__main__":
    print(f"Планировщик запущен. Интервал: {time_parse} сек.")

    run_threaded_job()

    schedule.every(time_parse).seconds.do(run_threaded_job)

    try:
        while True:
            schedule.run_pending()
            time.sleep(1)
    except KeyboardInterrupt:
        print("Остановка планировщика...")

