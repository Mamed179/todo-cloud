output "network_id" {
  value = yandex_vpc_network.main.id
}

output "subnet_ids" {
  value = {
    zone_a = yandex_vpc_subnet.zone_a.id
    zone_b = yandex_vpc_subnet.zone_b.id
  }
}

output "security_group_ids" {
  value = {
    alb = yandex_vpc_security_group.alb.id
    vm  = yandex_vpc_security_group.vm.id
  }
}

output "public_ip" {
  value = yandex_vpc_address.vm.external_ipv4_address[0].address
}

output "private_ip" {
  value = yandex_compute_instance.app.network_interface[0].ip_address
}
