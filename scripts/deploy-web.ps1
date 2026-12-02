# Compila la versión web y la publica en Firebase Hosting (https://miteru-6c107.web.app).
# Uso:  ./scripts/deploy-web.ps1            -> publica
#       ./scripts/deploy-web.ps1 -Preview   -> canal de prueba temporal (7 días), sin tocar la web pública
# App Check: define antes $env:RECAPTCHA_SITE_KEY con la clave pública de reCAPTCHA v3.
param([switch]$Preview)
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

flutter test
$defines = @()
if ($env:RECAPTCHA_SITE_KEY) { $defines += "--dart-define=RECAPTCHA_SITE_KEY=$env:RECAPTCHA_SITE_KEY" }
flutter build web --release @defines

if ($Preview) { firebase hosting:channel:deploy preview --expires 7d }
else { firebase deploy --only hosting }
