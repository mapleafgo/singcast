#!/usr/bin/env bash
set -euo pipefail

if (( $# == 0 )); then
  echo '用法: with-private-dns.sh <隔离测试命令> [参数...]' >&2
  exit 2
fi

test_bin=$(mktemp -d)
trap 'rm -rf -- "$test_bin"' EXIT

# 固定发布内核会直接启动 resolvectl。测试流量使用地址直连，跳过宿主 DNS 操作。
cat > "$test_bin/resolvectl" <<'STUB'
#!/bin/sh
printf '跳过隔离测试的 resolvectl %s\n' "$1" >&2
exit 0
STUB
chmod +x "$test_bin/resolvectl"

# 使用独立配置，避免加载宿主的 D-Bus 服务激活目录。
cat > "$test_bin/dbus.conf" <<'DBUS'
<busconfig>
  <type>session</type>
  <listen>unix:tmpdir=/tmp</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*"/>
    <allow receive_sender="*"/>
    <allow own="*"/>
  </policy>
</busconfig>
DBUS

dbus-run-session --config-file="$test_bin/dbus.conf" -- bash -euc '
  test_bin=$1
  shift
  export PATH="$test_bin:$PATH"
  export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
  export SYSTEMD_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
  test "$(command -v resolvectl)" = "$test_bin/resolvectl"
  exec "$@"
' bash "$test_bin" "$@"
