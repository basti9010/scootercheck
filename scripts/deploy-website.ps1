# Deploy ScooterCheck marketing site to tuningscanner.de/scootercheck/
param(
    [string]$Server = "root@api.tuningscanner.de",
    [string]$IdentityFile = "$env:USERPROFILE\.ssh\id_ed25519",
    [string]$RemoteDir = "/var/www/tuningscanner/scootercheck",
    [string]$SitemapLocal = "",
    [switch]$SkipSitemap
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$Website = Join-Path $Root "website"

if (-not (Test-Path (Join-Path $Website "index.html"))) {
    throw "website/index.html fehlt: $Website"
}

$sshArgs = @("-i", $IdentityFile, "-o", "IdentitiesOnly=yes", "-o", "StrictHostKeyChecking=accept-new")

function Invoke-Remote([string]$Command) {
    & ssh @sshArgs $Server $Command
    if ($LASTEXITCODE -ne 0) { throw "ssh failed ($LASTEXITCODE): $Command" }
}

function Copy-ToRemote([string]$Local, [string]$Remote) {
    & scp @sshArgs -r $Local "${Server}:${Remote}"
    if ($LASTEXITCODE -ne 0) { throw "scp failed ($LASTEXITCODE): $Local -> $Remote" }
}

Write-Host "=== ScooterCheck website deploy ==="
Write-Host "Local:  $Website"
Write-Host "Remote: ${Server}:${RemoteDir}"

# Backup live index once per deploy stamp
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
Invoke-Remote "mkdir -p /var/backups/scootercheck-website && if [ -f $RemoteDir/index.html ]; then cp -a $RemoteDir/index.html /var/backups/scootercheck-website/index.html.$stamp; fi"

Invoke-Remote "mkdir -p $RemoteDir/assets/css $RemoteDir/assets/js $RemoteDir/assets/img $RemoteDir/wissen $RemoteDir/impressum $RemoteDir/datenschutz $RemoteDir/filme"

# Upload tree (preserve filme/)
Copy-ToRemote (Join-Path $Website "index.html") "$RemoteDir/index.html"
Copy-ToRemote (Join-Path $Website "wissen\index.html") "$RemoteDir/wissen/index.html"
Copy-ToRemote (Join-Path $Website "impressum\index.html") "$RemoteDir/impressum/index.html"
Copy-ToRemote (Join-Path $Website "datenschutz\index.html") "$RemoteDir/datenschutz/index.html"
Copy-ToRemote (Join-Path $Website "assets\css") "$RemoteDir/assets/"
Copy-ToRemote (Join-Path $Website "assets\js") "$RemoteDir/assets/"
Copy-ToRemote (Join-Path $Website "assets\img") "$RemoteDir/assets/"

# Permissions: keep world-readable; allow scootercheck-deploy future writes
Invoke-Remote @"
chown -R root:root $RemoteDir
find $RemoteDir -type d -exec chmod 755 {} \;
find $RemoteDir -type f -exec chmod 644 {} \;
if id scootercheck-deploy >/dev/null 2>&1; then
  setfacl -R -m u:scootercheck-deploy:rwX $RemoteDir || true
  setfacl -R -d -m u:scootercheck-deploy:rwX $RemoteDir || true
fi
"@

if (-not $SkipSitemap) {
    $sitemapCandidates = @()
    if ($SitemapLocal) { $sitemapCandidates += $SitemapLocal }
    $sitemapCandidates += @(
        (Join-Path $Root "..\tuningscanner\website\sitemap.xml"),
        "C:\Projekte\tuningscanner\website\sitemap.xml"
    )
    $sitemap = $sitemapCandidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    if ($sitemap) {
        Write-Host "Updating sitemap from $sitemap"
        Copy-ToRemote $sitemap "/var/www/tuningscanner/sitemap.xml"
        Invoke-Remote "chmod 644 /var/www/tuningscanner/sitemap.xml"
    } else {
        Write-Warning "No local sitemap.xml found — skipping sitemap update"
    }
}

Write-Host "Verify remote sizes:"
Invoke-Remote "wc -c $RemoteDir/index.html $RemoteDir/wissen/index.html $RemoteDir/impressum/index.html $RemoteDir/datenschutz/index.html; ls -la $RemoteDir/assets/js/pdf.worker.min.js $RemoteDir/assets/img/og-cover.webp | awk '{print `$5, `$9}'"
Write-Host "Done."
