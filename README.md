# Gram Messenger — готовый проект

## Деплой — 3 шага

### Шаг 1: Залить на GitHub
git init
git add .
git commit -m "gram messenger"
# Создай репо на github.com (New repository → gram-messenger → Private)
git remote add origin https://github.com/ТВО_ИМЯПОЛЬЗОВАТЕЛЯ/gram-messenger.git
git push -u origin main

### Шаг 2: Подключить Render
1. render.com → New → Blueprint
2. Connect GitHub → выбери gram-messenger
3. Render прочитает render.yaml и создаст всё автоматически
4. Apply → ждать ~5 минут

### Шаг 3: Проверить
curl https://gram-server.onrender.com/health
# Должно вернуть: {"status":"ok","uptime":...}

## Сборка приложений

### Android APK:
cd flutter_app
flutter pub get
flutter build apk --release
# Файл: build/app/outputs/flutter-apk/app-release.apk

### Web (уже деплоится через Render автоматически):
# Доступен на: https://gram-client.onrender.com

### iOS (нужен Mac + Xcode):
flutter build ios --release

## Обновление URL Flutter
После деплоя открой:
flutter_app/lib/core/api/api_client.dart
Замени строку:
const String kBaseUrl = 'https://gram-server.onrender.com';
на реальный URL твоего сервиса с Render.

Затем пересобери APK.

## Быстрый старт

```bash
flutter pub get
flutter run
```

## Структура

`flutter_app/`, `server/`
