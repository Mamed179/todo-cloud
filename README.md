# Список задач: облачный проект на Yandex Cloud

Веб-приложение «Список задач» (CRUD) и вся его облачная инфраструктура, описанная одним Terraform-проектом.

```
Пользователь ──HTTP:80──▶ Application Load Balancer ──▶ ВМ (nginx ▶ gunicorn ▶ Django)
                                                              │
                          Object Storage (CSS) ◀── браузер    ├─▶ YDB Serverless (журнал действий)
                                                              └─ SQLite (задачи)
                          Monium: дашборд + алерт на ошибки 5xx балансировщика
```

## Стек и версии

| Компонент | Версия |
|---|---|
| Python | 3.12 на ВМ (Ubuntu 24.04), для локального запуска 3.10+ |
| Django | 5.2 LTS (`>=5.2,<5.3`) |
| gunicorn | 23.x |
| django-storages[s3] | 1.14+ (статика в Object Storage) |
| ydb (SDK) и requests | ydb 3.x, requests 2.x (журнал в YDB Serverless) |
| БД приложения | SQLite (файл на ВМ) |
| ОС ВМ / веб-сервер | Ubuntu 24.04 LTS / nginx 1.24 |
| Terraform | 1.5 и выше |
| Провайдер Terraform | `yandex-cloud/yandex` 0.259.0 |

Точные ограничения версий Python-пакетов лежат в `requirements.txt`.

## Что где реализовано (соответствие требованиям)

| № | Требование | Где реализовано |
|---|---|---|
| 1 | CRUD | `tasks/` (модель, представления, шаблоны), тесты `tasks/tests.py` |
| 2 | Стек и запуск | эта страница, `requirements.txt` |
| 3 | Статика в Object Storage | `infra/storage.tf` (бакет и файлы с MIME-типами), `config/settings.py` |
| 4 | Балансировщик | `infra/alb.tf` (ALB, проверка `GET /health`) |
| 5 | Terraform | весь каталог `infra/` |
| 6 | Виртуальная сеть | `infra/network.tf` (сеть, 2 подсети, 2 группы безопасности) |
| 7 | Serverless | `infra/serverless.tf` (YDB Serverless), `tasks/journal.py`, страница `/history/` |
| 8 | Мониторинг | Monium: канал уведомлений, алерт `todo_unavailable`, дашборд (настроены в консоли) |

## Локальный запуск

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

Откройте http://127.0.0.1:8000. Без переменных `S3_BUCKET`, `YDB_ENDPOINT`, `YDB_DATABASE`
статика раздаётся локально, журнал YDB отключён, остальное работает.

Тесты: `.venv\Scripts\python manage.py test` (в Linux `.venv/bin/python manage.py test`).

## Развёртывание в Yandex Cloud с нуля

Нужно: аккаунт Yandex Cloud с платёжным аккаунтом или грантом, [Yandex CLI (`yc`)](https://yandex.cloud/ru/docs/cli/quickstart),
Terraform 1.5+, Git, SSH-ключ. На время работы с облаком выключите VPN: он мешает `yc` и SSH.

1. **Репозиторий.** Выложите проект в публичный репозиторий GitHub (ВМ скачивает код оттуда). Секретов в нём нет:
   `*.tfvars`, `*.tfstate`, `.terraform/`, `db.sqlite3`, `.venv` исключены через `.gitignore`.
2. **SSH-ключ** (если нет): `ssh-keygen -t ed25519`. Публичный ключ: `~/.ssh/id_ed25519.pub`.
3. **Провайдер из России.** Если реестр Terraform недоступен, создайте `%APPDATA%\terraform.rc` (Linux: `~/.terraformrc`) с зеркалом Yandex:

       provider_installation {
         network_mirror {
           url = "https://terraform-mirror.yandexcloud.net/"
           include = ["registry.terraform.io/*/*"]
         }
         direct {
           exclude = ["registry.terraform.io/*/*"]
         }
       }

4. **Вход в облако.** `yc init`, затем идентификаторы и временный токен (действует около 12 часов, в файлы не записывается):

       yc config list                      # cloud-id и folder-id
       $env:YC_TOKEN = (yc iam create-token)
       $env:YC_CLOUD_ID = "<cloud-id>"
       $env:YC_FOLDER_ID = "<folder-id>"

5. **Переменные.** В каталоге `infra/`: `copy terraform.tfvars.example terraform.tfvars` и заполните:

   | Переменная | Назначение |
   |---|---|
   | `folder_id` | ID каталога Yandex Cloud |
   | `ssh_allowed_cidrs` | список адресов (`ваш_IP/32`), с которых разрешён SSH |
   | `ssh_public_key_path` | путь к публичному ключу `.pub` (прямые слэши) |
   | `repo_url`, `repo_ref` | адрес репозитория и ветка |
   | `static_bucket` | имя **нового** бакета для статики, уникальное во всём Yandex Cloud |
   | `disk_type` | `network-ssd` (по умолчанию) или `network-hdd`, если SSD в зоне закончился |
   | `zone`, `second_zone`, `alb_two_zones` | зоны и режим балансировщика (по умолчанию одна зона) |

6. **Создание.** В `infra/`:

       terraform init
       terraform validate
       terraform plan
       terraform apply

   Создаются: сеть, подсети, группы безопасности, сервисные аккаунты и роли, бакет со статикой и файлы в нём,
   YDB Serverless, ВМ, целевая группа, группа бэкендов, роутер и балансировщик (3–10 минут).
   Сразу после создания сервисного аккаунта ключ и роли распространяются не мгновенно: если `apply` вернул
   `AccessDenied` или `InvalidAccessKeyId` для бакета, подождите минуту и повторите `terraform apply`.
7. **Ожидание.** После создания ВМ ждите 5 минут: cloud-init ставит nginx, скачивает код, запускает приложение.
8. **Проверка.**

       terraform output alb_public_ip      # открыть http://<адрес> в браузере
       terraform output static_url         # файл стилей в Object Storage
       ssh vmadmin@<public_ip>             # затем: cloud-init status --wait; curl http://localhost/health

9. **Мониторинг** (Monium) настраивается в консоли: канал уведомлений (email), алерт по метрике
   `load_balancer.requests_count_per_second` (доля кода 503 от всех запросов, Warning 30, Alarm 50), дашборд.
