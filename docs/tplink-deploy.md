# UniProxy TPLink 部署文档

适用包：`uniproxy-tplink-aarch64.tar.gz`

安装目录：`/Plugin/uniproxy`

LAN 接口：`br-lan`

---

## 1. 初次部署

### 1.1 前置检查

在电脑上确认能 SSH 登录路由器：

```bash
ssh -p 22 root@192.168.120.1
```

在路由器上检查空间和依赖：

```bash
ssh -p 22 root@192.168.120.1 '
  df -h /;
  command -v iptables ip6tables tar gzip sha256sum pidof killall'
```

确认：

- overlay 至少还有 5MB 空闲；
- `/Plugin` 可写；
- 当前没有旧版 `zxproxy` 或 `uniproxy` 在运行。

### 1.2 上传安装包

路由器没有 SFTP，使用 `ssh 'cat > 文件'` 上传。不要用 Windows PowerShell 的 `<` 重定向。

```bash
ssh -T -p 22 root@192.168.120.1 'mkdir -p /Plugin/uniproxy'

ssh -T -p 22 root@192.168.120.1 \
  'cat > /tmp/uniproxy-tplink-aarch64.tar.gz' \
  < uniproxy-tplink-aarch64.tar.gz
```

### 1.3 解压与校验

```bash
ssh -p 22 root@192.168.120.1 '
  cd /Plugin/uniproxy &&
  busybox tar -xzf /tmp/uniproxy-tplink-aarch64.tar.gz &&
  rm -f /tmp/uniproxy-tplink-aarch64.tar.gz &&
  chmod +x uniproxy uniproxy.sh devices/*.sh &&
  for f in uniproxy.sh devices/*.sh; do
    [ "$(awk "/\r/{c++} END{print c+0}" "$f")" = "0" ] || { echo "CRLF: $f"; exit 1; }
  done &&
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c SHA256SUMS;
  else
    md5sum -c MD5SUMS;
  fi &&
  ls -l'
```

> 路由器上 `tar` 不一定在 PATH，使用 `busybox tar`。如果 CRLF 检查失败，用 `tr -d '\r'` 转换 `uniproxy.sh` 和 `devices/*.sh` 后重试。

预期文件：

```text
MD5SUMS
SHA256SUMS
devices/openwrt.sh
devices/tplink.sh
uniproxy
uniproxy.sh
```

### 1.4 启动与自启

```bash
ssh -p 22 root@192.168.120.1 '
  /Plugin/uniproxy/uniproxy.sh start &&
  /Plugin/uniproxy/uniproxy.sh autostart enable tplink &&
  /Plugin/uniproxy/uniproxy.sh status &&
  /Plugin/uniproxy/uniproxy.sh autostart status tplink'
```

预期：

```text
uniproxy started (self-healing enabled, zero disk log)
uniproxy autostart enabled via /etc/init.d/uniproxy
watchdog: running (pid xxxx)
uniproxy: running (pid xxxx)
tproxy: disabled
autostart: enabled (/etc/init.d/uniproxy)
```

`tplink` 设备脚本会：

- 生成 `/etc/init.d/uniproxy`；
- 创建 `/etc/rc.d/S99uniproxy`；
- 启动前等待 `br-lan` 拿到 IPv4 地址，再延迟 20 秒，避开 Wi-Fi/5G CAC 初始化窗口。

### 1.5 登录面板

浏览器打开：

```text
http://192.168.120.1:9090
```

默认账号：

```text
admin / admin
```

首次登录后立即修改后台密码。

登录后页头徽标会显示版本号，例如 `v1.0.0-1213.2329`；点击「版本信息」可查看完整构建时间。也可以在路由器上直接查看：

```sh
/Plugin/uniproxy/uniproxy --version
```

预期类似：

```text
uniproxy v1.0.0-1213.2329 (2026-12-13T23:29:06+08:00)
```

版本号规则：`v<BASE_VERSION>-<MMDD.HHMM>`，`BASE_VERSION` 来自仓库根目录的 `VERSION` 文件，时间戳由 `build-tplink.sh` 按 `Asia/Shanghai` 生成。每次重新构建都会变化，便于区分实装版本。

### 1.6 导入订阅

在面板“订阅”页面添加订阅地址并更新。订阅 URL 在列表中会脱敏显示，编辑框仍保留完整地址。

导入后可在“节点组合”编辑页展开“故障转移”：

- 同质节点选“最低延迟 + 滞回”，建议阈值 150ms、重试 1 次；
- 主备线路选“主备顺序”（仅静态组合，成员从上到下即优先级）；
- 流媒体、游戏、需要固定出口的场景选“手动固定 + 兜底”；
- 全部节点不可用时默认“失败关闭”，不要轻易改为“允许直连”。

还要确认“代理域名”或“代理 IP”的出口设置为 `group:<组合名>`，否则故障转移不会参与。

### 1.7 开启混合代理并验证

混合代理默认关闭，在面板顶部按需开启。开启后：

```text
HTTP 代理：192.168.120.1:2334
SOCKS5 代理：192.168.120.1:2334
```

Windows：

```powershell
curl.exe -x http://192.168.120.1:2334 https://www.gstatic.com/generate_204 -w "%{http_code}"
```

Linux：

```bash
curl -x http://192.168.120.1:2334 \
  -s -o /dev/null -w "%{http_code}\n" \
  https://www.gstatic.com/generate_204
```

有可用节点时应返回 `204`。

### 1.8 可选：开启透明代理

确认混合代理正常后，再在低峰期开启透明代理。

