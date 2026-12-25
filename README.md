<h1 align="center">ChatGPT 订阅教程</h1>

<p align="center">
  <strong>万事达卡 / VISA + Google Play · 安卓保姆级教程</strong><br>
  从自建 SOCKS5 网络节点、准备卡片和 Google 账号，到在 Google Play 订阅 ChatGPT Plus，再到取消自动续费。
</p>

<p align="center">
  <a href="#完整视频">完整视频</a> ·
  <a href="#1-准备网络自建-socks5--flclash">准备网络</a> ·
  <a href="#2-办一张-mastercardvisa-卡">办卡</a> ·
  <a href="#3-打开手机的-google-基础服务">Google 服务</a> ·
  <a href="#4-注册-google-账号">Google 账号</a> ·
  <a href="#5-在-google-play-绑定卡片">绑卡</a> ·
  <a href="#6-下载-chatgpt-并订阅-plus">订阅 Plus</a> ·
  <a href="#7-取消自动续费别白扣钱">取消续费</a> ·
  <a href="#8-常见问题与安全提醒">常见问题</a> ·
  <a href="#联系与赞赏">联系与赞赏</a> ·
  <a href="#附录一键脚本说明">脚本附录</a>
</p>

<p align="center">
  <code>安卓教程</code>
  <code>Mastercard / VISA</code>
  <code>Google Play</code>
  <code>Ubuntu 24.04</code>
  <code>SOCKS5 + FlClash</code>
</p>

## 完整视频

https://github.com/user-attachments/assets/6cd0e696-3140-41bb-9519-c27474eec617

*▶ 完整视频（04:25，无声画面版，内嵌 720p）。也可以[查看 1080p 原片](docs/videos/full-tutorial-1080p.mp4)；所有分节视频都在 [docs/videos](docs/videos)。*

> 本教程是个人经验分享，不是 OpenAI、Google 或任何银行的官方文档。套餐、价格、界面和地区可用性会变化，请以 App 和官网实时显示为准；请遵守所在地区法律及服务条款。不要向任何人泄露密码、验证码、卡号或安全码。
>
> 本教程讲安卓，苹果的下一期再讲。

## 目录

