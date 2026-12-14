# --- Object Storage: бакет со статикой и публикация файлов (требования 3 и 5) ---
# Terraform сам создаёт бакет и загружает в него файлы из tasks/static/ с верными MIME-типами.

# Сервисный аккаунт, от имени которого Terraform работает с бакетом
resource "yandex_iam_service_account" "storage" {
  name        = "todo-storage-sa"
  description = "Управление бакетом со статикой (используется Terraform)"
}

resource "yandex_resourcemanager_folder_iam_member" "storage_editor" {
  folder_id = var.folder_id
  role      = "storage.editor"
  member    = "serviceAccount:${yandex_iam_service_account.storage.id}"
}

# Статический ключ нужен только Terraform. Он хранится в terraform.tfstate
# (в репозиторий не попадает) и на ВМ не передаётся.
resource "yandex_iam_service_account_static_access_key" "storage" {
  service_account_id = yandex_iam_service_account.storage.id
  description        = "Ключ Terraform для бакета со статикой"
}

resource "yandex_storage_bucket" "static" {
  bucket     = var.static_bucket
  access_key = yandex_iam_service_account_static_access_key.storage.access_key
  secret_key = yandex_iam_service_account_static_access_key.storage.secret_key

  # Файлы читают все, список объектов закрыт.
  # В бакете хранятся только файлы, предназначенные для публикации.
  anonymous_access_flags {
    read = true
    list = false
  }

  depends_on = [yandex_resourcemanager_folder_iam_member.storage_editor]
}

locals {
  static_dir = "${path.module}/../tasks/static"

  # Верные MIME-типы по расширению (только текстовые файлы: css, js, svg и т.п.)
  mime_types = {
    css  = "text/css"
    js   = "application/javascript"
    svg  = "image/svg+xml"
    json = "application/json"
    txt  = "text/plain"
  }
}

resource "yandex_storage_object" "static" {
  for_each = fileset(local.static_dir, "**")

  bucket     = yandex_storage_bucket.static.bucket
  access_key = yandex_iam_service_account_static_access_key.storage.access_key
  secret_key = yandex_iam_service_account_static_access_key.storage.secret_key

  key          = "static/${each.value}"
  content      = file("${local.static_dir}/${each.value}")
  content_type = lookup(local.mime_types, reverse(split(".", each.value))[0], "application/octet-stream")
}
