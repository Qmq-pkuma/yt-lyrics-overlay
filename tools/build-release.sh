#!/usr/bin/env bash
# 配布物を作る: bash tools/build-release.sh <開発リポジトリ> <版 例 2.8.25> [出力フォルダ]
#   yt-lyrics-overlay-v<版>.zip … 開発リポジトリの版タグ v<版> から、拡張の実行ファイルだけ（git archive＝コミット済みの中身そのまま）
#   yt-lyrics-overlay-setup.zip … このリポジトリの setup/ の中身
#   SHA256SUMS.txt               … 上の2つのハッシュ（更新係が照合に使う）
set -euo pipefail
DEV="$1"; VER="$2"; OUT="${3:-$(cd "$(dirname "$0")/.." && pwd)/out/v$VER}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
FILES=(manifest.json background.js content.js lrc-parser.js options.html options.js popup.html popup.js icons/icon16.png icons/icon48.png icons/icon128.png)
mkdir -p "$OUT"; rm -f "$OUT"/*.zip "$OUT"/SHA256SUMS.txt
git -C "$DEV" rev-parse -q --verify "refs/tags/v$VER" >/dev/null || { echo "タグ v$VER が無い"; exit 1; }
TAGVER=$(git -C "$DEV" show "v$VER:manifest.json" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log(JSON.parse(s).version))')
[ "$TAGVER" = "$VER" ] || { echo "タグの manifest の版が $TAGVER（$VER ではない）"; exit 1; }
git -C "$DEV" archive --format=zip -o "$OUT/yt-lyrics-overlay-v$VER.zip" "v$VER" -- "${FILES[@]}"
( cd "$HERE/setup" && rm -f "$OUT/yt-lyrics-overlay-setup.zip" && /c/Windows/System32/tar.exe -a -c -f "$OUT/yt-lyrics-overlay-setup.zip" 初回セットアップ.bat アンインストール.bat setup.ps1 update.ps1 uninstall.ps1 )
( cd "$OUT" && sha256sum "yt-lyrics-overlay-v$VER.zip" yt-lyrics-overlay-setup.zip > SHA256SUMS.txt )
# 個人の情報・開発の記録が入っていないことを確かめる（入っていたら止める）
if unzip -p "$OUT/yt-lyrics-overlay-v$VER.zip" | grep -aEiq 'tykmk|AGfolder|gmail\.com|AIza[0-9A-Za-z_-]{20}'; then echo "個人の情報らしき文字が入っている。公開しない"; exit 1; fi
unzip -l "$OUT/yt-lyrics-overlay-v$VER.zip" | tail -n +4 | head -n -2
cat "$OUT/SHA256SUMS.txt"
echo "→ $OUT"
