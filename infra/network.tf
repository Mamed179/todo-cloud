# --- Виртуальная сеть и подсети (требование 6) ---

resource "yandex_vpc_network" "main" {
  name = "todo-network"
}

resource "yandex_vpc_subnet" "zone_a" {
  name           = "todo-subnet-a"
  zone           = var.zone
  network_id     = yandex_vpc_network.main.id
  v4_cidr_blocks = ["10.10.1.0/24"]
}

resource "yandex_vpc_subnet" "zone_b" {
  name           = "todo-subnet-b"
  zone           = var.second_zone
  network_id     = yandex_vpc_network.main.id
  v4_cidr_blocks = ["10.10.2.0/24"]
}

# --- Группа безопасности балансировщика ---
# Единственная точка входа пользователей из интернета.

resource "yandex_vpc_security_group" "alb" {
  name       = "todo-alb-sg"
  network_id = yandex_vpc_network.main.id

  ingress {
    description    = "HTTP от пользователей"
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description       = "Проверки доступности ALB"
    protocol          = "TCP"
    port              = 30080
    predefined_target = "loadbalancer_healthchecks"
  }

  egress {
    description    = "Трафик к бэкендам"
    protocol       = "ANY"
    v4_cidr_blocks = ["10.10.0.0/16"]
    from_port      = 0
    to_port        = 65535
  }
}

# --- Группа безопасности ВМ с приложением ---

resource "yandex_vpc_security_group" "vm" {
  name       = "todo-vm-sg"
  network_id = yandex_vpc_network.main.id

  ingress {
    description       = "HTTP только от балансировщика"
    protocol          = "TCP"
    port              = 80
    security_group_id = yandex_vpc_security_group.alb.id
  }

  ingress {
    description    = "SSH только с доверенного адреса"
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = var.ssh_allowed_cidrs
  }

  egress {
    description    = "Исходящий трафик (apt, pip, Object Storage)"
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
    from_port      = 0
    to_port        = 65535
  }
}
