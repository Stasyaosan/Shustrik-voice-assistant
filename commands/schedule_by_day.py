import webbrowser

import pandas as pd
from datetime import datetime, timedelta
from sentence_transformers import util
from utils.models import model_sentence_transformers
from urls.config import URLS
from num2words import num2words
import re

class ScheduleSearcher:
    def __init__(self, csv_path="schedule.csv"):
        self.model = model_sentence_transformers
        self.csv_path = csv_path

        self.day_patterns = {
            "Понедельник": ["понедельник", "в понедельник", "на понедельник", "пн"],
            "Вторник": ["вторник", "во вторник", "на вторник", "вт"],
            "Среда": ["среда", "в среду", "на среду", "ср"],
            "Четверг": ["четверг", "в четверг", "на четверг", "чт"],
            "Пятница": ["пятница", "в пятницу", "на пятницу", "пт"],
            "Суббота": ["суббота", "в субботу", "на субботу", "сб"],
            "Воскресенье": ["воскресенье", "в воскресенье", "на воскресенье", "вс"],
            "TODAY": ["сегодня", "на сегодня"],
            "TOMORROW": ["завтра", "на завтра", "следующий день"],
            "AFTER_TOMORROW": ["послезавтра", "на послезавтра", "через день"],
            'NOW': ["сейчас", "ближайший урок", "текущий урок"]
        }

        self.weekdays_list = [
            "Понедельник", "Вторник", "Среда", "Четверг",
            "Пятница", "Суббота", "Воскресенье"
        ]

        # Собираем плоский список фраз и маппинг обратно к ключу дня
        self.phrases = []
        self.phrase_to_key = []

        for key, examples in self.day_patterns.items():
            for ex in examples:
                self.phrases.append(ex)
                self.phrase_to_key.append(key)

        # Кодируем шаблоны один раз при инициализации
        self.patterns_embs = self.model.encode(self.phrases, convert_to_tensor=True)

    def _resolve_day_name(self, key: str) -> str:
        """Превращает TODAY/TOMORROW в реальное название дня недели."""
        now = datetime.now()
        if key == "TODAY":
            return self.weekdays_list[now.weekday()]
        elif key == "TOMORROW":
            return self.weekdays_list[(now + timedelta(days=1)).weekday()]
        elif key == "AFTER_TOMORROW":
            return self.weekdays_list[(now + timedelta(days=2)).weekday()]
        elif key == "NOW":
            return 'now'
        return key

    def _time_to_words(self, time_str: str) -> str:
        """Разбивает время по ':' и переводит числа в слова."""
        parts = str(time_str).strip().split(":")
        if len(parts) == 2:
            hours, minutes = int(parts[0]), int(parts[1][:2])
            hours_text = num2words(hours, lang="ru")
            minutes_text = num2words(minutes, lang="ru")
            return f"{hours_text} {minutes_text}"
        return str(time_str)

    def search_schedule(self, query: str) -> str:
        query_em = self.model.encode(query.lower(), convert_to_tensor=True)
        similarities = util.cos_sim(query_em, self.patterns_embs)[0]

        best_idx = similarities.argmax().item()
        best_score = similarities[best_idx].item()

        if best_score < 0.45:
            return "Не удалось определить день недели в запросе."

        matched_key = self.phrase_to_key[best_idx]
        target_day = self._resolve_day_name(matched_key)
        if target_day == 'now':
            today_day = self.weekdays_list[datetime.now().weekday()]
            current_time = datetime.now().strftime("%H:%M")
            return f'Сейчас {self.get_schedule_row(today_day, current_time)}'

        return self._get_lessons_from_csv(target_day)

    def _get_lessons_from_csv(self, target_day: str) -> str:
        try:
            df = pd.read_csv(self.csv_path)
        except FileNotFoundError:
            return "Файл расписания пока не создан."

        # Сопоставление без учета регистра и пробелов
        day_lessons = df[df["day"].str.strip().str.lower() == target_day.lower()]

        if day_lessons.empty:
            return f"На {target_day} уроков нет."

        lines = [f"Расписание на {target_day}:\n"]
        for _, row in day_lessons.iterrows():
            spoken_time = self._time_to_words(row["time"])
            line = f"В {spoken_time} — {row['subject']} ({row['teacher']})"
            line = re.sub(r'[А-ЯЁ]\.[А-ЯЁ]\.', '', line)
            lines.append(line)

        return "\n".join(lines)

    def get_lessons_from_csv(self, target_day: str) -> dict:
        try:
            df = pd.read_csv(self.csv_path)
        except FileNotFoundError:
            return {}

        day_lessons = df[df["day"].str.strip().str.lower() == target_day.lower()]

        if day_lessons.empty:
            return {}

        s = {}
        for _, row in day_lessons.iterrows():
            s[row["time"].split()[0]] = [row['subject'], row['zoom']]
        return s

    def get_schedule_row(self, day_off_week, now_time):
        res = self.get_lessons_from_csv(day_off_week)
        target_min = self.to_minutes(now_time)
        closest_time = min(res.keys(), key=lambda t: abs(self.to_minutes(t) - target_min))
        if str(closest_time) in res:
            print(res)
            webbrowser.open(res[str(closest_time)][1])
            return f'{res[str(closest_time)][0]} в {self._time_to_words(closest_time)}'
        return ''

    def to_minutes(self, time_str):
        h, m = map(int, time_str.split(':'))
        return h * 60 + m

