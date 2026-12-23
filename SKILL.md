---
name: disk-cleanup
description: macOS 磁盘清理/瘦身，安全第一。扫描磁盘占用，自动删除绿名单纯缓存（可自动重建：Homebrew/npm/go/gradle/Xcode/模拟器缓存等），黄名单大文件只报告等用户确认，红名单用户数据绝不碰。当用户说"磁盘满了"、"磁盘空间不足"、"清理磁盘"、"磁盘瘦身"、"腾点空间"、"清一下缓存"、"存储空间不够"、"disk full"、"free up space"、"看看什么占空间"、"C盘/硬盘爆了"时触发；哪怕用户只是抱怨电脑提示存储空间不足、装不下新东西、下载失败提示空间不够，也应触发本 skill。
---

# macOS 磁盘清理/瘦身

安全第一的磁盘瘦身流程：**扫描 → 绿名单直接删 → 黄名单报告等确认 → 红名单绝不碰**。

核心哲学：只删"删了之后系统/工具能自动重建"的东西。判断一个目录能不能删，问自己一个问题：*删掉它之后，下次用到时会自动重新生成/下载吗？会 → 绿；要手动重下且很大 → 黄；不可再生（用户数据）→ 红。* 拿不准的一律降级到黄。

## 工作流程

### 第 1 步：扫描

```bash
bash scripts/scan.sh
```

输出磁盘总览 + 各大目录占用 + 已知大户排查（模拟器运行时、NDK、node_modules、AVD 等）。扫描结果里遇到脚本没覆盖的大目录（>1G），用 `du -sh` 继续往下钻一两层，搞清楚是什么再归类。

### 第 2 步：绿名单清理（先 dry-run 再执行）

```bash
# 先看会删什么、能省多少（不删任何东西）
bash scripts/clean_safe.sh

# 确认列表没问题后真正执行
bash scripts/clean_safe.sh --yes
```

脚本只删写死的已知安全路径，绝不通配用户目录。执行后报告实际释放量（df 前后对比）。

### 第 3 步：Chrome Service Worker 缓存（单独流程）

Chrome 的 `Default/Service Worker` 目录经常是隐藏大户（网页应用缓存的生成素材，可达 10G+），删除安全（网站自动重新拉取，不影响登录态），但**必须先退出 Chrome** 再删，否则可能损坏 profile：

```bash
osascript -e 'quit app "Google Chrome"'
# 轮询等待进程真正退出（pgrep -x "Google Chrome"），退出后：
rm -rf ~/Library/Application\ Support/Google/Chrome/Default/"Service Worker"
open -a "Google Chrome"
```

只删 `Service Worker` 这一个目录。同目录下的 Cookies、Local Storage、IndexedDB、History、Login Data 都是登录态和用户数据，属红名单。

### 第 4 步：黄名单报告

把扫描发现的黄名单项整理成清单报告给用户：每项给出路径、大小、删除后果（要重下多大/多久）、以及删除命令。**一律不动手，等用户点名**。用户确认某项后才执行对应命令。

### 第 5 步：收尾

- `df -h /System/Volumes/Data` 报告最终释放量。
- 报告格式：一张"已删除"表（项目+大小）、一段"刻意保留"说明、一张"待你拍板"清单（按可释放空间从大到小排）。

## 绿名单（可直接删，自动重建）

包工具缓存：
- Homebrew：`brew cleanup -s --prune=all` + `~/Library/Caches/Homebrew/*`
- npm：`~/.npm/_cacache`、`~/.npm/_npx`
- Go：`go clean -cache` + `~/Library/Caches/go-build/*`
- Gradle：`~/.gradle/caches`（下次构建重新下依赖）
- pip：`~/Library/Caches/pip`
- pnpm：`pnpm store prune`（只清无引用包，比直接删目录安全）

