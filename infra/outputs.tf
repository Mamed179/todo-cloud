output "network_id" {
  value = yandex_vpc_network.main.id
}

output "subnet_ids" {
  value = {
    zone_a = yandex_vpc_subnet.zone_a.id
    second = yandex_vpc_subnet.second.id
  }
}

output "security_group_ids" {
  value = {
    alb = yandex_vpc_security_group.alb.id
    vm  = yandex_vpc_security_group.vm.id
  }
}

output "public_ip" {
  value = yandex_compute_instance.app.network_interface[0].nat_ip_address
}

output "alb_public_ip" {
  description = "Адрес сайта: откройте http://<это значение> в браузере"
  value       = yandex_alb_load_balancer.main.listener[0].endpoint[0].address[0].external_ipv4_address[0].address
}

output "private_ip" {
  value = yandex_compute_instance.app.network_interface[0].ip_address
}

output "ydb_database_path" {
  value = yandex_ydb_database_serverless.journal.database_path
}

output "static_url" {
  description = "Адрес файла стилей в Object Storage"
  value       = "https://${yandex_storage_bucket.static.bucket}.storage.yandexcloud.net/static/tasks/style.css"
}
