# Aurum macOS app

Это отдельный SwiftPM-проект нативного macOS-приложения.

Исходники находятся в `Sources/Aurum/`, зависимости и настройки — в `Package.swift`.

Сборка всегда запускается из корня репозитория:

```bash
./build_macos.sh
```

Скрипт находится в корне по договорённости проекта, а готовый подписанный `Aurum.app` появляется там же. Для разработки можно собрать без упаковки:

```bash
swift build --package-path macOSApp
```

Приложение использует удалённый FastAPI API. Пароль хранится в macOS Keychain; настройка описана в [`../web/docs/server-operations.md`](../web/docs/server-operations.md).