开发工具缓存：
- Xcode：`~/Library/Developer/Xcode/DerivedData/*`、`DocumentationCache/*`
- 模拟器：`xcrun simctl delete unavailable`（只删失效设备）
- Cocos：`~/.Cocos/cache-store/*`
- Android AVD 快照：`~/.android/avd/*/snapshots/*`（下次冷启动一次即可）
- node-gyp：`~/Library/Caches/node-gyp`

应用缓存（`~/Library/Caches/` 下的应用子目录都可删，见脚本内清单）：Adobe、Google、LarkShell、unityhub-updater、electron、com.unity3d.UnityEditor、Unity、com.tencent.imamac 等。

杂项：飞书旧升级包（`LarkShell/update/update.noindex`、`update_downloading`）、超过 100M 的应用日志目录（如 ToDesk）、废纸篓、挂载着没弹出的安装镜像（`hdiutil detach`）。

## 本机例外（绿名单里也不删——本机工作流依赖）

- `~/.cache/whisper` — 本地离线 Whisper 语音转写模型缓存
- `~/Library/Caches/ms-playwright*`、`~/.cache/puppeteer`、`pyppeteer` — 爬虫/自动化工作流的浏览器
- `~/.codex/`（sessions、logs、runtimes）— 本地 AI 编程工具会话日志与运行缓存
- `~/.nuget`、`~/.pub-cache` — 在用项目的包缓存，删了要全量重拉

## 黄名单（只报告，等用户确认）

- **iOS 模拟器运行时**（`xcrun simctl runtime list`）：每个 8G+。建议只留最新，删旧的：`xcrun simctl runtime delete <build号>`。重下成本高（每个约 8G），必须确认。
- **Android NDK 多版本**（`~/Library/Android/sdk/ndk/`）：每个约 3G。r16 这类古董可提示删除；近期版本要确认项目没锁定它。
- **Android 系统镜像/AVD**（`sdk/system-images`、`~/.android/avd`）：不做安卓开发才删。
- **不活跃项目的 node_modules**：报告清单，删了 `npm i` 就能恢复，但要用户确认哪些项目不活跃。
- **Docker**：`docker system df` 报告后，用户确认再 `docker system prune`。
- **Downloads 里的安装包**（.dmg/.pkg/大 zip）：装完即弃，但属用户文件，列出来等确认。
- **旧版本 Xcode/Unity 编辑器**：确认后再删。
- **疑似重复的项目目录**（如 `~/Documents/projects` vs `~/projects` 同名项目）：只报告差异，绝不代替用户判断哪份是旧的。

## 红名单（绝不删，最多指路）

- 聊天数据：微信/QQ 的 `~/Library/Containers/com.tencent.*`，飞书 `LarkShell/aha/`。想瘦身 → 指导用户走应用内"设置 → 存储空间"清理，绝不手动删文件。
- 浏览器登录态与记录：Cookies、Local Storage、IndexedDB、History、Login Data、书签。
- `~/Documents`、`~/Desktop`、`~/Pictures`、`~/Movies`、`~/projects` 等一切用户文件与源码（含 `.git`）。
- 凭证与配置：`~/.ssh`、Keychains、各类 dotfile 配置。
- Claude 桌面端 `vm_bundles`、`claude-code-*`（agent 运行环境）。
- Mail、照片图库、iCloud 相关目录。
- 系统目录：`/System`、`/private/var`（除非走官方工具）。绝不 `sudo rm` 系统路径；模拟器运行时必须用 `xcrun simctl runtime delete`，不许直接 rm `/Library/Developer/CoreSimulator`。

## 安全铁律

1. 删除前先 `du -sh` 记下大小，删除后 df 对比，数字要能对上账。
2. 只 rm 明确写出的完整路径；禁止 `rm -rf $VAR/*` 这种变量拼接通配（变量为空就是灾难）。脚本里所有路径写死。
3. 动应用数据前先确认应用没在运行（`pgrep`），必要时优雅退出（osascript quit），清完再拉起。
4. 拿不准的目录：往下钻两层看内容 + 搜一下是什么，仍不确定 → 归黄名单报告。
5. 用户说"都删了吧"也不等于可以碰红名单——红名单永远只指路不动手。
