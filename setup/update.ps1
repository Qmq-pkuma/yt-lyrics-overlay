# YT Lyrics Overlay の更新係（常駐しない。タスクスケジューラから1日1回、1〜2秒だけ動く）
#  1. GitHub Releases の最新版の番号だけを見る（新しくなければ何もしないで終わる）
#  2. 新しい版の ZIP を一時フォルダへ落とし、SHA256SUMS.txt と照合する（壊れた・すり替わったものは使わない）
#  3. 展開して manifest.json の名前と版を確かめる
#  4. 今の ext を backup へ1世代残してから、ext の中身を新しい版に入れ替える（失敗したら backup から戻す）
# Chrome は ext フォルダを読み込んでいるので、フォルダの場所は変えない（拡張の ID と設定が変わらない）。
param(
  [string]$Root = (Join-Path $env:LOCALAPPDATA 'YT-Lyrics-Overlay'),
  [string]$Repo = 'Qmq-pkuma/yt-lyrics-overlay',
  [string]$ReleaseJson = '',   # 検査用: GitHub の応答の代わりに読む JSON ファイル（資産の URL はローカルのパスでもよい）
  [switch]$Force                # 同じ版でも入れ直す（初回セットアップ・壊れた時の直し）
)
$ErrorActionPreference = 'Stop'
$ExtName = 'YT Lyrics Overlay'
$Required = @('manifest.json', 'background.js', 'content.js', 'lrc-parser.js', 'popup.html', 'popup.js', 'options.html', 'options.js')
$Ext = Join-Path $Root 'ext'
$Backup = Join-Path $Root 'backup'
$LogFile = Join-Path $Root 'update-log.txt'
New-Item -ItemType Directory -Force -Path $Root | Out-Null

function Write-Log([string]$Text) {
  $line = '{0}  {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Text
  Write-Host $line
  try {
    $old = @()
    if (Test-Path $LogFile) { $old = @(Get-Content -LiteralPath $LogFile -Encoding UTF8 | Select-Object -Last 199) }
    Set-Content -LiteralPath $LogFile -Value ($old + $line) -Encoding UTF8
  } catch {}
}

function Get-ExtVersion([string]$Dir) {
  $m = Join-Path $Dir 'manifest.json'
  if (-not (Test-Path -LiteralPath $m)) { return $null }
  try { return (Get-Content -LiteralPath $m -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { return $null }
}

function Get-File([string]$Src, [string]$Dest) {
  if ($Src -match '^https?://') {
    Invoke-WebRequest -Uri $Src -OutFile $Dest -UseBasicParsing -TimeoutSec 120 -Headers @{ 'User-Agent' = 'yt-lyrics-overlay-updater' }
  } else {
    Copy-Item -LiteralPath $Src -Destination $Dest -Force
  }
}

# robocopy は 0〜7 が成功（8 以上が失敗）
function Copy-Mirror([string]$From, [string]$To) {
  New-Item -ItemType Directory -Force -Path $To | Out-Null
  & robocopy.exe $From $To /MIR /R:2 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "フォルダの入れ替えに失敗（robocopy $LASTEXITCODE）: $To" }
}

$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('ytl-update-' + [guid]::NewGuid().ToString('N'))
try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  if ($ReleaseJson) {
    $rel = Get-Content -LiteralPath $ReleaseJson -Raw -Encoding UTF8 | ConvertFrom-Json
  } else {
    $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -TimeoutSec 20 -Headers @{ 'User-Agent' = 'yt-lyrics-overlay-updater'; 'Accept' = 'application/vnd.github+json' }
  }
  $tag = [string]$rel.tag_name
  if ($tag -notmatch '^v?(\d+\.\d+\.\d+)$') { throw "最新版の番号が読めない: '$tag'" }
  $latest = [version]$Matches[1]
  $current = Get-ExtVersion $Ext
  $currentVer = if ($current) { [version]$current.version } else { $null }
  if (-not $Force -and $currentVer -and $currentVer -ge $latest) {
    Write-Log "最新です（入っている版 $currentVer ／ 公開中 $latest）"
    exit 0
  }

  $zipName = "yt-lyrics-overlay-v$latest.zip"
  $zipAsset = $rel.assets | Where-Object { $_.name -eq $zipName } | Select-Object -First 1
  $sumAsset = $rel.assets | Where-Object { $_.name -eq 'SHA256SUMS.txt' } | Select-Object -First 1
  if (-not $zipAsset -or -not $sumAsset) { throw "公開ファイルが揃っていない（$zipName / SHA256SUMS.txt）" }

  New-Item -ItemType Directory -Force -Path $tmp | Out-Null
  $zip = Join-Path $tmp $zipName
  $sums = Join-Path $tmp 'SHA256SUMS.txt'
  Get-File $zipAsset.browser_download_url $zip
  Get-File $sumAsset.browser_download_url $sums

  # 照合: SHA256SUMS.txt の「<64桁> <ファイル名>」の行と、落とした ZIP のハッシュが一致すること
  $want = $null
  foreach ($l in (Get-Content -LiteralPath $sums -Encoding UTF8)) {
    if ($l -match '^\s*([0-9a-fA-F]{64})\s+\*?(.+?)\s*$' -and $Matches[2] -eq $zipName) { $want = $Matches[1].ToLower() }
  }
  $got = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()
  if (-not $want) { throw "SHA256SUMS.txt に $zipName の行が無い" }
  if ($want -ne $got) { throw "ハッシュが一致しない（壊れた／別物の ZIP）。更新しない" }

  $new = Join-Path $tmp 'ext'
  Expand-Archive -LiteralPath $zip -DestinationPath $new -Force
  $nm = Get-ExtVersion $new
  if (-not $nm) { throw '新しい版に manifest.json が無い' }
  if ($nm.name -ne $ExtName) { throw "別の拡張の ZIP（name='$($nm.name)'）" }
  if ([version]$nm.version -ne $latest) { throw "版の番号が食い違う（タグ $latest ／ manifest $($nm.version)）" }
  foreach ($f in $Required) { if (-not (Test-Path -LiteralPath (Join-Path $new $f))) { throw "新しい版に $f が無い" } }

  if ($currentVer) { Copy-Mirror $Ext $Backup }
  try {
    Copy-Mirror $new $Ext
    $check = Get-ExtVersion $Ext
    if (-not $check -or [version]$check.version -ne $latest) { throw '入れ替え後の確認に失敗' }
  } catch {
    if ($currentVer) { Copy-Mirror $Backup $Ext; Write-Log "入れ替えに失敗したので $currentVer に戻しました: $($_.Exception.Message)" }
    throw
  }
  $from = if ($currentVer) { "$currentVer → " } else { '新規 ' }
  Write-Log "更新しました: $from$latest（Chrome を開き直すか、拡張機能のページで🔄を押すと新しい版になります）"
  exit 0
} catch {
  Write-Log "更新できませんでした（今の版のまま）: $($_.Exception.Message)"
  exit 1
} finally {
  if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
