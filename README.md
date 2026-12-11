# 奶蛙 QQ AI 机器人（0 元本地部署模板）

基于 **LangBot** + **本地 Ollama（`qwen3:8b`）** + **QQ 官方机器人（WebSocket 长连接）** + **TavilySearch（可选免费联网）** 搭建的群聊 AI 机器人“奶蛙”。

- **0 元运行**：LangBot 开源免费（Apache 2.0），Ollama 本地免费推理，QQ 官方机器人 WebSocket 模式免公网服务器与域名，Tavily 每月免费 1000 次搜索。
- **CLI 自动化配置**：附带 `lbctl` 一键脚本，填好自己的密钥即可复刻。
- **群聊安全加固**：默认关闭宿主机命令沙箱（`box-enabled: false`），防范群聊提示词注入；已调优 `qwen3:8b` 上下文（8192）与防复读参数。

## 目录结构

```text
naiwa-qq-bot/
├── README.md
├── .gitignore
├── prompts/
│   └── naiwa.md                      # 奶蛙完整角色设定
├── templates/
│   ├── provider.ollama.json          # 本地 Ollama 供应商模板
│   ├── model.qwen3.json              # qwen3:8b 模型参数模板
│   └── bot.qqofficial.example.json   # QQ 官方机器人（WebSocket）模板
└── scripts/
    └── apply.ps1                     # Windows PowerShell 一键导入脚本（基于 lbctl）
```

## 快速部署（Windows）

### 1. 安装 LangBot 与 `lbctl` CLI
```powershell
$env:LANGBOT_DRIVER = "native"
$env:LANGBOT_PORT = "5300"
$env:LANGBOT_YES = "1"
irm https://langbot.app/install.ps1 | iex
```

### 2. 安装 Ollama 并拉取 `qwen3:8b`
从 https://ollama.com/download 安装 Ollama（建议 8 GB 显存及以上 GPU），然后拉取模型：
```powershell
ollama pull qwen3:8b
```

### 3. 创建 QQ 官方机器人
在浏览器打开 https://q.qq.com/setup 创建 QQ 官方机器人，获取 **`AppID`** 和 **`AppSecret`**。

（可选）如需联网搜索，到 https://app.tavily.com 免费获取一个 `tvly-...` API Key（每月免费 1000 次）。

### 4. 一键导入“奶蛙”配置
通过环境变量传入你的凭据（**切勿写入代码或提交到 GitHub**）：
```powershell
$env:QQ_APPID = "你的QQ机器人AppID"
$env:QQ_APPSECRET = "你的QQ机器人AppSecret"
# 可选：启用 Tavily 联网搜索
$env:TAVILY_API_KEY = "你的Tavily_API_Key"

.\scripts\apply.ps1
```

完成后即可在 QQ 里私聊或在群里 `@` 机器人测试“奶蛙”回复！

## 常用 `lbctl` 管理命令

```powershell
lbctl status           # 查看运行状态
lbctl logs --tail 50   # 查看最近日志
lbctl start            # 启动本机 LangBot
lbctl stop             # 停止本机 LangBot
lbctl restart          # 重启本机 LangBot
lbctl upgrade --yes    # 升级 LangBot
lbctl update           # 升级 lbctl CLI
```

WebUI 控制台默认地址：http://127.0.0.1:5300

## 开源与致谢

- [LangBot](https://github.com/langbot-app/LangBot)
- [LangBot CLI (`lbctl`)](https://github.com/langbot-app/langbot-cli)
- [Ollama](https://ollama.com)
