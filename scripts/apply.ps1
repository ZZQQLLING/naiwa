<#
.SYNOPSIS
    使用 lbctl 一键配置「奶蛙」本地 QQ AI 机器人（LangBot + Ollama qwen3:8b + QQ 官方 WebSocket + 可选 TavilySearch）
.DESCRIPTION
    请先通过环境变量设置 QQ_APPID 和 QQ_APPSECRET（可选设置 TAVILY_API_KEY），然后运行本脚本。
#>

$ErrorActionPreference = "Stop"

$lb = Get-Command lbctl -ErrorAction SilentlyContinue
if (-not $lb) {
    $fallback = Join-Path $env:LOCALAPPDATA "Programs\lbctl\lbctl.exe"
    if (Test-Path $fallback) { $lb = $fallback } else { throw "未找到 lbctl，请先安装 LangBot CLI。" }
} else {
    $lb = $lb.Source
}

if ([string]::IsNullOrWhiteSpace($env:QQ_APPID) -or [string]::IsNullOrWhiteSpace($env:QQ_APPSECRET)) {
    throw "请先设置环境变量 `$env:QQ_APPID 和 `$env:QQ_APPSECRET"
}

$root = Split-Path -Parent $PSScriptRoot
$promptText = Get-Content -Raw -Path (Join-Path $root "prompts\naiwa.md") -Encoding UTF8
$utf8NoBom = New-Object System.Text.UTF8Encoding $false
$tmpDir = Join-Path $env:TEMP ("naiwa-setup-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null

try {
    Write-Host "==> 1/5 安装并启用 LocalAgent 运行器插件"
    & $lb plugin install marketplace langbot-team LocalAgent --confirm-permissions --wait | Out-Null

    Write-Host "==> 2/5 创建本地 Ollama 供应商与 qwen3:8b 模型"
    $provRes = & $lb provider create --file (Join-Path $root "templates\provider.ollama.json") -o json | ConvertFrom-Json
    $providerUuid = $provRes.data.uuid
    if (-not $providerUuid) { throw "创建 Ollama 供应商失败" }

    $modelObj = Get-Content -Raw -Path (Join-Path $root "templates\model.qwen3.json") -Encoding UTF8 | ConvertFrom-Json
    $modelObj.provider_uuid = $providerUuid
    $modelFile = Join-Path $tmpDir "model.json"
    [System.IO.File]::WriteAllText($modelFile, ($modelObj | ConvertTo-Json -Depth 10), $utf8NoBom)
    $modelRes = & $lb model create --type llm --file $modelFile -o json | ConvertFrom-Json
    $modelUuid = $modelRes.data.uuid
    if (-not $modelUuid) { throw "创建 qwen3:8b 模型失败" }

    Write-Host "==> 3/5 创建「奶蛙」聊天流水线"
    $pipelineObj = @{
        name = "QQ Ollama Chat"
        description = "奶蛙｜群聊常驻不明生物 (Local Ollama qwen3:8b)"
        extensions_preferences = @{
            enable_all_plugins = $false
            enable_all_mcp_servers = $false
            enable_all_skills = $false
        }
        config = @{
            ai = @{
                runner = @{
                    "expire-time" = 0
                    "group-context" = "member"
                    id = "plugin:langbot-team/LocalAgent/default"
                }
                runner_config = @{
                    "plugin:langbot-team/LocalAgent/default" = @{
                        "advanced-settings" = $false
                        "box-enabled" = $false
                        "context-history-fetch-limit" = 12
                        "date-grounding" = $true
                        "knowledge-bases" = @()
                        model = @{
                            fallbacks = @()
                            primary = $modelUuid
                            reasoning = @{}
                        }
                        prompt = @(
                            @{
                                role = "system"
                                content = $promptText
                            }
                        )
                        "remove-think" = $true
                        timeout = 300
                    }
                }
            }
        }
    }
    $pipelineFile = Join-Path $tmpDir "pipeline.json"
    [System.IO.File]::WriteAllText($pipelineFile, ($pipelineObj | ConvertTo-Json -Depth 10), $utf8NoBom)
    $pipeRes = & $lb pipeline apply --file $pipelineFile -o json | ConvertFrom-Json
    $pipelineUuid = $pipeRes.data.uuid
    if (-not $pipelineUuid) { throw "创建聊天流水线失败" }

    if (-not [string]::IsNullOrWhiteSpace($env:TAVILY_API_KEY)) {
        Write-Host "==> 4/5 安装并绑定 TavilySearch 联网搜索插件"
        & $lb plugin install marketplace langbot-team TavilySearch --confirm-permissions --wait | Out-Null
        $tavilyCfg = Join-Path $tmpDir "tavily.json"
        [System.IO.File]::WriteAllText($tavilyCfg, (@{ tavily_api_key = $env:TAVILY_API_KEY.Trim() } | ConvertTo-Json -Depth 5), $utf8NoBom)
        & $lb plugin config update langbot-team TavilySearch --file $tavilyCfg | Out-Null

        $extObj = @{
            pipeline_uuid = $pipelineUuid
            enable_all_plugins = $false
            enable_all_mcp_servers = $false
            enable_all_skills = $false
            bound_plugins = @(@{ author = "langbot-team"; name = "TavilySearch" })
            bound_mcp_servers = @()
            bound_skills = @()
        }
        $extFile = Join-Path $tmpDir "ext.json"
        [System.IO.File]::WriteAllText($extFile, ($extObj | ConvertTo-Json -Depth 10), $utf8NoBom)
        & $lb op call pipeline.extensions.update --file $extFile --yes | Out-Null
    } else {
        Write-Host "==> 4/5 未设置 TAVILY_API_KEY，跳过联网搜索插件安装"
    }

    Write-Host "==> 5/5 创建 QQ 官方机器人（WebSocket 模式）"
    $botObj = @{
        name = "QQ Official AI Bot"
        description = "Official QQ Bot (WebSocket) powered by local Ollama qwen3:8b"
        adapter = "qqofficial-omni"
        enable = $true
        use_pipeline_uuid = $pipelineUuid
        adapter_config = @{
            appid = $env:QQ_APPID.Trim()
            secret = $env:QQ_APPSECRET.Trim()
            token = ""
            "enable-webhook" = $false
            "enable-markdown-rendering" = $false
            "enable-stream-reply" = $false
        }
    }
    $botFile = Join-Path $tmpDir "bot.json"
    [System.IO.File]::WriteAllText($botFile, ($botObj | ConvertTo-Json -Depth 10), $utf8NoBom)
    & $lb bot create --file $botFile | Out-Null

    Write-Host ""
    Write-Host "全部配置完成！请前往 QQ 私聊或在群内 @ 机器人测试回复。" -ForegroundColor Green
} finally {
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $tmpDir
}
