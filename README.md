# Pomo Menu Bar

Небольшой нативный Pomodoro-таймер для macOS: время и состояние таймера видны в menu bar, а два пресета и история запусков хранятся локально.

## Запуск в Xcode

1. Откройте `Package.swift` в Xcode.
2. Выберите схему `PomoMenuBar` и нажмите Run (`⌘R`).

Или из Terminal:

```bash
swift run
```

Чтобы собрать локальный `Pomo.app` для запуска вне Xcode:

```bash
sh Scripts/make-app.sh
open build/Pomo.app
```

Скрипт создаёт ad-hoc-подписанный локальный bundle в `build/`; этот каталог не попадает в Git.

## Данные

Пресеты и последние 10 завершённых/остановленных сессий сохраняются в `UserDefaults` macOS. У приложения нет сети, аккаунта и серверной части.

## Лицензия

MIT — см. `LICENSE`.
