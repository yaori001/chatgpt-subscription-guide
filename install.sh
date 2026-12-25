#!/usr/bin/env bash
#
# 一键部署个人 SOCKS5 代理，并在服务器上生成 FlClash 订阅链接。
# 支持系统：Ubuntu 24.04（需要 root 权限和 systemd）。
#
# 用法：
#   curl -fsSL https://github.com/yaori001/chatgpt-subscription-guide/raw/main/install.sh | sudo bash
#   curl -fsSL https://github.com/yaori001/chatgpt-subscription-guide/raw/main/install.sh | sudo bash -s -- --reset
#
set -Eeuo pipefail
umask 077
unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY all_proxy NO_PROXY no_proxy

SOCKS_PORT="${SOCKS_PORT:-1080}"
SUB_PORT="${SUB_PORT:-8787}"
PUBLIC_IP_OVERRIDE="${PUBLIC_IP:-}"
RESET=0

STATE_DIR="/opt/socks5-proxy"
STATE_FILE="$STATE_DIR/state.env"
SUB_TOKEN_FILE="$STATE_DIR/sub_token"
SUB_CONFIG_FILE="$STATE_DIR/subscription.yaml"
SUB_SERVER_FILE="$STATE_DIR/sub_server.py"
INFO_FILE="/root/socks5-proxy-info.txt"
DANTE_CONF="/etc/danted.conf"
SUB_UNIT="/etc/systemd/system/socks5-sub.service"
SUB_USER="socks5-sub"
PROXY_USER=""
PROXY_PASS=""
SUB_TOKEN=""
PUBLIC_IP=""
OLD_PROXY_USER=""

usage() {
    cat <<'EOF'
一键部署 SOCKS5 代理（Ubuntu 24.04）

用法：
  sudo bash install.sh                 安装；重复执行会沿用原凭据
  sudo bash install.sh --reset         重新生成密码和订阅链接
  sudo bash install.sh --help          显示本帮助

可选环境变量（首次安装时生效）：
  SOCKS_PORT=1080    SOCKS5 代理端口
  SUB_PORT=8787      FlClash 订阅服务端口
  PUBLIC_IP=1.2.3.4  手动指定服务器公网 IPv4（默认自动探测）
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --reset)
            RESET=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf '未知参数：%s\n\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

fail() {
    printf '\n[失败] %s\n' "$*" >&2
    exit 1
}

on_error() {
    local rc=$?
    trap - ERR
    printf '\n[失败] 安装过程意外中止（退出码 %s）。\n' "$rc" >&2
    printf '可查看服务日志：journalctl -u danted -n 50 --no-pager\n' >&2
    printf '               journalctl -u socks5-sub -n 50 --no-pager\n' >&2
    exit "$rc"
}
trap on_error ERR

if [[ "${EUID}" -ne 0 ]]; then
    fail "请用 root 身份运行：在命令前加 sudo，或先执行 sudo -i。"
fi

if [[ ! -r /etc/os-release ]]; then
    fail "无法读取 /etc/os-release，无法确认系统版本。"
fi
# shellcheck disable=SC1091
. /etc/os-release
if [[ "${ID:-}" != "ubuntu" || "${VERSION_ID:-}" != "24.04" ]]; then
    fail "本脚本只支持 Ubuntu 24.04，当前系统：${PRETTY_NAME:-未知}。"
fi

if ! command -v systemctl >/dev/null 2>&1 || [[ ! -d /run/systemd/system ]]; then
    fail "这个系统没有在运行 systemd，无法注册后台服务。请使用正常的 Ubuntu 24.04 VPS。"
fi

