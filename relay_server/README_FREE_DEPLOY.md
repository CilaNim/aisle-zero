# Бесплатный деплой AISLE ZERO WebSocket Relay ($0/мес)

Лёгкий Rust-сервер для кроссплатформенного кооператива (**Windows ↔ Android ↔ iOS**) по 4-значному коду комнаты (`A7K9`). Не требует нативных плагинов в Godot и работает поверх `wss://` (порт 443), обходя 4G/5G CGNAT.

## Вариант 1: Render (рекомендуется, 3 минуты)
1. Зайдите на https://dashboard.render.com/ и войдите через GitHub.
2. Нажмите **New → Blueprint** и выберите репозиторий **aisle-zero**.
3. Render автоматически прочитает корневой `render.yaml` (`rootDir: relay_server`, тариф **Free $0/month**, `/health`).
4. Нажмите **Apply** и дождитесь статуса **Live**.
5. Скопируйте домен вида `https://aisle-zero-relay.onrender.com` — адрес для игры: `wss://aisle-zero-relay.onrender.com/ws`.

## Вариант 2: Koyeb / Fly.io
- **Koyeb:** New Service → GitHub → Root Directory `relay_server` → Dockerfile → Free Instance → Port `8080`, Health Check `/health`.
- **Fly.io:** `cd relay_server && fly launch --copy-config && fly deploy`.

## Проверка
- `GET https://<ваш-домен>/health` → `200 OK` (`ok`)
- `GET wss://<ваш-домен>/ws` → WebSocket Relay.

> Бесплатный тариф Render может «засыпать» после 15 мин простоя. Игра автоматически показывает статус пробуждения и ждёт до 45 с.
