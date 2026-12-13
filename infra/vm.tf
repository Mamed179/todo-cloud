# --- Виртуальная машина с приложением ---

data "yandex_compute_image" "ubuntu" {
  family    = "ubuntu-2404-lts"
  folder_id = "standard-images"
}

# Постоянный публичный адрес: не меняется при остановке и запуске ВМ.
resource "yandex_vpc_address" "vm" {
  name = "todo-vm-ip"

  external_ipv4_address {
    zone_id = var.zone
  }
}

resource "yandex_compute_instance" "app" {
  name        = "todo-app"
  hostname    = "todo-app"
  platform_id = "standard-v3"
  zone        = var.zone

  resources {
    cores  = 2
    memory = 4
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 20
      type     = "network-ssd"
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.zone_a.id
    security_group_ids = [yandex_vpc_security_group.vm.id]
    nat                = true
    nat_ip_address     = yandex_vpc_address.vm.external_ipv4_address[0].address
  }

  metadata = {
    user-data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
      ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
      repo_url       = var.repo_url
      repo_ref       = var.repo_ref
      static_bucket  = var.static_bucket
    })
  }
}
