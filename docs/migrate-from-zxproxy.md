# 从旧版 ZXProxy 迁移到 UniProxy

UniProxy 是全新整理后的独立项目，脚本本身不包含旧版 `zxproxy` 的兼容/迁移逻辑。如果你此前在路由器或 Linux 主机上安装了旧版 `zxproxy`，可按本文步骤**保留原有节点、订阅、路由规则与管理密码（`state.json`）**，并彻底清理旧版残留。

> 提前准备：从 [Releases](https://github.com/geekdex/uniproxy/releases) 下载对应架构的压缩包并解压（内含 `uniproxy`、`uniproxy.sh`、`devices/*.sh`），或自行交叉编译。

---

## 一、中兴问天 BE7200 Pro+（`sr7410`）

> 假设你已配置 `ssh sr7410` 免密/快捷登录，旧版位于 `/Plugin/zxproxy`，新版部署到建议目录 `/Plugin/uniproxy`。

### 1. 保留 `state.json` 并彻底卸载旧版 `zxproxy`

```bash
ssh sr7410 '
  mkdir -p /Plugin/uniproxy/devices
  [ -f /Plugin/zxproxy/state.json ] && cp -p /Plugin/zxproxy/state.json /Plugin/uniproxy/state.json
  [ -x /Plugin/zxproxy/zxproxy.sh ] && /Plugin/zxproxy/zxproxy.sh stop
  if [ -f /Plugin/dlspeed_rt/dlspeed_monitor.sh ]; then
    grep -v "zxproxy-autostart" /Plugin/dlspeed_rt/dlspeed_monitor.sh > /Plugin/dlspeed_rt/dlspeed_monitor.sh.tmp \
      && mv /Plugin/dlspeed_rt/dlspeed_monitor.sh.tmp /Plugin/dlspeed_rt/dlspeed_monitor.sh \
      && chmod +x /Plugin/dlspeed_rt/dlspeed_monitor.sh
  fi
  rm -rf /Plugin/zxproxy /var/zxproxy-wd.pid /var/zxproxy.stop /var/run/zxproxy-wd.pid /var/run/zxproxy.stop
'
```

> 说明：仅移除 `dlspeed_monitor.sh` 中含 `zxproxy-autostart` 的一行，不会影响同一文件里的 SSH 自启等其他逻辑。

### 2. 推送新版文件到路由器

在解压后的 Release 目录执行（如自行编译，将路径替换为 `target/aarch64-unknown-linux-musl/release/uniproxy` 与 `scripts/...`）：

```bash
ssh sr7410 'cat > /Plugin/uniproxy/uniproxy && chmod +x /Plugin/uniproxy/uniproxy' < uniproxy
ssh sr7410 'cat > /Plugin/uniproxy/uniproxy.sh && chmod +x /Plugin/uniproxy/uniproxy.sh' < uniproxy.sh
ssh sr7410 'cat > /Plugin/uniproxy/devices/sr7410.sh' < devices/sr7410.sh
```

### 3. 启动服务、开启开机自启并核验

```bash
ssh sr7410 '
  /Plugin/uniproxy/uniproxy.sh start
  /Plugin/uniproxy/uniproxy.sh autostart enable sr7410
  /Plugin/uniproxy/uniproxy.sh status
  /Plugin/uniproxy/uniproxy.sh autostart status sr7410
'
```

---

## 二、中兴 AX5400 Pro+（`sr6211`）

与 `sr7410` 流程一致，仅路径与自启钩子文件不同（旧版 `/status/zxproxy` → 新版 `/status/uniproxy`，钩子 `/owdptsplugin/bin/owdpts/start.sh`）：

```bash
# 1. 保留 state.json 并清理旧版 zxproxy
ssh sr6211 '
  mkdir -p /status/uniproxy/devices
  [ -f /status/zxproxy/state.json ] && cp -p /status/zxproxy/state.json /status/uniproxy/state.json
  [ -x /status/zxproxy/zxproxy.sh ] && /status/zxproxy/zxproxy.sh stop
  if [ -f /owdptsplugin/bin/owdpts/start.sh ]; then
    grep -v "zxproxy-autostart" /owdptsplugin/bin/owdpts/start.sh > /owdptsplugin/bin/owdpts/start.sh.tmp \
      && mv /owdptsplugin/bin/owdpts/start.sh.tmp /owdptsplugin/bin/owdpts/start.sh \
      && chmod +x /owdptsplugin/bin/owdpts/start.sh
  fi
  rm -rf /status/zxproxy /var/zxproxy-wd.pid /var/zxproxy.stop /var/run/zxproxy-wd.pid /var/run/zxproxy.stop
'

# 2. 推送新版文件（在解压目录执行）
ssh sr6211 'cat > /status/uniproxy/uniproxy && chmod +x /status/uniproxy/uniproxy' < uniproxy
ssh sr6211 'cat > /status/uniproxy/uniproxy.sh && chmod +x /status/uniproxy/uniproxy.sh' < uniproxy.sh
ssh sr6211 'cat > /status/uniproxy/devices/sr6211.sh' < devices/sr6211.sh

# 3. 启动并开启开机自启
ssh sr6211 '
  /status/uniproxy/uniproxy.sh start
  /status/uniproxy/uniproxy.sh autostart enable sr6211
  /status/uniproxy/uniproxy.sh status
  /status/uniproxy/uniproxy.sh autostart status sr6211
'
```

---

## 三、通用 Linux（`/opt/zxproxy` → `/opt/uniproxy`）

在解压后的 Release 目录中执行：

```bash
# 1. 保留 state.json 并清理旧版 zxproxy
sudo mkdir -p /opt/uniproxy/devices
[ -f /opt/zxproxy/state.json ] && sudo cp -p /opt/zxproxy/state.json /opt/uniproxy/state.json
[ -x /opt/zxproxy/zxproxy.sh ] && sudo /opt/zxproxy/zxproxy.sh stop
if [ -f /etc/rc.local ] && grep -q "zxproxy-autostart" /etc/rc.local; then
  sudo sh -c 'grep -v "zxproxy-autostart" /etc/rc.local > /etc/rc.local.tmp && mv /etc/rc.local.tmp /etc/rc.local && chmod +x /etc/rc.local'
fi
if command -v crontab >/dev/null 2>&1 && sudo crontab -l 2>/dev/null | grep -q "zxproxy-autostart"; then
  sudo sh -c 'crontab -l 2>/dev/null | grep -v "zxproxy-autostart" | crontab -'
fi
sudo rm -rf /opt/zxproxy /var/run/zxproxy-wd.pid /var/run/zxproxy.stop

# 2. 拷贝新版文件并启动
sudo cp uniproxy uniproxy.sh /opt/uniproxy/
sudo cp devices/generic_linux.sh /opt/uniproxy/devices/
sudo chmod +x /opt/uniproxy/uniproxy /opt/uniproxy/uniproxy.sh
sudo /opt/uniproxy/uniproxy.sh start
sudo /opt/uniproxy/uniproxy.sh autostart enable generic_linux
```

---

## 迁移后验证

1. 浏览器访问控制台（路由器为 `http://<路由器IP>:9090`，如 `http://192.168.1.1:9090` 或 `http://192.168.0.1:9090`；本机为 `http://127.0.0.1:9090`）。
2. 使用原有密码登录，确认节点、订阅与分流规则已完整保留。
3. 为保证安全，启动后透明代理默认关闭，确认节点正常后在控制台顶部手动开启透明代理即可。
