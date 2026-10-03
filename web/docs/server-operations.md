# Работа с production-сервером

Production Aurum работает на `146.235.212.239` через SSH-алиас `macdiff`.
Публичный адрес приложения: `https://mktorder.com/moneysjdnfksdjn/`.

## Если сайт возвращает 401

Production закрыт HTTP Basic Auth с realm `Aurum`. Ответ `401` на HTML-страницу без логина — ожидаемая защита, а не ошибка reverse proxy. Браузер должен показать стандартный диалог логина и пароля. Проверка:

```bash
curl -i https://mktorder.com/moneysjdnfksdjn/
curl -u 'aurum:<пароль Basic Auth>' -i https://mktorder.com/moneysjdnfksdjn/
curl https://mktorder.com/moneysjdnfksdjn/api/health
```

Ожидаемые коды: `401` без авторизации страницы, `200` с авторизацией страницы и `200` для `GET /api/health`. Пароль не хранится в Git и не должен появляться в командах, README или логах CI.

## Деплой

Из корня репозитория на Mac:

```bash
./deploy/deploy.sh
```

Скрипт требует чистое состояние Git, собирает backend и frontend локально под `linux/amd64`, создаёт backup PostgreSQL до обновления, передаёт готовые образы и запускает Compose с `--no-build`. Сервер не тратит CPU и память на сборку.

Перед деплоем можно сделать только backup:

```bash
./deploy/deploy.sh backup
```

Срок хранения backup по умолчанию — 30 дней:

```bash
BACKUP_RETENTION_DAYS=60 ./deploy/deploy.sh
```

## Backup и восстановление

Дампы находятся на сервере в `/home/ubuntu/aurum/backups/` в формате PostgreSQL custom (`.dump`):

```bash
ssh macdiff 'ls -lh /home/ubuntu/aurum/backups'
```

Восстановление заменяет текущие данные и выполняется только после отдельной проверки выбранного файла:

```bash
scp macdiff:/home/ubuntu/aurum/backups/aurum-YYYYMMDDTHHMMSSZ.dump /tmp/aurum.restore.dump
cat /tmp/aurum.restore.dump | ssh macdiff 'cd /home/ubuntu/aurum && docker compose exec -T db pg_restore -U aurum -d aurum --clean --if-exists'
```

Не использовать `docker compose down -v`: команда удаляет volume PostgreSQL и все данные.

## Состояние и логи

```bash
ssh macdiff 'cd /home/ubuntu/aurum && docker compose ps'
ssh macdiff 'cd /home/ubuntu/aurum && docker compose logs --tail=100 backend web db'
curl -u 'aurum:<пароль Basic Auth>' https://mktorder.com/moneysjdnfksdjn/api/health
```

## macOS-приложение

Собранное `Aurum.app` использует `https://mktorder.com/moneysjdnfksdjn/api` и логин `aurum` по умолчанию. Пароль не находится в исходниках: его нужно один раз сохранить в Keychain текущего Mac:

```bash
security add-generic-password -a aurum -s com.rabbitmade.aurum.remote-api -w '<пароль Basic Auth>' -U
```

Уже сохранённый пароль в `com.rdsinteractive.aurum.remote-api` приложение по-прежнему читает.

После запуска приложение загружает счета и все страницы транзакций из PostgreSQL. Новая ручная транзакция отправляется в FastAPI, а список сортируется по дате от новых к старым с дополнительным стабильным tie-breaker по идентификатору.

## Секреты и GitHub

Production `.env` хранится только на сервере: `/home/ubuntu/aurum/.env`. Скрипт не копирует его с Mac и не добавляет в Git.

В репозитории игнорируются `.env*` (кроме `.env.example`), дампы PostgreSQL, JSON-backup, deployment-логи и локальные production overrides. Не добавляйте пароли, токены, дампы или финансовые JSON-файлы в issue, pull request или README.

Проверка перед коммитом:

```bash
git status --short
git ls-files -z | xargs -0 rg -n -i 'BEGIN .*PRIVATE KEY|api[_-]?key|secret|password' || true
```

Последняя проверка этого репозитория не обнаружила production-паролей, SSH-ключей, токенов или адреса сервера среди отслеживаемых файлов и в Git-истории.
