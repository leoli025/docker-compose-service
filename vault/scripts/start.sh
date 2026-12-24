#!/bin/sh
set -e

export VAULT_ADDR=http://127.0.0.1:8200
INIT_FILE=/vault/init/init.txt

mkdir -p /vault/init

# 后台启动 Vault 服务
vault server -config=/vault/config -log-file=/vault/logs/vault.log &
VAULT_PID=$!

trap 'kill -TERM "$VAULT_PID" 2>/dev/null || true; wait "$VAULT_PID" 2>/dev/null || true' TERM INT

# 等待服务就绪（0=已解封，2=已封存，均表示服务已启动）
i=0
rc=0
while [ $i -lt 60 ]; do
  rc=0
  vault status >/dev/null 2>&1 || rc=$?
  if [ $rc -eq 0 ] || [ $rc -eq 2 ]; then
    break
  fi
  i=$((i + 1))
  sleep 1
done

if [ $rc -ne 0 ] && [ $rc -ne 2 ]; then
  echo "[vault-start] Vault 启动超时" >&2
  kill -TERM "$VAULT_PID" 2>/dev/null || true
  exit 1
fi

status_json=$(vault status -format=json 2>/dev/null | tr -d ' \n')

case "$status_json" in
  *'"initialized":true'*) initialized=true ;;
  *) initialized=false ;;
esac

if [ "$initialized" != "true" ]; then
  echo "[vault-start] 存储未初始化，开始初始化..."
  init_out=$(vault operator init \
    -key-shares="${VAULT_INIT_KEY_SHARES:-1}" \
    -key-threshold="${VAULT_INIT_KEY_THRESHOLD:-1}")
  echo "$init_out" > "$INIT_FILE"
  chmod 600 "$INIT_FILE" 2>/dev/null || true
  echo "[vault-start] 初始化完成，Unseal Key 与 Root Token 已保存到 $INIT_FILE："
  cat "$INIT_FILE"
  status_json=$(vault status -format=json 2>/dev/null | tr -d ' \n')
fi

case "$status_json" in
  *'"sealed":true'*)
    unseal_key="${VAULT_UNSEAL_KEY:-}"
    if [ -z "$unseal_key" ] && [ -f "$INIT_FILE" ]; then
      unseal_key=$(sed -n 's/^Unseal Key 1: //p' "$INIT_FILE" | head -n 1)
    fi
    if [ -z "$unseal_key" ]; then
      echo "[vault-start] 已初始化但处于封存状态，且未找到 Unseal Key（可设置 VAULT_UNSEAL_KEY 环境变量）" >&2
    else
      vault operator unseal "$unseal_key" >/dev/null
      echo "[vault-start] 解封完成"
    fi
    ;;
esac

wait "$VAULT_PID"
