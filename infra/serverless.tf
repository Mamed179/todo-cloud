# --- Serverless-сервис: YDB Serverless (требование 7) ---
# Приложение пишет в YDB журнал действий над задачами (создание, изменение,
# удаление), а страница «История» читает его оттуда.

resource "yandex_ydb_database_serverless" "journal" {
  name      = "todo-journal"
  folder_id = var.folder_id
}

# Сервисный аккаунт ВМ: вход в YDB без ключей (токен выдаёт сервис метаданных ВМ)
resource "yandex_iam_service_account" "vm" {
  name        = "todo-vm-sa"
  description = "Сервисный аккаунт ВМ с приложением"
}

resource "yandex_resourcemanager_folder_iam_member" "vm_ydb_editor" {
  folder_id = var.folder_id
  role      = "ydb.editor"
  member    = "serviceAccount:${yandex_iam_service_account.vm.id}"
}
