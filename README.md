# 自建 VPN / 代理教程：从一台 VPS 搭起自己的“梯子”

一套可以照着做的入门教程：用 **WireGuard** 在 Linux VPS 上搭一个个人 VPN，让自己的电脑、手机通过这台服务器上网。默认路线是 WireGuard：开源、配置短、速度快，Windows、macOS、Linux、iOS、Android 都有官方客户端。

> **使用提醒**：请先确认你所在地区允许自建和使用 VPN／代理，并遵守服务器提供商的服务条款。不要用它从事违法活动、攻击他人网络或违反你所访问服务的条款。自建隧道不等于匿名，WireGuard 也不保证能通过所有网络。

## 目录

1. [准备清单](#1-准备清单)
2. [准备 VPS 和网络](#2-准备-vps-和网络)
3. [生成密钥](#3-生成密钥)
4. [配置服务器](#4-配置服务器)
5. [启动并检查服务器](#5-启动并检查服务器)
6. [配置客户端](#6-配置客户端)
7. [连不上怎么排查](#7-连不上怎么排查)
8. [多设备、加新设备与撤掉设备](#8-多设备加新设备与撤掉设备)
9. [安全与维护](#9-安全与维护)
10. [官方资料](#10-官方资料)

## 1. 准备清单

- 一台 **KVM 架构的 Linux VPS**（OpenVZ／LXC 不一定能运行 WireGuard 内核模块），带独立公网 IPv4。示例使用 Ubuntu 24.04，Debian 12 的命令基本相同。
- VPS 的 `root` 密码或 SSH 密钥，以及云厂商控制台（用来放行防火墙端口）。
- 一台测试用的客户端设备：Windows、macOS、Linux 电脑，或 iPhone、Android 手机。
- **不要**提前购买“一键脚本”“共享节点”。本教程只使用系统软件源里的 WireGuard。

先确认你能登录 VPS：

```bash
ssh root@你的服务器公网IP
```

下文命令中所有尖括号 `<...>` 都是占位符，需要换成真实值；配置文件里的 `<...>` 不能原样保留。

## 2. 准备 VPS 和网络

### 2.1 安装软件

登录服务器后安装 WireGuard、iptables（处理转发和 NAT）以及可选的二维码工具：

```bash
sudo apt update
sudo apt install -y wireguard iptables qrencode
```

### 2.2 记下两样东西

```bash
# 记下公网 IPv4，后面填到客户端的 Endpoint
curl -4 -s https://ifconfig.me

# 查默认网卡名：看 "dev" 后面的那个名字，例如 eth0、ens3
ip -4 route show default
```

下面把默认网卡名统一写作 `eth0`。**如果你的结果不是 `eth0`，后面服务器配置里的每一处 `eth0` 都要替换掉。**

### 2.3 放行端口

1. 在云厂商控制台的**安全组／防火墙**里添加入站规则：协议 **UDP**，端口 **51820**，来源 `0.0.0.0/0`。
2. 如果服务器上启用了 UFW，再执行：

```bash
sudo ufw allow 51820/udp
sudo ufw route allow in on wg0 out on eth0
```

没启用 UFW 就不需要执行这两条。若使用 firewalld、nftables 或云厂商的其他防火墙，思路相同：放行 UDP 51820，并允许 `wg0` 转发出站。

## 3. 生成密钥

每台设备有自己独立的密钥对。下面在服务器上生成**服务器**和**第一台客户端**的密钥：

```bash
sudo -i
umask 077
install -d -m 700 /etc/wireguard
cd /etc/wireguard
wg genkey | tee server.key | wg pubkey > server.pub
wg genkey | tee client1.key | wg pubkey > client1.pub
exit
```

查看需要填进配置的四个值：

```bash
sudo cat /etc/wireguard/server.key   # 服务器配置用
sudo cat /etc/wireguard/server.pub   # 客户端配置用
sudo cat /etc/wireguard/client1.key  # 客户端配置用
sudo cat /etc/wireguard/client1.pub  # 服务器配置用
```

私钥等同于设备身份，**不要发到群里、评论区，也不要提交到 Git 仓库**。

## 4. 配置服务器

用 `sudo nano /etc/wireguard/wg0.conf`（或你熟悉的编辑器）新建文件，填入以下内容：

```ini
[Interface]
Address = 10.66.66.1/24
ListenPort = 51820
PrivateKey = <服务器私钥>

# 把下面两行里的 eth0 都换成第 2.2 步查到的默认网卡名
PostUp = iptables -A FORWARD -i %i -j ACCEPT; iptables -A FORWARD -o %i -j ACCEPT; iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -j ACCEPT; iptables -D FORWARD -o %i -j ACCEPT; iptables -t nat -D POSTROUTING -o eth0 -j MASQUERADE

[Peer]
PublicKey = <client1 公钥>
AllowedIPs = 10.66.66.2/32
```

这里做了三件事：

- `Address = 10.66.66.1/24`：给 VPN 内网用 `10.66.66.0/24`，服务器自己是 `.1`。
- `[Peer]` + `AllowedIPs = 10.66.66.2/32`：只允许持有对应私钥的 `client1` 使用 `.2` 这个地址。
- `PostUp`／`PostDown`：启动时打开 IPv4 转发和 NAT，让客户端能把流量送出服务器。

接着开启系统的 IPv4 转发，给配置文件和启动脚本设置合适的权限，并设置开机自启：

```bash
echo 'net.ipv4.ip_forward=1' | sudo tee /etc/sysctl.d/99-wireguard.conf
sudo sysctl --system
sudo chmod 600 /etc/wireguard/wg0.conf
sudo chmod 700 /etc/wireguard
sudo systemctl enable --now wg-quick@wg0
```

## 5. 启动并检查服务器

```bash
sudo systemctl status wg-quick@wg0 --no-pager
sudo wg show
```

看到 `interface: wg0`、监听端口 `51820` 和 `peer:` 条目，就说明服务器端已经启动。此时还没有客户端连上来，所以暂时不会显示 `latest handshake`。

如果启动失败，直接查看具体报错：

```bash
sudo journalctl -u wg-quick@wg0 -n 50 --no-pager
```

常见原因是：配置里还留着 `<...>`、私钥或公钥抄错、`iptables` 没有安装、网卡名没替换。修改配置后执行：

```bash
sudo systemctl restart wg-quick@wg0
```

## 6. 配置客户端

在服务器上用 `sudo nano /etc/wireguard/client1.conf` 新建客户端配置，填入：

```ini
[Interface]
PrivateKey = <client1 私钥>
Address = 10.66.66.2/32
DNS = 1.1.1.1

[Peer]
PublicKey = <服务器公钥>
Endpoint = <服务器公网IP>:51820
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
```

- `Endpoint`：第 2.2 步记下的服务器公网 IPv4，加上 `:51820`。域名也可以，但必须是能解析到该 IP 的域名。
- `AllowedIPs = 0.0.0.0/0`：把所有 IPv4 流量都送进隧道（全局模式）。只想访问 VPN 内部的话，改成 `AllowedIPs = 10.66.66.0/24`。
- `DNS = 1.1.1.1`：让客户端在隧道里使用这个 DNS；如果 VPS 网络访问不了它，换成 `8.8.8.8` 等可用解析器。
- `PersistentKeepalive = 25`：客户端位于 NAT 后面时，每 25 秒发一个保活包，保持连接。

本教程只配置了 IPv4；客户端开启的 IPv6 流量不会进入隧道，需要时请另行配置并确认服务器支持。

给配置文件权限并把它传到客户端设备：

```bash
sudo chmod 600 /etc/wireguard/client1.conf
```

传输可以用你自己信任的方式，不要把含私钥的文件发到公开群或公开仓库。手机可以扫码导入（先在服务器上安装 `qrencode`）：

```bash
sudo qrencode -t ansiutf8 < /etc/wireguard/client1.conf
```

在手机安装 WireGuard 官方 App 后扫描终端里的二维码即可。

客户端操作：

- **Windows／macOS／iOS／Android**：从 [WireGuard 官方安装页](https://www.wireguard.com/install/) 获取对应客户端 → 导入 `client1.conf`（或扫码）→ 打开隧道开关。
- **Linux 命令行**：把文件放到 `/etc/wireguard/wg0.conf`，执行 `sudo wg-quick up wg0` 启动，`sudo wg-quick down wg0` 关闭。

连接成功后验证两处：

1. 在服务器执行 `sudo wg show`，`peer` 下应出现 `latest handshake` 和收发字节数。
2. 在开启了隧道的客户端访问 [ifconfig.me](https://ifconfig.me/)，显示的出口 IP 应该是 VPS 的公网 IP。

## 7. 连不上怎么排查

按顺序检查，别上来就重装系统：

| 现象 | 先检查什么 |
|---|---|
| 客户端一直没握手，服务器 `sudo wg show` 也没有 `latest handshake` | 云安全组和系统防火墙是否放行 **UDP 51820**；`Endpoint` 的 IP、端口是否写对；两端的公钥是否抄对；服务器 `sudo ss -lunp \| grep 51820` 是否在监听。 |
| 有 `latest handshake`，但打不开网页 | 服务器 `sysctl net.ipv4.ip_forward` 是否为 `1`；`wg0.conf` 里的 `eth0` 是否替换成真实网卡名；`PostUp` 是否成功执行。看 `sudo journalctl -u wg-quick@wg0 -n 50 --no-pager`。 |
| 能 ping 通 `10.66.66.1`，但域名打不开或 IP 网站也打不开 | 先试 `ping 1.1.1.1` 区分 DNS 和转发问题；反向检查客户端的 `DNS`、服务器是否允许转发和出站。 |
| 同一个配置，家里 Wi-Fi 能用，校园网／公司网或手机流量不能用 | 这些网络可能拦截了 UDP；可先在客户端 `[Interface]` 里加一行 `MTU = 1280` 再试。若 UDP 被整体阻断，WireGuard 这类通用 VPN 可能无法在该网络使用，不要把它当作“任何网络都能连”的工具。 |
| 服务器上提示 `iptables: command not found` | 执行 `sudo apt install -y iptables` 后重启 `wg-quick@wg0`。 |

WireGuard 的设计目标是简单、高效的加密隧道，**不是伪装流量**。它的端口被网络策略阻断时，换端口也未必能解决；请根据所在地区的法律和网络规定选择合规方案。

## 8. 多设备、加新设备与撤掉设备

**加第二台设备**：为新设备单独生成一对密钥，不要复制 `client1` 的私钥。

```bash
sudo -i
umask 077
install -d -m 700 /etc/wireguard
cd /etc/wireguard
wg genkey | tee client2.key | wg pubkey > client2.pub
exit
```

在服务器 `wg0.conf` 末尾追加一段，然后 `sudo systemctl restart wg-quick@wg0`：

```ini
[Peer]
PublicKey = <client2 公钥>
AllowedIPs = 10.66.66.3/32
```

新设备的 `clientN.conf` 使用 `client2` 的私钥，`Address = 10.66.66.3/32`。每多一台设备就换一个新 IP，例如 `.4`、`.5`。

**设备丢失或不再使用**：从 `wg0.conf` 里删掉它对应的整个 `[Peer]` 段，再执行 `sudo systemctl restart wg-quick@wg0`。这就是 WireGuard 的“吊销”方式——没有单独改密码的步骤，删除公钥即可。

**关闭 VPN 服务**：

```bash
sudo systemctl disable --now wg-quick@wg0
```

## 9. 安全与维护

- **私钥不泄露**：`server.key`、`client*.key` 和含私钥的 `.conf` 文件都不要提交到 Git，不要截图分享。仓库的 `.gitignore` 已挡住常见密钥和配置文件。
- **一人一密钥**：不要多人共用一份配置；有人退出就删掉对应 `[Peer]`。
- **不要把服务器变成公共代理**：只在服务端填你自己设备的公钥和 `/32` 地址。
- **及时更新系统**：定期执行 `sudo apt update && sudo apt upgrade`，只开放必要的端口；SSH 建议用密钥登录并关闭密码登录。
- **认清它能做什么**：VPN 只保护客户端到你的 VPS 这一段；VPS 提供商仍能看到你访问的目的地址和流量特征。自建不等于匿名，不应用于违法用途。
- **更换服务器或 IP**：更新客户端 `Endpoint` 即可；如果重新生成服务器密钥，所有客户端都要换成新的服务器公钥。

## 10. 官方资料

- [WireGuard 官方网站](https://www.wireguard.com/)
- [WireGuard 官方安装页（各平台客户端与系统包）](https://www.wireguard.com/install/)
- [WireGuard 快速开始与密钥生成](https://www.wireguard.com/quickstart/)
- [WireGuard 协议与密码学说明](https://www.wireguard.com/protocol/)

---

最后更新：2026-12-25
