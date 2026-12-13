terraform {
  required_version = ">= 1.5.0"

  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = "0.259.0"
    }
  }
}

# Авторизация берётся из переменных окружения:
# YC_TOKEN, YC_CLOUD_ID, YC_FOLDER_ID (см. README). Секретов в файлах нет.
provider "yandex" {
  folder_id = var.folder_id
  zone      = var.zone
}
