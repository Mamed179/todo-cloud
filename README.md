# Список задач (облачный проект)

Стек: Python 3.10+, Django 5.2. База на этом этапе — SQLite.

## Запуск

Windows (PowerShell):

    python -m venv .venv
    .venv\Scripts\python -m pip install -r requirements.txt
    .venv\Scripts\python manage.py migrate
    .venv\Scripts\python manage.py runserver

Linux / macOS:

    python3 -m venv .venv
    .venv/bin/python -m pip install -r requirements.txt
    .venv/bin/python manage.py migrate
    .venv/bin/python manage.py runserver

Откройте http://127.0.0.1:8000

## Тесты

    .venv/bin/python manage.py test

(в Windows: `.venv\Scripts\python manage.py test`)

## Проверка CRUD

1. «+ Новая задача» — создать запись.
2. Нажать на название — прочитать.
3. «Изменить» — поменять одно поле.
4. «Удалить» — запись пропадает из списка.
5. Перезапустить сервер: остальные записи на месте.

## Статика в Yandex Object Storage

Задайте переменные (ключи не сохраняйте в репозитории) и загрузите файлы.
PowerShell, из папки проекта:

    $env:S3_BUCKET="имя-бакета"
    $env:S3_ACCESS_KEY="идентификатор-ключа"
    $env:S3_SECRET_KEY="секретный-ключ"
    .venv\Scripts\python manage.py collectstatic --noinput
    .venv\Scripts\python manage.py runserver

Linux / macOS: `export S3_BUCKET=...`, команды те же через `.venv/bin/python`.

Без `S3_BUCKET` статика раздаётся локально.

## Инфраструктура (Terraform, каталог `infra/`)

Сейчас описаны сеть (VPC), две подсети и две группы безопасности.
Дальше сюда добавятся ВМ, бакет, балансировщик, Serverless и мониторинг.

Нужен Terraform 1.5+ (в России провайдер скачивается через зеркало Yandex, см. ниже).
Ключи и состояние (`*.tfstate`, `*.tfvars`) в репозиторий не попадают.

    cd infra
    copy terraform.tfvars.example terraform.tfvars   (заполнить folder_id и ssh_allowed_cidrs)
    $env:YC_TOKEN="..."; $env:YC_CLOUD_ID="..."; $env:YC_FOLDER_ID="..."
    terraform init
    terraform validate
    terraform plan
    terraform apply

## Виртуальная машина (Terraform + cloud-init)

`infra/vm.tf` создаёт ВМ Ubuntu 24.04 (2 vCPU, 4 ГБ, диск 20 ГБ network-ssd, публичный IPv4 (без резервирования)).
`infra/cloud-init.yaml.tftpl` при первом запуске ставит nginx, скачивает проект из Git (`repo_url`),
запускает Django через gunicorn (systemd-сервис `todo`) и генерирует `DJANGO_SECRET_KEY` на самой ВМ.
Статика берётся из бакета `static_bucket`. Секретов в user-data нет.

Проверка после `terraform apply` (подождать 3–5 минут):

    ssh vmadmin@<public_ip>
    cloud-init status --wait
    curl -fsS http://localhost/health

## Балансировщик (ALB)

`infra/alb.tf`: целевая группа (ВМ), бэкенд с проверкой `GET /health`, HTTP-роутер и балансировщик
в двух зонах на порту 80. Адрес сайта: `terraform output alb_public_ip`, открыть `http://<адрес>`.

## Serverless: YDB Serverless (журнал действий)

`infra/serverless.tf` создаёт базу YDB Serverless `todo-journal`, сервисный аккаунт ВМ `todo-vm-sa`
и выдаёт ему роль `ydb.editor`. Приложение (`tasks/journal.py`) пишет в таблицу `task_journal`
события create / update / delete, страница `/history/` читает их из YDB.
Вход в YDB идёт по токену сервиса метаданных ВМ, ключей в проекте нет.
Если YDB не настроена (локальный запуск), журнал отключён, остальное приложение работает.
