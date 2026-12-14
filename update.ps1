# Medical Lab System - cloud updater (manual fallback for the in-app update button)
# Usage on a lab PC:  irm https://raw.githubusercontent.com/seenorht/med-lab-releases/main/update.ps1 | iex
# Downloads the latest exe named in version.json and installs it ONLY if its RSA signature verifies.

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12

$PublicKeyXml = '<RSAKeyValue><Modulus>y1TnarK88G+t7nl2clOr8uR1cct2qBcUQo3CK+Hn/WvYae/Onqg+qUKifuCrM+J6zcQRpv48+keN2NUje030qVzP4uO3matfiojYxxJ80cRbPO5+IX5VDGvO5u9Qtpq+tdLc25jbkNo2cVNQJh0Ih22eWQOwQ1P/7gBLQvK3BjJHHR6jgbYczjO533E5tpDtzm5U+pVW1QJdCFEIaVbA5pAKvSfx0q981H6gsciavYFqxa0mU5cHrZexTlz8/xifUPuA//HXINDQR30+ojNuiNKSVCsLdodEXPpff336E3kKYyq8QEKPB7T8wFfRNLDyDLeQ/PLkS7yoClgKmyObyvayGW1yGLYVfzYNTu8NiOEZ9r1wmj3AdkB50xrC+e8f2Fzj3EF0t1G5kchsDqgyjv80C3OJ/pt7mCrEF7jaF4GlSsTh7v5ZjpPcpG38BlXXahKrVwEJMt+RsMUizwGoH4QSwN1pkJo09BdvGYnXM1Qrh4CJPoV6s3VNu8nlY6VR</Modulus><Exponent>AQAB</Exponent></RSAKeyValue>'
$VersionUrl = "https://raw.githubusercontent.com/seenorht/med-lab-releases/main/version.json"

function Fail($msg) { Write-Host "❌ $msg" -ForegroundColor Red; exit 1 }

Write-Host "🏥 منظومة المختبر الطبي - التحديث السحابي" -ForegroundColor Cyan

try { $manifest = Invoke-RestMethod -Uri $VersionUrl -UseBasicParsing } catch { Fail "تعذر قراءة معلومات الإصدار: $($_.Exception.Message)" }
$url = [string]$manifest.download_url
if ($url -notmatch '^https://github\.com/seenorht/med-lab-releases/releases/download/') { Fail "رابط التحديث غير موثوق." }
if (-not $manifest.signature) { Fail "التحديث غير موقّع رقمياً." }

# Locate the installed exe (running process > Desktop)
$targetExe = Join-Path ([Environment]::GetFolderPath('Desktop')) "MedicalLabSystem_V3.exe"
$procs = Get-Process -Name "MedicalLabSystem_V3" -ErrorAction SilentlyContinue
if ($procs) { try { $p = $procs[0].MainModule.FileName; if ($p) { $targetExe = $p } } catch {} }
Write-Host "🎯 المسار: $targetExe"

Write-Host "🌐 تنزيل الإصدار $($manifest.latest_version)..." -ForegroundColor Cyan
try {
    $wc = New-Object System.Net.WebClient
    $wc.Headers.Add("User-Agent", "MedicalLabSystem-CloudUpdater")
    $bytes = $wc.DownloadData($url)
} catch { Fail "فشل التنزيل: $($_.Exception.Message)" }

$rsa = New-Object System.Security.Cryptography.RSACryptoServiceProvider
$rsa.PersistKeyInCsp = $false
$rsa.FromXmlString($PublicKeyXml)
if (-not $rsa.VerifyData($bytes, "SHA256", [Convert]::FromBase64String([string]$manifest.signature))) {
    Fail "توقيع الملف غير صحيح. تم إلغاء التحديث حفاظاً على الجهاز."
}
Write-Host "🔐 التوقيع الرقمي صحيح." -ForegroundColor Green

if ($procs) { Stop-Process -Name "MedicalLabSystem_V3" -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 1 }
try {
    if (Test-Path $targetExe) { Copy-Item $targetExe "$targetExe.bak" -Force }
    [IO.File]::WriteAllBytes($targetExe, $bytes)
} catch { Fail "تعذر استبدال الملف: $($_.Exception.Message)" }

Write-Host "✅ تم التحديث إلى $($manifest.latest_version). ملف الترخيص والبيانات لم تتغير." -ForegroundColor Green
Start-Process -FilePath $targetExe
