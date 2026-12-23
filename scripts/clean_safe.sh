#!/bin/bash
# disk-cleanup: 绿名单安全清理
# 默认 dry-run（只列出会删什么、能省多少）；加 --yes 才真正删除。
# 安全设计：
#   - 所有目标路径写死在下方数组，不接受外部输入拼路径
#   - 每个目标先测大小再删，最后 df 对账
#   - 本机例外（whisper/playwright/puppeteer/codex/nuget/pub-cache）不在名单里
#   - Chrome Service Worker 不在本脚本（需先退 Chrome，走 SKILL.md 第 3 步）
set -u

DRYRUN=1
[ "${1:-}" = "--yes" ] && DRYRUN=0

H="$HOME"
# 绿名单：删了会自动重建的纯缓存（一行一个完整路径，禁止变量拼接通配）
TARGETS=(
  "$H/Library/Caches/Homebrew"
  "$H/.npm/_cacache"
  "$H/.npm/_npx"
  "$H/Library/Caches/go-build"
  "$H/.gradle/caches"
  "$H/Library/Caches/pip"
  "$H/Library/Developer/Xcode/DerivedData"
  "$H/Library/Developer/Xcode/DocumentationCache"
  "$H/.Cocos/cache-store"
  "$H/Library/Caches/node-gyp"
  "$H/Library/Caches/electron"
  "$H/Library/Caches/unityhub-updater"
  "$H/Library/Caches/Adobe"
  "$H/Library/Caches/Google"
  "$H/Library/Caches/LarkShell"
  "$H/Library/Caches/com.unity3d.UnityEditor"
  "$H/Library/Caches/Unity"
  "$H/Library/Caches/com.tencent.imamac"
  "$H/Library/Application Support/LarkShell/update/update.noindex"
  "$H/Library/Application Support/LarkShell/update/update_downloading"
  "$H/Library/Logs/ToDesk"
  "$H/.Trash"
)

human() { # KB -> 可读
  awk -v k="$1" 'BEGIN{ s="KMGT"; i=1; v=k; while (v>=1024 && i<4) { v/=1024; i++ } printf "%.1f%s", v, substr(s,i,1) }'
}

df_avail_kb() { df -k /System/Volumes/Data | tail -1 | awk '{print $4}'; }

echo "模式: $([ $DRYRUN -eq 1 ] && echo 'DRY-RUN（只看不删，--yes 执行）' || echo '执行删除')"
BEFORE=$(df_avail_kb)
TOTAL_KB=0

for t in "${TARGETS[@]}"; do
  [ -e "$t" ] || continue
  kb=$(du -sk "$t" 2>/dev/null | awk '{print $1}')
  [ "${kb:-0}" -lt 1024 ] && continue   # <1M 的不折腾
  printf '%8s  %s\n' "$(human "$kb")" "$t"
  TOTAL_KB=$((TOTAL_KB + kb))
  if [ $DRYRUN -eq 0 ]; then
    # 删内容保留目录本身，避免应用因目录缺失报错
    find "$t" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
  fi
done

# 快照类：目录本身要保留，只清 snapshots 内容
for snap in "$H"/.android/avd/*/snapshots; do
  [ -d "$snap" ] || continue
  kb=$(du -sk "$snap" 2>/dev/null | awk '{print $1}')
  [ "${kb:-0}" -lt 1024 ] && continue
  printf '%8s  %s\n' "$(human "$kb")" "$snap"
  TOTAL_KB=$((TOTAL_KB + kb))
  [ $DRYRUN -eq 0 ] && find "$snap" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
done

if [ $DRYRUN -eq 0 ]; then
  # 包管理器自带的安全清理（幂等）
  command -v brew  >/dev/null 2>&1 && brew cleanup -s --prune=all >/dev/null 2>&1
  command -v go    >/dev/null 2>&1 && go clean -cache 2>/dev/null
  command -v pnpm  >/dev/null 2>&1 && pnpm store prune >/dev/null 2>&1
  # 失效的模拟器设备
  command -v xcrun >/dev/null 2>&1 && xcrun simctl delete unavailable >/dev/null 2>&1
  sleep 3
  AFTER=$(df_avail_kb)
  echo "----------------------------------------"
  echo "实际释放: $(human $((AFTER - BEFORE)))  (df 对账: $(human "$BEFORE") -> $(human "$AFTER") 可用)"
else
  echo "----------------------------------------"
  echo "预计可释放: $(human "$TOTAL_KB")"
fi
