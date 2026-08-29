# Aurum

Aurum разделён на два независимых приложения:

- [`macOSApp/`](macOSApp/) — нативное SwiftUI/macOS-приложение. Его сборочный скрипт находится в корне: [`build_macos.sh`](build_macos.sh). Готовый `Aurum.app` всегда появляется в корне репозитория.
- [`web/`](web/) — React frontend, FastAPI backend, PostgreSQL, Docker Compose, E2E-тесты и production-деплой.

## macOS

```bash
./build_macos.sh
open ./Aurum.app
```

SwiftPM-проект приложения находится в [`macOSApp/Package.swift`](macOSApp/Package.swift). Локальный пакет графиков подключается из `/Users/mymac/Work/libs/swift_tradingview`.

## Web

```bash
cd web
cp .env.example .env
docker compose up -d --build
```

Документация сервера и production-деплоя: [`web/docs/server-operations.md`](web/docs/server-operations.md).

```bash
cd web
./deploy/deploy.sh
```

Корневой репозиторий не содержит production `.env`, базы или финансовых backup-файлов.
