import threading
import queue
import sounddevice as sd


class SpeakThread:
    def __init__(self):
        self.queue = queue.Queue()
        self.running = False
        self.worker = None
        self.current_event = None
        self.lock = threading.Lock()

    def start(self):
        if self.running:
            return

        self.running = True
        self.worker = threading.Thread(
            target=self.process_queue,
            daemon=True
        )
        self.worker.start()
        print("Очередь запущена")

    def add(self, func, *args):
        if not self.running:
            raise RuntimeError("Очередь не запущена")

        with self.lock:
            # Прерываем предыдущую задачу
            if self.current_event:
                self.current_event.set()

            sd.stop()
            self.clear()

            # Отдельный сигнал отмены для новой задачи
            event = threading.Event()
            self.current_event = event

            self.queue.put((func, args, event))

    def process_queue(self):
        while self.running:
            try:
                task = self.queue.get(timeout=0.5)

                try:
                    func, args, event = task

                    if not event.is_set():
                        func(*args, interrupt_event=event)

                finally:
                    self.queue.task_done()

            except queue.Empty:
                continue
            except Exception as e:
                print(f"Error: {e}")

    def clear(self):
        while True:
            try:
                self.queue.get_nowait()
                self.queue.task_done()
            except queue.Empty:
                break

    def stop(self):
        if not self.running:
            return

        with self.lock:
            self.running = False

            if self.current_event:
                self.current_event.set()

            sd.stop()
            self.clear()
