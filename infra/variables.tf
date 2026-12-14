variable "folder_id" {
  description = "ID каталога Yandex Cloud, в котором создаются ресурсы"
  type        = string
}

variable "zone" {
  description = "Основная зона доступности (там будет ВМ)"
  type        = string
  default     = "ru-central1-a"
}

variable "second_zone" {
  description = "Вторая зона для балансировщика (ru-central1-b для новых ресурсов недоступна)"
  type        = string
  default     = "ru-central1-d"
}

variable "ssh_allowed_cidrs" {
  description = "Список адресов, с которых разрешён SSH, например [\"203.0.113.10/32\"]"
  type        = list(string)

  validation {
    condition = length(var.ssh_allowed_cidrs) > 0 && alltrue([
      for c in var.ssh_allowed_cidrs : can(cidrhost(c, 0)) && c != "0.0.0.0/0"
    ])
    error_message = "Укажите хотя бы один адрес в формате CIDR (например 203.0.113.10/32) и не открывайте SSH всему интернету (0.0.0.0/0)."
  }
}

variable "ssh_public_key_path" {
  description = "Путь к ПУБЛИЧНОМУ SSH-ключу (файл .pub)"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "repo_url" {
  description = "Адрес публичного Git-репозитория с приложением (https://github.com/...)"
  type        = string
}

variable "repo_ref" {
  description = "Ветка или тег репозитория"
  type        = string
  default     = "main"
}

variable "static_bucket" {
  description = "Имя бакета Object Storage со статикой. Бакет создаёт Terraform, имя должно быть уникальным во всём Yandex Cloud"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.static_bucket))
    error_message = "Имя бакета: 3-63 символа, строчные латинские буквы, цифры и дефисы."
  }
}

variable "disk_type" {
  description = "Тип загрузочного диска ВМ: network-ssd (по гайду) или network-hdd, если SSD в зоне закончился"
  type        = string
  default     = "network-ssd"

  validation {
    condition     = contains(["network-ssd", "network-hdd"], var.disk_type)
    error_message = "Допустимые значения: network-ssd или network-hdd."
  }
}

variable "alb_two_zones" {
  description = "Разместить балансировщик в двух зонах (true) или в одной (false)"
  type        = bool
  default     = false
}
