# --- Балансировщик нагрузки Yandex Application Load Balancer (требование 4) ---

# Целевая группа: ВМ с приложением
resource "yandex_alb_target_group" "app" {
  name = "todo-targets"

  target {
    subnet_id  = yandex_vpc_subnet.zone_a.id
    ip_address = yandex_compute_instance.app.network_interface[0].ip_address
  }
}

# Бэкенд: порт 80 на ВМ, проверка доступности по /health
resource "yandex_alb_backend_group" "app" {
  name = "todo-backend"

  http_backend {
    name             = "todo"
    weight           = 1
    port             = 80
    target_group_ids = [yandex_alb_target_group.app.id]

    healthcheck {
      timeout  = "3s"
      interval = "5s"

      http_healthcheck {
        path = "/health"
      }
    }
  }
}

# Маршрутизация: все запросы идут на бэкенд приложения
resource "yandex_alb_http_router" "main" {
  name = "todo-router"
}

resource "yandex_alb_virtual_host" "main" {
  name           = "todo-host"
  http_router_id = yandex_alb_http_router.main.id

  route {
    name = "all"

    http_route {
      http_route_action {
        backend_group_id = yandex_alb_backend_group.app.id
        timeout          = "30s"
      }
    }
  }
}

# Сам балансировщик: в двух зонах, слушает порт 80, публичный адрес выдаётся автоматически
resource "yandex_alb_load_balancer" "main" {
  name               = "todo-alb"
  network_id         = yandex_vpc_network.main.id
  security_group_ids = [yandex_vpc_security_group.alb.id]

  # Создание балансировщика иногда занимает дольше стандартных 10 минут.
  timeouts {
    create = "30m"
    update = "30m"
    delete = "30m"
  }

  allocation_policy {
    location {
      zone_id   = var.zone
      subnet_id = yandex_vpc_subnet.zone_a.id
    }

    # Вторая зона включается переменной alb_two_zones (по умолчанию выключена:
    # балансировщик в одной зоне создаётся быстрее и надёжнее).
    dynamic "location" {
      for_each = var.alb_two_zones ? [1] : []

      content {
        zone_id   = var.second_zone
        subnet_id = yandex_vpc_subnet.second.id
      }
    }
  }

  listener {
    name = "http"

    endpoint {
      address {
        external_ipv4_address {}
      }
      ports = [80]
    }

    http {
      handler {
        http_router_id = yandex_alb_http_router.main.id
      }
    }
  }
}
