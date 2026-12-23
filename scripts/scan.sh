#!/bin/bash
# disk-cleanup: 磁盘占用扫描（只读，不删任何东西）
set -u

section() { printf '\n=== %s ===\n' "$1"; }

section "磁盘总览"
df -h /System/Volumes/Data | tail -1 | awk '{print "数据卷: 总 "$2"  已用 "$3"  可用 "$4"  ("$5")"}'
# 挂着没弹出的 DMG 也占着挂载点
hdiutil info 2>/dev/null | grep '^/dev/' | grep '/Volumes/' | awk '{print "挂载镜像: "$3}' || true

section "家目录大头 (>500M)"
du -sh "$HOME"/Library "$HOME"/project "$HOME"/Downloads "$HOME"/Documents \
      "$HOME"/Desktop "$HOME"/Movies "$HOME"/Music "$HOME"/Pictures 2>/dev/null | sort -rh

section "~/Library 内部 Top15"
du -sh "$HOME"/Library/* 2>/dev/null | sort -rh | head -15

section "~/Library/Caches Top15"
du -sh "$HOME"/Library/Caches/* 2>/dev/null | sort -rh | head -15

section "Application Support Top15"
du -sh "$HOME"/Library/"Application Support"/* 2>/dev/null | sort -rh | head -15

section "隐藏目录 Top15"
du -sh "$HOME"/.[!.]* 2>/dev/null | sort -rh | head -15

section "iOS 模拟器运行时（黄名单：只留最新）"
xcrun simctl runtime list 2>/dev/null || echo "(无 Xcode 模拟器)"

section "Android NDK / 系统镜像（黄名单）"
if [ -d "$HOME/Library/Android/sdk/ndk" ]; then
  du -sh "$HOME"/Library/Android/sdk/ndk/* 2>/dev/null
  du -sh "$HOME"/Library/Android/sdk/system-images 2>/dev/null
else
  echo "(无 Android SDK)"
fi

section "AVD 快照（绿名单）"
du -sh "$HOME"/.android/avd/*/snapshots 2>/dev/null || echo "(无)"

section "Xcode DerivedData / 文档缓存（绿名单）"
du -sh "$HOME"/Library/Developer/Xcode/DerivedData "$HOME"/Library/Developer/Xcode/DocumentationCache 2>/dev/null || echo "(无)"

section "Chrome Service Worker 缓存（需先退 Chrome 再删）"
du -sh "$HOME"/Library/"Application Support"/Google/Chrome/Default/"Service Worker" 2>/dev/null || echo "(无)"

section "项目 node_modules Top10（黄名单）"
find "$HOME"/project "$HOME"/Documents/project -maxdepth 3 -type d -name node_modules -prune -print0 2>/dev/null \
  | xargs -0 du -sh 2>/dev/null | sort -rh | head -10

section "Downloads 里的安装包（黄名单）"
find "$HOME"/Downloads -maxdepth 1 \( -name '*.dmg' -o -name '*.pkg' \) -exec du -sh {} + 2>/dev/null | sort -rh | head -10

section "废纸篓（绿名单）"
du -sh "$HOME"/.Trash 2>/dev/null

echo
echo "扫描完成。绿名单清理: clean_safe.sh（默认 dry-run，--yes 执行）"