- [完整视频](#完整视频)
- [整体流程](#整体流程)
- [1. 准备网络：自建 SOCKS5 + FlClash](#1-准备网络自建-socks5--flclash)
  - [1.1 购买 VPS](#11-购买-vps)
  - [1.2 用 GMSSH 连接服务器](#12-用-gmssh-连接服务器)
  - [1.3 执行一键部署脚本](#13-执行一键部署脚本)
  - [1.4 把订阅导入 FlClash](#14-把订阅导入-flclash)
- [2. 办一张 Mastercard／VISA 卡](#2-办一张-mastercardvisa-卡)
- [3. 打开手机的 Google 基础服务](#3-打开手机的-google-基础服务)
- [4. 注册 Google 账号](#4-注册-google-账号)
- [5. 在 Google Play 绑定卡片](#5-在-google-play-绑定卡片)
- [6. 下载 ChatGPT 并订阅 Plus](#6-下载-chatgpt-并订阅-plus)
- [7. 取消自动续费，别白扣钱](#7-取消自动续费别白扣钱)
- [8. 常见问题与安全提醒](#8-常见问题与安全提醒)
- [联系与赞赏](#联系与赞赏)
- [附录：一键脚本说明](#附录一键脚本说明)
  - [它会做什么](#它会做什么)
  - [常用命令](#常用命令)
  - [排错速查](#排错速查)

## 整体流程

1. **准备网络**：买一台美国 VPS，在终端运行一键脚本，拿到 FlClash 订阅链接。
2. **准备账号**：开启手机上的 Google 移动服务，注册一个 Google 账号。
3. **准备支付**：准备 Mastercard／VISA 卡，在 Google Play 里绑定。
4. **订阅与取消**：在 Google Play 下载 ChatGPT → 订阅 Plus → 需要时取消续费。

---

## 1. 准备网络：自建 SOCKS5 + FlClash

如果手机已经能正常使用 Google Play 和 ChatGPT，可以跳过这一节。这一节只是一小部分，完整订阅步骤从第 2 节开始。

> 梯子软件使用 **FlClash**，请到 [concord-net/FlClash Releases](https://github.com/concord-net/FlClash/releases/) 下载对应系统的安装包。

### 1.1 购买 VPS

1. 打开教程购买入口：<https://www.1zero.cn/tianyiZCQMHQBW>，随便点开一个产品。如果你还没有服务器，可以在这里用我的链接购买，我能获得一点微薄的收益。
2. 在左侧商品分类里找到「跨境电商｜双ISP」，选择 **美国宽ISP A区** 或 **美国宽ISP B区** 都可以。
3. 系统选择 **Ubuntu-24.04**（页面可能显示为 `Ubuntu-24.04.1-x64`）。截图里的实例是 2 核 2GB 的 A 型；具体配置、价格和库存以你下单时的页面为准。
4. 购买完成后进入控制台，点「管理实例」，记下 **IP 地址、用户名、密码、端口**。端口默认是 `22`，如果显示的不是 22，以控制台里的为准。

**图示：**

![打开购买入口，随便点开一个产品](docs/images/01-pick-product.png)

*图 1：打开购买入口，随便点开一个产品。*

![在左侧找到跨境电商双ISP分类](docs/images/02-find-dual-isp.png)

*图 2：在左侧菜单找到「跨境电商｜双ISP」，再选「美国宽ISP A区」或「B区」（红框内）。*

![双ISP 菜单放大，美国宽ISP A区与B区](docs/images/03-isp-menu-zoom.png)

*图 3：菜单放大，美国宽ISP A区、B区都可以。*

![实例列表里点击管理实例](docs/images/04-instance-row.png)

*图 4：买完后在控制台找到这台 Ubuntu 24.04 实例，点右侧的「管理实例」。*

![实例详情里的 IP 地址和登录信息](docs/images/05-instance-detail.png)

*图 5：在实例详情里找到 IP 地址、用户名、密码和端口（截图中的敏感信息已打码，实际以你的控制台为准）。*

### 1.2 用 GMSSH 连接服务器

1. 打开 <https://www.gmssh.com/> 下载并安装 GMSSH。
2. 打开后点「立即添加」，按下面填写：
   - **机器名称**：随便填
   - **Host 地址**：填 1.1 里拿到的 IP
   - **端口**：默认 `22`，有变化就看控制台
   - **用户名**：控制台里的用户名，一般是 `root`
   - **验证方式**：选「密码」，填写控制台里的密码
3. 点「添加」。添加好后进入这台服务器的卡片，点击终端图标「进入终端模式」。
4. 看到类似 `root@xxx:~#` 的命令行提示符，就可以执行下一步了。

**图示：**

![GMSSH 首页，点击立即添加](docs/images/06-gmssh-home.png)

*图 6：打开 GMSSH，点「立即添加」。*

![GMSSH 添加机器，填写 Host 地址、端口、用户名和密码](docs/images/07-gmssh-add.png)

*图 7：名称随便填；Host 地址填 IP；端口默认 22（有变化看控制台）；用户名一般是 root；选「密码」并填控制台里的密码。*

![GMSSH 服务器卡片上的终端图标入口](docs/images/08-gmssh-terminal-button.png)

*图 8：添加好后点服务器卡片上的终端图标，进入终端模式。*

![GMSSH 进入终端模式后的界面](docs/images/09-gmssh-terminal.png)

*图 9：终端模式界面（示例中的 IP 和服务器名已隐藏）。在这里粘贴下一步的部署命令。*

### 1.3 执行一键部署脚本

在 GMSSH 的终端里粘贴下面整行命令并回车：

```bash
curl -fsSL https://github.com/yaori001/chatgpt-subscription-guide/raw/main/install.sh | sudo bash
```

等待脚本自动安装并自检。最后看到 `SOCKS5 代理部署成功`，把 **FlClash 订阅链接** 下面那一整行复制下来：

```text
http://你的服务器公网IP:8787/sub/一串随机字符.yaml
```

如果手机打不开订阅链接，先到云厂商控制台的安全组／防火墙，确认已放行入站 **TCP 8787**（订阅链接）和 **TCP 1080**（代理端口）。Ubuntu 的 UFW 如果已启用，脚本会自动加规则。

### 1.4 把订阅导入 FlClash

在手机打开 [FlClash](https://github.com/concord-net/FlClash/releases/) → 配置／订阅 → 添加配置 → 从链接导入 → 粘贴刚才的订阅链接 → 导入。选中新配置并启动，节点分组选择 `PROXY`，节点是 `美国 SOCKS5`。

开启后可以用手机浏览器打开 <https://ifconfig.me/>，出口 IP 应该显示为你刚买的 VPS 公网 IP。连接正常后，再继续下面的订阅步骤。

> 完整的脚本说明、重置密码和排错方法放在文末[附录](#附录一键脚本说明)。

---

## 2. 办一张 Mastercard／VISA 卡

- 需要一张卡面带有 **Mastercard（万事达）** 或 **VISA** 标识的信用卡／借记卡。只有银联标识的卡绑不上 Google Play，不用拿它反复试。
- 不要求是哪一家银行。我自己用中行、招行、工行的 VISA 卡都绑成功过；截图里两张工行卡长得一样，但只有带 VISA 标识的那张能用。这是个人经验，能不能通过还要看发卡行和 Google 的风控。
- 手上有符合要求的卡就直接用，没有再去办。建议同时确认卡片已开通境外线上支付。

**▶ 本节视频：办卡（30 秒，无声）**

https://github.com/user-attachments/assets/ab070d7b-b803-4a85-87f9-08b74bb55883

## 3. 打开手机的 Google 基础服务

打开手机「设置」，搜索「谷歌」或「Google」。不同品牌的位置不一样，搜一下最快。找到 **Google 移动服务**（有的手机叫「谷歌基础服务」）并打开开关。

不打开这个开关，Google Play 可能都打不开，别先怀疑是自己哪里操作错了。

**▶ 本节视频：打开 Google 基础服务（23 秒，无声）**

https://github.com/user-attachments/assets/efc4e1ab-789a-425b-ac48-91cfc10c759b

## 4. 注册 Google 账号

1. 用手机浏览器打开 <https://www.google.com/>，点右上角「登录」→「创建账号」→ 选「个人用途」。用手机浏览器操作，一般会直接进入手机验证码流程；用电脑或者在 Google Play 里注册，有时会要求扫码发短信。
2. 按页面填写名字、生日、性别。生日按真实的填，账号必须成年；填得太小会被当成未成年人账号，很多功能用不了。
3. 选一个邮箱名，用 Google 推荐的或者自己起一个都可以。
4. 设置密码并记好，别过两天自己忘了。
5. 按页面提示完成手机号验证。我录教程时用 +86 的国内手机号能收到验证码；你的号码能否使用，以页面实时提示为准。尽量用自己的号码。
6. 从手机自带的应用商店搜索并安装 Google Play，然后用刚才注册的 Google 账号登录。

从头到尾用同一个 Google 账号：Google Play 登录它，ChatGPT 也用它登录。

> Google Play 的商店地区很关键。如果搜不到 ChatGPT，通常是你当前账号的地区不支持，具体以 App 显示和官方说明为准。

**▶ 本节视频：注册 Google 账号（1 分 18 秒，无声）**

https://github.com/user-attachments/assets/0ab93852-b294-498a-8a4d-044cd23bd376

## 5. 在 Google Play 绑定卡片

1. 打开 Google Play，点右上角头像 →「付款和订阅」→「支付方式」。
2. 点「添加信用卡或借记卡」，填写卡号、有效期和卡背面的三位数安全码（CVV）。
3. 按页面填写账单地址，点「保存卡」。
4. 返回「支付方式」看一眼，卡已经出现在列表里就是绑好了。

> **账单地址提醒**：需要使用美国免税州账单地址，没有的可以使用免税州地址生成器https://addressgen.top/zh/us-tax-free-address-generator#tax-free-generator。

如果这里一直加不上，可以回到「付款和订阅」点最下面的「更多支付设置」，跳转到网页后按页面提示再添加一次。

**注意**：CVV 安全码不要给任何人看，截图问人时记得挡上；卡号、有效期、账单地址也不要发到群里或评论区。

**▶ 本节视频：在 Google Play 绑定卡片（39 秒，无声）**

https://github.com/user-attachments/assets/9756a525-58d8-4d2b-99f6-8fe1b5528388

## 6. 下载 ChatGPT 并订阅 Plus

1. 在 Google Play 搜索 `ChatGPT`。安装前看一眼开发者，必须是 **OpenAI**，仿冒应用很多。
2. 安装后打开，用第 4 步的那个 Google 账号登录。
3. 点上面的「获取 Plus」；有的人显示「升级」或「重新订阅 Plus」，都是一个意思。要是上面没有按钮，点左上角再点头像，在设置里也能找到升级入口。
4. 点页面底部的黑色按钮，会弹出 Google 的付款页。**先别急着点**，核对金额和付款卡。
   - 我录制时显示的是 **US$19.99／月，税另算**；你的价格可能不同，以付款页实时显示为准。
   - 确认卡是你刚绑定的那张，金额对不对；差得太多就停下来看清楚。
5. 都没问题再点「订阅」，等它显示成功。

**▶ 本节视频：下载 ChatGPT 并订阅 Plus（52 秒，无声）**

https://github.com/user-attachments/assets/43b8b735-20e6-4043-84b3-dd284794ed79

## 7. 取消自动续费，别白扣钱

ChatGPT 会员每个月自动扣费。只想用一个月的话，记得在 Google Play 里取消，最好提前三天：

1. 打开 Google Play → 点右上角头像 →「付款和订阅」→「订阅」。
2. 找到 ChatGPT → 点「取消订阅」并按提示确认。

**光把 App 删掉不会取消订阅，照样会扣钱。** 正常取消后，当月已经付费的会员权益还能继续用到这一期结束。在哪里买的就在哪里取消：在 Google Play 买的就回 Google Play 取消。

**▶ 本节视频：取消自动续费（23 秒，无声）**

https://github.com/user-attachments/assets/6f3a9ef0-36e0-43fb-9044-e419478c5fb5

## 8. 常见问题与安全提醒

- **Google Play 搜不到 ChatGPT**：先检查 Google Play 登录的是不是同一个账号、网络是否正常、账号地区是否支持。
- **卡绑不上**：确认卡面有 Mastercard／VISA 标识、已开通境外线上支付、账单地址真实准确。不要连续反复试，必要时问发卡行或 Google 客服。
- **付款被拒**：依次核对卡号／有效期／安全码／账单地址、余额是否够付税费和汇率差、银行是否开启境外线上支付、你和发卡行所在地区是否符合要求。别反复点，联系银行或官方客服。
- **账号安全**：密码、邮箱验证码、短信验证码、CVV 安全码不给任何人。不买代充、不共享账号，不要相信「绝对安全、绝不封号」的承诺。
- **评论区提问**：只发报错文字，不要发完整卡片截图、卡号、验证码。

## 联系与赞赏

扫码添加我的微信「忘忧」；如果教程对你有帮助，也欢迎扫码赞赏支持。

<p align="center">
  <img src="docs/images/10-wechat-contact.jpg" alt="扫码添加忘忧的微信" width="42%">
  <img src="docs/images/11-wechat-reward.jpg" alt="忘忧的微信赞赏码" width="42%">
</p>

*左：扫码添加微信「忘忧」 · 右：扫码赞赏支持*

---

## 附录：一键脚本说明

脚本源码在仓库的 [`install.sh`](install.sh)，只支持 **Ubuntu 24.04** 的 root 终端（带 systemd 的正常 VPS）。

### 它会做什么

- 安装 Ubuntu 软件源里的 `dante-server`，创建一个随机弱权限账号，只允许带账号密码的 **SOCKS5（TCP）** 连接，阻止通过代理访问内网和云厂商元数据地址。
- 生成带随机账号、密码的 FlClash 配置；节点名 `美国 SOCKS5`，代理组 `PROXY`，规则全部走代理。
- 在 **TCP 8787** 启动一个轻量订阅服务，用随机路径保护；其他路径一律返回 404，也不会列出目录。
- 两个服务都注册为 systemd 开机自启；UFW 已启用时自动放行 TCP 1080 和 TCP 8787。
- 自动测试订阅链接和真实代理出口，成功后打印订阅链接并保存到 `/root/socks5-proxy-info.txt`（仅 root 可读）。

### 常用命令

```bash
# 再次查看自己的订阅链接和代理账号、密码
sudo cat /root/socks5-proxy-info.txt

# 查看两个服务的运行状态
sudo systemctl status danted socks5-sub --no-pager

# 查看代理日志
sudo journalctl -u danted -n 50 --no-pager

# 重新生成密码和订阅链接（旧链接立即失效）
curl -fsSL https://github.com/yaori001/chatgpt-subscription-guide/raw/main/install.sh | sudo bash -s -- --reset
```

### 排错速查

- **终端执行脚本报错**：确认系统是 Ubuntu 24.04、使用 root 或 `sudo` 执行；把完整报错发出来（不要带出密码）。
- **订阅链接打不开**：先确认复制完整；再检查云厂商安全组是否放行入站 TCP 8787，代理端口 TCP 1080 是否放行；在终端运行 `sudo systemctl status danted socks5-sub --no-pager` 看两个服务是否都是 `active`。
- **FlClash 导入成功但上不了网**：检查安全组是否放行 TCP 1080；在 FlClash 中选 `PROXY` 分组和 `美国 SOCKS5` 节点。本脚本的 SOCKS5 只支持 TCP，UDP 未启用。

> 安全提示：这是传统的 SOCKS5 账号密码代理，链路没有额外加密，不要用来传输敏感信息或用于违法用途。订阅链接里含有代理密码，等同于账号，不要发到公开群、评论区或录进公开教程。脚本只适合自己使用，不要把它改成对所有人开放的无密码代理。

最后更新：2026-12-25
