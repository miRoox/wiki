# 个人 Wiki 条目维护

本仓库使用 TiddlyWiki。条目源文件在 `tiddlers/`，本机正在运行的 Wiki 由 PM2 管理。直接编辑源文件后，要让运行中的实例读到新内容，再向用户报告完成。

## 新建与修改条目

1. 从仓库根目录运行 `git status --short`，记下已有改动。用 `rg` 搜索 `title:`、`aliases:` 和正文中的链接，定位目标条目及同主题条目。已有条目就地修改，保留用户尚未提交的内容。
2. 普通条目使用 UTF-8 的 `.tid` 文件。文件头每行一个 `字段: 值`，空一行后写正文。更新时保留 `created`、`creator`、`tmap.id`、别名及其他自定义字段。实质修改后更新 `modified`，作者字段沿用本 Wiki 的惯例。
3. 新条目参照同主题文件填写 `title`、`parent`、`tags`、`creator`、`modifier` 和 `type: text/vnd.tiddlywiki`。目前个人条目通常使用 `miRoox` 作为作者。创建时 `created` 和 `modified` 使用同一 UTC 时间戳，`tmap.id` 用独立的 UUID。PowerShell 可分别用 `[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')` 和 `[guid]::NewGuid().ToString()` 生成。“最近更新”按条目头的 `modified` 排序，文件系统的修改时间不参与排序。
4. 正文沿用相邻条目的 WikiText 写法，如 `!! 小节`、`''强调''`、`[[条目名]]`、`[[显示文字|目标条目]]`。数学公式使用 KaTeX 的 `$$…$$`。引用资料时可在“参考文献”中写 `[[文献标题|URL]]`。改名或合并条目时，同时检查指向旧标题的链接、`parent` 和 `tags`。

## 检查渲染

含公式、表格或复杂链接时，可从仓库根目录把目标条目单独渲染到临时目录。以下 PowerShell 示例中的标题换成本次条目名。插件目录的实际拼写是 `wikilabs-pugins`。

```powershell
$title = '布尔代数'
$env:TIDDLYWIKI_PLUGIN_PATH = (Resolve-Path 'wikilabs-pugins').Path
$previewDir = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
node node_modules/tiddlywiki/tiddlywiki.js . --output $previewDir --render "[[$title]]" 'preview.html' 'text/html'
Select-String -LiteralPath (Join-Path $previewDir 'preview.html') -Pattern 'katex-error|tc-error|tc-tiddlylink-missing' -List
```

确认生成了 HTML，并检查命中的公式错误或缺失链接。最后用 `git status --short` 和 `git diff --check` 复核改动范围，单独检查尚未跟踪的新文件。

## 让本地 Wiki 显示改动

TiddlyWiki 服务从内存读取条目。直接写入磁盘后，浏览器刷新仍可能看到旧正文，新建条目的接口也可能返回 404。

1. 本机实例名为 `wiki`。用 `pm2 describe wiki` 核对工作目录为当前仓库。完成一批文件修改后，对正在运行的该实例执行一次 `pm2 restart wiki`。
2. 等服务重新响应后，逐篇读取条目，与磁盘文件核对 `modified` 和正文，再检查最近更新列表。下面的只读请求适用于本机默认端口 `7777`；若该实例配置了 `WIKIPORT`，使用实际端口。

```powershell
$base = 'http://127.0.0.1:7777'
$title = '布尔代数'
$entry = Invoke-RestMethod "$base/recipes/default/tiddlers/$([uri]::EscapeDataString($title))"
$entry | Select-Object title, modified, text
$recent = Invoke-RestMethod "$base/recipes/default/tiddlers.json"
$recent | Where-Object { $_.title -notlike '$:*' -and $_.modified } |
    Sort-Object modified -Descending | Select-Object -First 10 title, modified
```

3. 服务端核对通过后，已打开的页面刷新即可看到本次更新。若在离线检出或其他机器上工作，交付时说明实际验证的是源文件、渲染结果还是运行中的实例。

## Git 同步与发布

本地重载即可让本机 Wiki 显示未提交的条目。`scripts/daily-update.sh` 用于仓库同步，会拉取更新、暂存整个 `tiddlers/` 并可能提交和推送。需要发布时按任务范围核对暂存内容；推送到 `master` 后，GitHub Actions 按 `.github/workflows/cdi.yml` 构建并部署公开站点。
