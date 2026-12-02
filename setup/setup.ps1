# YT Lyrics Overlay 初回セットアップ（初回セットアップ.bat から呼ばれる）
#  1. 更新係（update.ps1）を %LOCALAPPDATA%\YT-Lyrics-Overlay\updater に置く
#  2. 最新版をダウンロードして %LOCALAPPDATA%\YT-Lyrics-Overlay\ext に置く（照合つき）
#  3. 1日1回の自動更新をタスクスケジューラに登録する（管理者の権限は不要・PCが切れていた日は次に起動した時）
#  4. ext フォルダの場所をクリップボードにコピーし、Chrome の拡張機能ページを開く
param(
  [string]$Root = (Join-Path $env:LOCALAPPDATA 'YT-Lyrics-Overlay'),
  [string]$ReleaseJson = '',   # 検査用（update.ps1 にそのまま渡す）
  [switch]$NoTask,             # 検査用: タスクを登録しない
  [switch]$NoBrowser           # 検査用: Chrome を開かない
)
$ErrorActionPreference = 'Stop'
$TaskName = 'YT Lyrics Overlay 自動更新'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Updater = Join-Path $Root 'updater'
$Ext = Join-Path $Root 'ext'

function Write-Step([string]$n, [string]$t) { Write-Host ''; Write-Host "【手順 $n/4】$t" -ForegroundColor Cyan }

try {
  Write-Step 1 '更新係を置いています'
  New-Item -ItemType Directory -Force -Path $Updater | Out-Null
  Copy-Item -LiteralPath (Join-Path $here 'update.ps1') -Destination (Join-Path $Updater 'update.ps1') -Force
  Copy-Item -LiteralPath (Join-Path $here 'uninstall.ps1') -Destination (Join-Path $Updater 'uninstall.ps1') -Force
  Write-Host "  → $Updater"

  Write-Step 2 '最新版をダウンロードしています（数秒）'
  $args2 = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Updater 'update.ps1'), '-Root', $Root, '-Force')
  if ($ReleaseJson) { $args2 += @('-ReleaseJson', $ReleaseJson) }
  & powershell.exe @args2
  if ($LASTEXITCODE -ne 0) { throw 'ダウンロードに失敗しました。ネットにつながっているか確かめて、もう一度 初回セットアップ.bat を開いてください。' }

  Write-Step 3 '自動更新を登録しています'
  if ($NoTask) {
    Write-Host '  （検査用: 登録しない）'
  } else {
    $ps = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $action = New-ScheduledTaskAction -Execute $ps -Argument ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}"' -f (Join-Path $Updater 'update.ps1'))
    $trigger = New-ScheduledTaskTrigger -Daily -At '12:00'
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings -Description 'YT Lyrics Overlay の新しい版を1日1回確かめる（常駐しない）' -Force | Out-Null
    Write-Host "  → タスク「$TaskName」：毎日12:00（その時間にPCが切れていたら次に起動した時）"
  }

  Write-Step 4 'Chrome に読み込む準備'
  Set-Clipboard -Value $Ext
  Write-Host "  拡張機能のフォルダ: $Ext"
  Write-Host '  ↑ この場所をクリップボードにコピーしました。' -ForegroundColor Green
  if (-not $NoBrowser) {
    $chrome = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe", "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe") |
      Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
    if ($chrome) { Start-Process -FilePath $chrome -ArgumentList 'chrome://extensions/' }
    else { Write-Host '  Chrome が見つかりませんでした。Chrome を開いて、アドレス欄に chrome://extensions を入れてください。' }
  }
  Write-Host ''
  Write-Host '── Chrome での操作（最初の1回だけ）──' -ForegroundColor Yellow
  Write-Host '  1. 拡張機能のページの右上「デベロッパー モード」をオンにする'
  Write-Host '  2. 左上「パッケージ化されていない拡張機能を読み込む」を押す'
  Write-Host '  3. 出てきた窓の上のアドレス欄に Ctrl+V で貼り付けて Enter →「フォルダーの選択」'
  Write-Host '  4. YouTube の音楽動画を開く（開いていたタブは F5 で読み直す）'
  Write-Host ''
  Write-Host '以後の更新は自動です。新しい版は、Chrome を開き直した時に入れ替わります。' -ForegroundColor Green
  exit 0
} catch {
  Write-Host ''
  Write-Host "セットアップできませんでした: $($_.Exception.Message)" -ForegroundColor Red
  exit 1
}