```bash
ssh -p 22 root@192.168.120.1 '
  iptables -t nat -S PREROUTING | grep UNIPROXY;
  iptables -S FORWARD | grep UNIPROXY_FWD;
  iptables -S INPUT | grep UNIPROXY_IN'
```

异常时立即执行：

```bash
ssh -p 22 root@192.168.120.1 '/Plugin/uniproxy/uniproxy.sh stop'
```

### 1.9 重启验证

重启由你手动执行。重启后检查：

```bash
ssh -p 22 root@192.168.120.1 '/Plugin/uniproxy/uniproxy.sh status'
```

预期 watchdog 和主进程自动启动，`tproxy: disabled`。

---

## 2. 从旧版 zxproxy 迁移

旧版安装在 `/Plugin/zxproxy`，新版安装到 `/Plugin/uniproxy`。迁移会保留 `state.json` 中的节点、订阅、分组和面板密码。

### 2.1 停止旧版并保留配置

```bash
ssh -p 22 root@192.168.120.1 '
  mkdir -p /Plugin/uniproxy
  [ -f /Plugin/zxproxy/state.json ] && cp -p /Plugin/zxproxy/state.json /Plugin/uniproxy/state.json
  [ -x /Plugin/zxproxy/zxproxy.sh ] && /Plugin/zxproxy/zxproxy.sh stop
  mkdir -p /tmp/zxproxy-backup
  [ -f /Plugin/zxproxy/state.json ] && cp -p /Plugin/zxproxy/state.json /tmp/zxproxy-backup/state.json
  ls -l /Plugin/uniproxy /tmp/zxproxy-backup'
```

`state.json` 包含节点、订阅和密码哈希，属于敏感文件，不要上传到公开位置。

### 2.2 安装新版

按第 1.2、1.3 节上传并解压 `uniproxy-tplink-aarch64.tar.gz` 到 `/Plugin/uniproxy`。

### 2.3 清理旧版文件并启动

```bash
ssh -p 22 root@192.168.120.1 '
  rm -f /etc/rc.d/S99zxproxy /etc/init.d/zxproxy
  rm -rf /Plugin/zxproxy
  /Plugin/uniproxy/uniproxy.sh start
  /Plugin/uniproxy/uniproxy.sh autostart enable tplink
  /Plugin/uniproxy/uniproxy.sh status'
```

如果旧版曾写入 `/etc/rc.local` 或 `dlspeed` 钩子，按旧版文档清理 `zxproxy-autostart` 行；新版使用 `/etc/init.d/uniproxy`，不再写这些钩子。

### 2.4 迁移后检查

- 面板可以登录，原密码仍有效；
- 节点、订阅、域名/IP 分组完整；
- 混合代理 2334 测试返回 `204`；
- 透明代理默认关闭；
- `iptables -t nat -S | grep ZXPROXY` 无输出。

---

## 3. 升级

升级只替换二进制、脚本和设备脚本，保留 `state.json`。

```bash
# 上传新包到 /tmp
ssh -T -p 22 root@192.168.120.1 \
  'cat > /tmp/uniproxy-tplink-aarch64.tar.gz' \
  < uniproxy-tplink-aarch64.tar.gz

ssh -p 22 root@192.168.120.1 '
  mkdir -p /tmp/uniproxy-new &&
  busybox tar -xzf /tmp/uniproxy-tplink-aarch64.tar.gz -C /tmp/uniproxy-new &&
  /Plugin/uniproxy/uniproxy.sh stop &&
  cp /tmp/uniproxy-new/uniproxy /Plugin/uniproxy/uniproxy.new &&
  chmod +x /Plugin/uniproxy/uniproxy.new &&
  mv /Plugin/uniproxy/uniproxy.new /Plugin/uniproxy/uniproxy &&
  cp /tmp/uniproxy-new/uniproxy.sh /Plugin/uniproxy/uniproxy.sh &&
  mkdir -p /Plugin/uniproxy/devices &&
  cp /tmp/uniproxy-new/devices/*.sh /Plugin/uniproxy/devices/ &&
  chmod +x /Plugin/uniproxy/uniproxy /Plugin/uniproxy/uniproxy.sh /Plugin/uniproxy/devices/*.sh &&
  /Plugin/uniproxy/uniproxy.sh start &&
  /Plugin/uniproxy/uniproxy.sh status'
```

升级后强制刷新浏览器，避免旧静态资源缓存。

---

## 4. 完整卸载

### 4.1 停止并清理自启

```bash
ssh -p 22 root@192.168.120.1 '
  [ -x /Plugin/uniproxy/uniproxy.sh ] && /Plugin/uniproxy/uniproxy.sh stop
  [ -x /Plugin/uniproxy/uniproxy.sh ] && /Plugin/uniproxy/uniproxy.sh autostart disable tplink
  rm -f /etc/init.d/uniproxy /etc/rc.d/S99uniproxy
  rm -rf /Plugin/uniproxy
  rm -f /var/run/uniproxy-wd.pid /var/run/uniproxy.pid /var/run/uniproxy.stop'
```

### 4.2 验证

```bash
ssh -p 22 root@192.168.120.1 '
  ps | grep uniproxy | grep -v grep || echo no_process;
  iptables -t nat -S | grep UNIPROXY || echo no_nat;
  iptables -S | grep UNIPROXY || echo no_filter;
  ls -ld /Plugin/uniproxy /etc/init.d/uniproxy /etc/rc.d/S99uniproxy 2>/dev/null || echo no_files'
```

预期：

```text
no_process
no_nat
no_filter
no_files
```

卸载后确认局域网 DNS 和上网正常。
