param([switch]$Tests,[switch]$InitSigning,[switch]$WebOnly)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path $PSScriptRoot -Parent)
$gd = Join-Path ([Environment]::GetFolderPath("Desktop")) "Godot_v4.8-stable_win64.exe"
$jdk = 'C:\Program Files\Microsoft\jdk-17.0.7.7-hotspot\bin'
$tools = (Get-ChildItem (Join-Path $HOME 'AppData\Local\Android\Sdk\build-tools') -Directory | Sort-Object { [version]$_.Name } | Select-Object -Last 1).FullName
$sign = Join-Path $HOME '.android\tanchiki.p12'
$secret = Join-Path $HOME '.android\tanchiki.credential.xml'
New-Item -ItemType Directory -Force -Path build/web,build/android,build/windows,renders/game,renders/touch | Out-Null
if (!(Test-Path build/.gdignore)) { New-Item -ItemType File -Path build/.gdignore | Out-Null }
function Invoke-ValleyGodot([string]$Label,[string]$Options) {
    $log="renders/$Label.log"
    Write-Output "Running $Label"
    $proc=Start-Process -FilePath $gd -ArgumentList "--path . --log-file $log $Options" -Wait -WindowStyle Hidden -PassThru
    if ($proc.ExitCode -ne 0 -or (Select-String -Path $log -Pattern 'ERROR:|SCRIPT ERROR|SHADER ERROR')) {
        Get-Content $log -Tail 16
        throw "$Label failed, see $log"
    }
}
Invoke-ValleyGodot 'portable_import' '--headless --import'
Invoke-ValleyGodot 'logic' '--headless --quit-after 560 -- --autotest'
if ($Tests) {
    Invoke-ValleyGodot 'preview_touch' '--rendering-method gl_compatibility --resolution 1152x648 --quit-after 150 -- --tour --touch --low'
    Get-ChildItem renders/game/*.png | Where-Object { $_.Name -match '^\d' -and $_.Name -ne '08_result.png' } | Copy-Item -Destination renders/touch/
    Invoke-ValleyGodot 'preview_win' '--quit-after 560 -- --autotest'
}
if (!$WebOnly) {
    Invoke-ValleyGodot 'publish_win' '--headless --export-release "Windows Desktop" build/windows/Tanchiki.exe'
}
Invoke-ValleyGodot 'publish_web' '--headless --export-release Web build/web/index.html'
$html=(Resolve-Path build/web/index.html).Path
$skin=Get-Content -Raw -Encoding UTF8 blender/web_skin.html
$page=[IO.File]::ReadAllText($html) -replace '<title>.*?</title>', '<title>Tanchiki - Amber Valley</title>'
$page=$page.Replace('initial-scale=1.0"', 'initial-scale=1.0, viewport-fit=cover"')
[IO.File]::WriteAllText($html,$page.Replace('</head>',"$skin</head>"))
if ($WebOnly) { return }
try {
    if (!(Test-Path $sign)) {
        if (!$InitSigning -or (Test-Path $secret)) { throw 'Signing identity missing' }
        $bytes=New-Object byte[] 36
        $rng=[Security.Cryptography.RandomNumberGenerator]::Create()
        $rng.GetBytes($bytes)
        $rng.Dispose()
        $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=[Convert]::ToBase64String($bytes)
        $secure=ConvertTo-SecureString $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD -AsPlainText -Force
        $secure | Export-Clixml -LiteralPath $secret
        & "$jdk\keytool.exe" -genkeypair -keystore $sign -storetype PKCS12 -storepass:env GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD -alias tanchiki -keyalg RSA -keysize 3072 -validity 12000 -dname 'CN=Tanchiki'
        if ($LASTEXITCODE -ne 0) {throw 'Key generation failed'}
    }
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$sign
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER='tanchiki'
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=[Net.NetworkCredential]::new('',(Import-Clixml -LiteralPath $secret)).Password
    Invoke-ValleyGodot 'publish_apk' '--headless --export-release Android build/android/Tanchiki.apk'
} finally {
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$null
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER=$null
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$null
}
& "$tools\apksigner.bat" verify --verbose build/android/Tanchiki.apk
if ($LASTEXITCODE -ne 0) {throw 'Invalid APK signature'}
& "$tools\aapt.exe" dump badging build/android/Tanchiki.apk | Select-String 'package:|native-code|sdkVersion|launchable-activity'
Get-ChildItem build/android/*.apk,build/windows/*.exe,build/web/* -File | Select-Object Name,Length
