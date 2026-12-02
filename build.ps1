# Builds and signs build\find-remote.apk with the Android SDK command line tools. No Gradle needed.
# Needs: JDK 17 or newer, Android SDK build-tools and one platform.
param(
    [string]$Sdk = $(if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { "$env:LOCALAPPDATA\Android\Sdk" }),
    [string]$BuildTools = '36.0.0',
    [string]$Platform = 'android-36',
    [string]$KeyStore = "$PSScriptRoot\key.jks",
    [string]$KeyPass = $(if ($env:FINDREMOTE_KEYPASS) { $env:FINDREMOTE_KEYPASS } else { 'android' })
)
$ErrorActionPreference = 'Stop'
function Invoke-Tool([string]$Exe, [string[]]$Arguments) {
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Exe failed with exit code $LASTEXITCODE" }
}

$bt = "$Sdk\build-tools\$BuildTools"
$androidJar = "$Sdk\platforms\$Platform\android.jar"
foreach ($p in $bt, $androidJar) { if (-not (Test-Path $p)) { throw "Not found: $p" } }

# Some JDK installers only put java and javac on the PATH, so find the JDK's own bin folder.
$settings = (& java -XshowSettings:properties -version 2>&1 | Out-String)
$jdk = [regex]::Match($settings, 'java\.home = (.+)').Groups[1].Value.Trim() + '\bin'

$out = "$PSScriptRoot\build"
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory "$out\classes" | Out-Null

Invoke-Tool "$bt\aapt2.exe" @('link', '-o', "$out\unsigned.apk", '--manifest', "$PSScriptRoot\AndroidManifest.xml", '-I', $androidJar)
$sources = @((Get-ChildItem "$PSScriptRoot\src" -Recurse -Filter *.java).FullName)
Invoke-Tool "$jdk\javac.exe" (@('-source', '8', '-target', '8', '-nowarn', '-Xlint:-options', '-classpath', $androidJar, '-d', "$out\classes") + $sources)
$classes = @((Get-ChildItem "$out\classes" -Recurse -Filter *.class).FullName)
Invoke-Tool "$jdk\java.exe" (@('-cp', "$bt\lib\d8.jar", 'com.android.tools.r8.D8', '--lib', $androidJar, '--min-api', '28', '--output', $out) + $classes)
Invoke-Tool "$jdk\jar.exe" @('uf', "$out\unsigned.apk", '-C', $out, 'classes.dex')
Invoke-Tool "$bt\zipalign.exe" @('-f', '4', "$out\unsigned.apk", "$out\aligned.apk")

if (-not (Test-Path $KeyStore)) {
    Write-Host "No signing key found, creating $KeyStore. Keep it: updates must be signed with the same key."
    Invoke-Tool "$jdk\keytool.exe" @('-genkeypair', '-keystore', $KeyStore, '-storepass', $KeyPass, '-keypass', $KeyPass,
        '-alias', 'k', '-keyalg', 'RSA', '-keysize', '2048', '-validity', '10000', '-dname', 'CN=FindRemote')
}
Invoke-Tool "$jdk\java.exe" @('-jar', "$bt\lib\apksigner.jar", 'sign', '--ks', $KeyStore, '--ks-pass', "pass:$KeyPass",
    '--out', "$out\find-remote.apk", "$out\aligned.apk")
Invoke-Tool "$jdk\java.exe" @('-jar', "$bt\lib\apksigner.jar", 'verify', "$out\find-remote.apk")
Write-Host "Built $out\find-remote.apk"
