ui = true

storage "file" {
  path = "/vault/file"
}

listener "tcp" {
  address     = "0.0.0.0:8200"
  tls_disable = true
}

default_lease_ttl = "168h"  # 默认租约7天
max_lease_ttl     = "720h"  # 最大租约30天