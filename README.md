# Цена Выбора

2D пиксельная горизонтальная (landscape) нарративная игра для Android на **Godot 4.3+ (GDScript 2.0)**.

## Установка на Android
Скачайте подписанный APK из последнего релиза:
- [Прямая загрузка cena_vybora.apk (v1.0.0)](https://raw.githubusercontent.com/CilaNim/cena-vybora/apk-releases/v1.0.0/cena_vybora.apk)
- [Страница релиза v1.0.0](https://github.com/CilaNim/cena-vybora/releases/tag/v1.0.0)

Характеристики сборки: `com.cenavybora.game`, Android 5.0+ (`minSdk 21`, `targetSdk 34`), `arm64-v8a` + `armeabi-v7a`, полностью офлайн (без рекламы, доната и сетевых разрешений).

## Особенности
- Разрешение `640×360` (`canvas_items` + `expand` для 16:9 / 20:9), `Nearest` фильтрация и pixel snapping.
- Учёт вырезов и системной панели через `DisplayServer.get_display_safe_area()`.
- Строгая 16-цветная палитра: 4 возрастных спрайт-листа героя (`18`, `30`, `45`, `60`), 5 параллакс-фонов по 3 слоя, 7 иконок HUD и 5 WAV-эффектов (генератор `tools/generate_assets.py`).
- 5 глав, 18 событий, 12 флагов ответственности, 7 концовок (`data/story_events.json`, `data/endings.json`).
- Честные качественные индикаторы последствий без спойлеров чисел и метка `[Цена]` для тяжёлых решений.
- Автосохранение прогресса в `user://save.json`.
