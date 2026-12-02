# YT Lyrics Overlay の片づけ（アンインストール.bat から呼ばれる）
#  自動更新のタスクを消し、%LOCALAPPDATA%\YT-Lyrics-Overlay を消す。
#  Chrome の拡張機能ページの「削除」は、この後に本人が押す（Chrome の中はこのスクリプトから触らない）。
param(
  [string]$Root = (Join-Path $env:LOCALAPPDATA 'YT-Lyrics-Overlay'),
  [switch]$Yes   # 確かめずに消す（検査用）
)
$TaskName = 'YT Lyrics Overlay 自動更新'
Write-Host "消すもの: 自動更新のタスク「$TaskName」と、フォルダ $Root"
if (-not $Yes) {
  $a = Read-Host '消してよければ y を入れて Enter'
  if ($a -ne 'y') { Write-Host 'やめました（何も消していません）'; exit 0 }
}
try { Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction Stop; Write-Host 'タスクを消しました' } catch { Write-Host 'タスクはありませんでした' }
# このスクリプト自身が Root の中にあっても消せるよう、場所を移ってから消す
Set-Location -LiteralPath $env:TEMP
if (Test-Path -LiteralPath $Root) { Remove-Item -LiteralPath $Root -Recurse -Force; Write-Host 'フォルダを消しました' }
Write-Host ''
Write-Host '最後に Chrome の拡張機能ページ（chrome://extensions）で「YT Lyrics Overlay」の「削除」を押してください。' -ForegroundColor Yellow
exit 0
