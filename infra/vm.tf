# --- Виртуальная машина с приложением ---

data "yandex_compute_image" "ubuntu" {
  family    = "ubuntu-2404-lts"
  folder_id = "standard-images"
}

resource "yandex_compute_instance" "app" {
  name        = "todo-app"
  hostname    = "todo-app"
  platform_id = "standard-v3"
  zone        = var.zone

  # Сервисный аккаунт нужен приложению для доступа к YDB
  service_account_id = yandex_iam_service_account.vm.id

  resources {
    cores  = 2
    memory = 4
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 20
      type     = var.disk_type
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.zone_a.id
    security_group_ids = [yandex_vpc_security_group.vm.id]
    # Обычный (не зарезервированный) публичный IP: может смениться,
    # если ВМ остановить и запустить.
    nat = true
  }

  metadata = {
    user-data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
      ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
      repo_url       = var.repo_url
      repo_ref       = var.repo_ref
      static_bucket  = yandex_storage_bucket.static.bucket
      ydb_endpoint   = yandex_ydb_database_serverless.journal.ydb_api_endpoint
      ydb_database   = yandex_ydb_database_serverless.journal.database_path
    })
  }

  # Роль должна быть выдана до запуска приложения
  depends_on = [yandex_resourcemanager_folder_iam_member.vm_ydb_editor]
}