validate_port() {
    local port="${1:-}"
    [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] || return 1
    (( 10#$port >= 1 && 10#$port <= 65535 ))
}

is_ipv4() {
    local ip="${1:-}"
    local IFS=.
    local a b c d
    [[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
    read -r a b c d <<< "$ip"
    (( 10#$a <= 255 && 10#$b <= 255 && 10#$c <= 255 && 10#$d <= 255 ))
}

# 如果已经部署过，沿用原来的端口和凭据；--reset 只更换凭据。
if [[ -f "$STATE_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$STATE_FILE"
    OLD_PROXY_USER="${PROXY_USER:-}"
fi
if [[ "$RESET" -eq 1 ]]; then
    PROXY_USER=""
    PROXY_PASS=""
    SUB_TOKEN=""
fi

validate_port "$SOCKS_PORT" || fail "SOCKS5 端口不合法：$SOCKS_PORT"
validate_port "$SUB_PORT" || fail "订阅服务端口不合法：$SUB_PORT"
[[ "$SOCKS_PORT" != "$SUB_PORT" ]] || fail "SOCKS5 端口和订阅端口不能相同。"

if ! [[ "${PROXY_PASS:-}" =~ ^[0-9a-f]{48}$ ]] || ! [[ "${SUB_TOKEN:-}" =~ ^[0-9a-f]{48}$ ]]; then
    # 首次安装、--reset，或旧状态文件不完整时重新生成全部凭据。
    PROXY_USER=""
    PROXY_PASS=""
    SUB_TOKEN=""
fi

printf '==> 安装运行所需的软件包...\n'
export DEBIAN_FRONTEND=noninteractive
if ! apt-get update -qq; then
    fail "apt-get update 失败，请检查 VPS 的网络或软件源。"
fi
if ! apt-get install -y -qq --no-install-recommends dante-server python3 openssl curl ca-certificates iproute2; then
    fail "安装 dante-server 等软件失败，请检查上面的 apt 输出。"
fi

if [[ -z "$PROXY_USER" ]]; then
    PROXY_USER="s5u_$(openssl rand -hex 4)"
    PROXY_PASS="$(openssl rand -hex 24)"
    SUB_TOKEN="$(openssl rand -hex 24)"
fi

detect_public_ip() {
    local url candidate
    for url in https://api.ipify.org https://ifconfig.me/ip https://ipinfo.io/ip https://icanhazip.com; do
        candidate="$(curl -4 --noproxy '*' -fsS --connect-timeout 5 --max-time 10 "$url" 2>/dev/null | tr -d '[:space:]' || true)"
        if is_ipv4 "$candidate"; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    return 1
}

printf '==> 确认服务器公网 IP 和默认网卡...\n'
detected_ip="$(detect_public_ip || true)"
if is_ipv4 "${PUBLIC_IP_OVERRIDE:-}"; then
    PUBLIC_IP="$PUBLIC_IP_OVERRIDE"
elif is_ipv4 "${detected_ip:-}"; then
    PUBLIC_IP="$detected_ip"
elif is_ipv4 "${PUBLIC_IP:-}"; then
    printf '    提示：暂时无法联网探测 IP，继续使用上次保存的 %s\n' "$PUBLIC_IP"
else
    fail "无法获取公网 IPv4。请检查 VPS 网络，或手动指定：PUBLIC_IP=你的IP sudo -E bash install.sh"
fi

DEFAULT_IFACE="${SOCKS_IFACE:-$(ip -4 route show default | awk '{for (i = 1; i <= NF; i++) if ($i == "dev") {print $(i + 1); exit}}')}"
if [[ -z "$DEFAULT_IFACE" ]] || ! ip link show dev "$DEFAULT_IFACE" >/dev/null 2>&1; then
    fail "无法识别默认网卡，请检查 ip -4 route show default 的输出。"
fi
printf '    公网 IP：%s，默认网卡：%s\n' "$PUBLIC_IP" "$DEFAULT_IFACE"

printf '==> 创建 SOCKS5 认证账号...\n'
if ! id -u "$PROXY_USER" >/dev/null 2>&1; then
    useradd --system --no-create-home --shell /usr/sbin/nologin "$PROXY_USER"
fi
# Ubuntu 24.04 的 chpasswd 默认使用 yescrypt，而 dante 1.4.3 的 username
# 认证只能验证部分哈希格式；明确改用 SHA-512 crypt，才能正常认证。
printf '%s:%s\n' "$PROXY_USER" "$PROXY_PASS" | chpasswd --crypt-method SHA512
chage -m 0 -M 99999 -E -1 "$PROXY_USER" >/dev/null 2>&1 || true

printf '==> 写入 dante-server 配置...\n'
DANTE_TMP="${DANTE_CONF}.new.$$"
trap 'rm -f "${DANTE_CONF}.new.$$" "${STATE_DIR}"/*.new.$$ 2>/dev/null || true' EXIT
cat > "$DANTE_TMP" <<EOF
# Managed by socks5-proxy install.sh — do not edit by hand.
logoutput: stderr

internal.protocol: ipv4
internal: 0.0.0.0 port = ${SOCKS_PORT}
external.protocol: ipv4
external: ${DEFAULT_IFACE}

clientmethod: none
socksmethod: username
user.privileged: root
user.unprivileged: proxy

client pass {
    from: 0.0.0.0/0 to: 0.0.0.0/0
    log: error
}

# 不允许通过代理访问回环地址、内网和云厂商元数据地址。
socks block {
    from: 0.0.0.0/0 to: 127.0.0.0/8
    log: error
}
socks block {
    from: 0.0.0.0/0 to: 10.0.0.0/8
    log: error
}
socks block {
    from: 0.0.0.0/0 to: 172.16.0.0/12
    log: error
}
socks block {
    from: 0.0.0.0/0 to: 192.168.0.0/16
    log: error
}
socks block {
    from: 0.0.0.0/0 to: 169.254.0.0/16
    log: error
}
socks block {
    from: 0.0.0.0/0 to: 100.64.0.0/10
    log: error
}

# 只允许上面创建的账号，且仅允许 TCP connect。
socks pass {
    from: 0.0.0.0/0 to: 0.0.0.0/0
    user: ${PROXY_USER}
    command: connect
    protocol: tcp
    log: error
}

socks block {
    from: 0.0.0.0/0 to: 0.0.0.0/0
    log: error
}
EOF
chmod 600 "$DANTE_TMP"
if ! danted -V -f "$DANTE_TMP"; then
    fail "danted 配置校验未通过。"
fi
install -o root -g root -m 0600 "$DANTE_TMP" "$DANTE_CONF"
rm -f "$DANTE_TMP"

printf '==> 创建订阅服务...\n'
if ! id -u "$SUB_USER" >/dev/null 2>&1; then
    useradd --system --user-group --no-create-home --shell /usr/sbin/nologin "$SUB_USER"
fi
SUB_GROUP="$(id -gn "$SUB_USER")"
install -d -m 0750 -o root -g "$SUB_GROUP" "$STATE_DIR"
chown root:"$SUB_GROUP" "$STATE_DIR"
chmod 0750 "$STATE_DIR"

SUB_SERVER_TMP="${SUB_SERVER_FILE}.new.$$"
cat > "$SUB_SERVER_TMP" <<'PY'
#!/usr/bin/env python3
"""Serve exactly one generated FlClash subscription over HTTP."""
import hmac
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

STATE_DIR = Path("/opt/socks5-proxy")
TOKEN_FILE = STATE_DIR / "sub_token"
CONFIG_FILE = STATE_DIR / "subscription.yaml"


class Handler(BaseHTTPRequestHandler):
    server_version = "socks5-sub/1.0"
    sys_version = ""
    protocol_version = "HTTP/1.0"

    def _deny(self) -> None:
        body = b"Not found\n"
        self.send_response(404)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def _serve(self) -> None:
        path = urlsplit(self.path).path
        token = TOKEN_FILE.read_text(encoding="ascii").strip()
        expected = f"/sub/{token}.yaml".encode("ascii")
        if not hmac.compare_digest(path.encode("utf-8", "surrogatepass"), expected):
            self._deny()
            return
        body = CONFIG_FILE.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", "text/yaml; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Disposition", 'inline; filename="flclash.yaml"')
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def do_GET(self) -> None:
        try:
            self._serve()
        except (OSError, UnicodeError, ValueError):
            self.send_error(500, "Internal Server Error")

    do_HEAD = do_GET

    def log_message(self, format: str, *args: object) -> None:
        # Do not write request paths (the token is part of the path) to logs.
        return


def main() -> None:
    port = int(os.environ.get("SOCKS5_SUB_PORT", "8787"))
    server = ThreadingHTTPServer(("0.0.0.0", port), Handler)
    server.serve_forever()


if __name__ == "__main__":
    main()
PY
install -o root -g root -m 0644 "$SUB_SERVER_TMP" "$SUB_SERVER_FILE"
rm -f "$SUB_SERVER_TMP"

SUB_TOKEN_TMP="${SUB_TOKEN_FILE}.new.$$"
printf '%s\n' "$SUB_TOKEN" > "$SUB_TOKEN_TMP"
install -o root -g "$SUB_GROUP" -m 0640 "$SUB_TOKEN_TMP" "$SUB_TOKEN_FILE"
rm -f "$SUB_TOKEN_TMP"

SUB_CONFIG_TMP="${SUB_CONFIG_FILE}.new.$$"
cat > "$SUB_CONFIG_TMP" <<EOF
# Generated by socks5-proxy install.sh. Treat this file as a secret.
proxies:
  - name: "美国 SOCKS5"
    type: socks5
    server: "${PUBLIC_IP}"
    port: ${SOCKS_PORT}
    username: "${PROXY_USER}"
    password: "${PROXY_PASS}"
    udp: false

proxy-groups:
  - name: "PROXY"
    type: select
    proxies:
      - "美国 SOCKS5"
      - "DIRECT"

rules:
  - "MATCH,PROXY"
EOF
install -o root -g "$SUB_GROUP" -m 0640 "$SUB_CONFIG_TMP" "$SUB_CONFIG_FILE"
rm -f "$SUB_CONFIG_TMP"

SUB_UNIT_TMP="${SUB_UNIT}.new.$$"
cat > "$SUB_UNIT_TMP" <<EOF
[Unit]
Description=FlClash subscription endpoint for the local SOCKS5 proxy
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=${SUB_USER}
Group=${SUB_GROUP}
Environment=SOCKS5_SUB_PORT=${SUB_PORT}
ExecStart=/usr/bin/python3 ${SUB_SERVER_FILE}
Restart=on-failure
RestartSec=2
UMask=0077
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
ProtectControlGroups=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
RestrictAddressFamilies=AF_INET AF_INET6
LockPersonality=yes
CapabilityBoundingSet=
AmbientCapabilities=

[Install]
WantedBy=multi-user.target
EOF
install -o root -g root -m 0644 "$SUB_UNIT_TMP" "$SUB_UNIT"
rm -f "$SUB_UNIT_TMP"

STATE_TMP="${STATE_FILE}.new.$$"
{
    printf 'SOCKS_PORT=%q\n' "$SOCKS_PORT"
    printf 'SUB_PORT=%q\n' "$SUB_PORT"
    printf 'PUBLIC_IP=%q\n' "$PUBLIC_IP"
    printf 'PROXY_USER=%q\n' "$PROXY_USER"
    printf 'PROXY_PASS=%q\n' "$PROXY_PASS"
    printf 'SUB_TOKEN=%q\n' "$SUB_TOKEN"
} > "$STATE_TMP"
install -o root -g root -m 0600 "$STATE_TMP" "$STATE_FILE"
rm -f "$STATE_TMP"

SUBSCRIPTION_URL="http://${PUBLIC_IP}:${SUB_PORT}/sub/${SUB_TOKEN}.yaml"

printf '==> 在新装系统上放行端口（仅在 UFW 已启用时）...\n'
if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -qi '^Status: active'; then
    ufw allow "${SOCKS_PORT}/tcp" >/dev/null
    ufw allow "${SUB_PORT}/tcp" >/dev/null
    printf '    已添加 UFW 规则：TCP %s、TCP %s\n' "$SOCKS_PORT" "$SUB_PORT"
else
    printf '    UFW 未启用，跳过。若云厂商有安全组，请在控制台放行 TCP %s 和 TCP %s。\n' "$SOCKS_PORT" "$SUB_PORT"
fi

printf '==> 启动并设置开机自启...\n'
systemctl daemon-reload
systemctl enable danted >/dev/null 2>&1
systemctl restart danted
systemctl enable socks5-sub >/dev/null 2>&1
systemctl restart socks5-sub

printf '==> 自检服务...\n'
if ! systemctl is-active --quiet danted; then
    journalctl -u danted -n 30 --no-pager >&2 || true
    fail "danted 没有成功启动。"
fi
if ! systemctl is-active --quiet socks5-sub; then
    journalctl -u socks5-sub -n 30 --no-pager >&2 || true
    fail "订阅服务没有成功启动。"
fi

sub_ok=0
for _ in 1 2 3 4 5 6 7 8 9 10; do
    if sub_body="$(curl --noproxy '*' -fsS --max-time 5 "http://127.0.0.1:${SUB_PORT}/sub/${SUB_TOKEN}.yaml" 2>/dev/null)" \
        && grep -Fq "server: \"${PUBLIC_IP}\"" <<< "$sub_body" \
        && grep -Fq "password: \"${PROXY_PASS}\"" <<< "$sub_body"; then
        sub_ok=1
        break
    fi
    sleep 0.5
done
if [[ "$sub_ok" -ne 1 ]]; then
    journalctl -u socks5-sub -n 30 --no-pager >&2 || true
    fail "订阅服务已启动，但本机读取订阅失败。"
fi

proxy_exit_ip=""
proxy_ready=0
for _ in 1 2 3 4 5 6 7 8 9 10; do
    if ss -ltnH "sport = :${SOCKS_PORT}" | grep -q .; then
        proxy_ready=1
        break
    fi
    sleep 0.5
done
if [[ "$proxy_ready" -ne 1 ]]; then
    journalctl -u danted -n 30 --no-pager >&2 || true
    fail "danted 没有监听 TCP ${SOCKS_PORT}。"
fi
for url in https://api.ipify.org https://ifconfig.me/ip https://ipinfo.io/ip; do
    # 不要加 --noproxy：这里必须真正经过刚部署的 SOCKS5 代理。
    candidate="$(curl -4 -fsS --connect-timeout 6 --max-time 20 \
        --socks5-hostname "${PROXY_USER}:${PROXY_PASS}@127.0.0.1:${SOCKS_PORT}" \
        "$url" 2>/dev/null || true)"
    candidate="$(printf '%s' "$candidate" | tr -d '[:space:]')"
    if is_ipv4 "$candidate"; then
        proxy_exit_ip="$candidate"
        break
    fi
done
if [[ -z "$proxy_exit_ip" ]]; then
    journalctl -u danted -n 30 --no-pager >&2 || true
    fail "代理进程已启动，但通过代理访问外网失败。请检查云防火墙是否放行 TCP ${SOCKS_PORT}，以及服务器能否访问外网。"
fi

if [[ -n "$OLD_PROXY_USER" && "$OLD_PROXY_USER" != "$PROXY_USER" && "$OLD_PROXY_USER" == s5u_* ]] && id -u "$OLD_PROXY_USER" >/dev/null 2>&1; then
    userdel "$OLD_PROXY_USER" >/dev/null 2>&1 || true
fi

trap - ERR
INFO_TMP="${INFO_FILE}.new.$$"
cat > "$INFO_TMP" <<EOF
===== SOCKS5 代理信息（请勿公开分享）=====

服务器：${PUBLIC_IP}
端口：${SOCKS_PORT}
协议：SOCKS5（账号密码认证，仅 TCP）
用户名：${PROXY_USER}
密码：${PROXY_PASS}

FlClash 订阅链接：
${SUBSCRIPTION_URL}

FlClash 下载：https://github.com/concord-net/FlClash/releases/
FlClash 操作：配置 → 添加配置 → 从链接导入 → 粘贴上面的链接 → 导入 → 启用配置。

管理命令：
  查看状态：systemctl status danted socks5-sub --no-pager
  查看代理日志：journalctl -u danted -n 50 --no-pager
  重启代理：systemctl restart danted
  重新生成密码和订阅链接：
    curl -fsSL https://github.com/yaori001/chatgpt-subscription-guide/raw/main/install.sh | sudo bash -s -- --reset
EOF
install -o root -g root -m 0600 "$INFO_TMP" "$INFO_FILE"
rm -f "$INFO_TMP"
trap 'rm -f "${DANTE_CONF}.new.$$" "${STATE_DIR}"/*.new.$$ 2>/dev/null || true' EXIT

cat <<EOF

============================================================
 SOCKS5 代理部署成功
============================================================

FlClash 订阅链接（复制整行）：
${SUBSCRIPTION_URL}

代理地址：${PUBLIC_IP}:${SOCKS_PORT}
代理账号：${PROXY_USER}
代理密码：${PROXY_PASS}
出口 IP 自检：${proxy_exit_ip}（通过）

下一步：
  1. 打开 FlClash（官方下载：https://github.com/concord-net/FlClash/releases/）
     → 配置 → 添加配置 → 从链接导入
  2. 粘贴上面的订阅链接并导入，选中配置后启动
  3. 节点分组选 PROXY，即可通过这台 VPS 上网

提示：
  · 订阅链接和代理密码等同于你的账号，不要发到公开群或录进教程。
  · 提交给 FlClash 的节点只走 TCP，UDP 未启用。
  · 如果手机无法打开订阅链接，请确认云厂商安全组已放行
    TCP ${SUB_PORT}（订阅）和 TCP ${SOCKS_PORT}（代理）。
  · 以上信息已保存到 ${INFO_FILE}（仅 root 可读）。

============================================================
EOF
