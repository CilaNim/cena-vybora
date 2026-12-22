# The Cost

2D пиксельная горизонтальная (landscape) нарративная игра для Android на **Godot 4.3+ (GDScript 2.0)**.

## Установка на Android (`v1.1.0`)
- **[Прямая загрузка the_cost.apk (v1.1.0)](https://raw.githubusercontent.com/CilaNim/cena-vybora/apk-releases/v1.1.0/the_cost.apk)**
- **[Страница релиза v1.1.0](https://github.com/CilaNim/cena-vybora/releases/tag/v1.1.0)**

Характеристики сборки: `com.cenavybora.game`, `versionName="1.1.0"` (`versionCode=2`), Android 5.0+ (`minSdk 21`, `targetSdk 34`), `arm64-v8a` + `armeabi-v7a`, разрешение `INTERNET` используется исключительно для проверки новых релизов на GitHub (`UpdateChecker`). Без рекламы и доната.

## Что нового в v1.1.0
- Новое название игры: **The Cost**.
- Старт с **0 лет, Неделя 1** и понедельный адаптивный цикл до финала (65+ лет) в двух режимах темпа: **«Быстрый (12 нед./год)»** и **«Полный (52 нед./год)»**.
- **6 возрастных стадий** (`hero_baby`, `hero_child`, `hero_teen`, `hero_adult`, `hero_middle`, `hero_elder`) и **6 параллакс-фонов** по 3 слоя (`bg_nursery`, `bg_schoolyard`, `bg_city_day`, `bg_home_evening`, `bg_crisis_night`, `bg_finale_sunset`).
- **108 уникальных событий** в `data/weekly_events.json` (96 по 6 этапам + 12 отложенных эхо-событий с очередью `pending_echoes` и антиповтором последних 25 событий).
- **Кликабельные шкалы характеристик** (`StatTooltipPopup`): текущее значение `X / 100`, смысл на текущем этапе жизни и влияние на события/концовки.
- **Журнал истории выборов** (`HistoryPopup`): фильтры «Все», «Тяжёлые (Цена)», «По главе», фактические дельты и флаги ответственности человеческим языком.
- **16 уникальных концовок** (`EndingResolver`) и галерея с прогрессом `Открыто X / 16` (`user://meta.json`).
- **Встроенная проверка обновлений** (`UpdateChecker` + `UpdateDialog`): проверяет GitHub Releases по SemVer и открывает прямую ссылку на `.apk`.

## Проверка проекта
```bash
python3 tools/generate_assets.py
python3 tools/verify_project.py
```
