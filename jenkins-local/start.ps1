#Requires -Version 5.1
# Demarre SonarQube + Jenkins en local, configure tout, et affiche les URLs.
# Usage : .\start.ps1          (premier lancement ou relance)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

function New-Secret([int]$Length = 20) {
    -join ((48..57 + 65..90 + 97..122) | Get-Random -Count $Length | ForEach-Object { [char]$_ })
}
function New-StrongPassword([int]$Length = 20) {
    # Garantit majuscule + minuscule + chiffre + caractere special (politique SonarQube)
    $chars = @()
    $chars += (65..90  | Get-Random -Count 4 | ForEach-Object { [char]$_ })
    $chars += (97..122 | Get-Random -Count 4 | ForEach-Object { [char]$_ })
    $chars += (48..57  | Get-Random -Count 4 | ForEach-Object { [char]$_ })
    $chars += ('-', '_', '.' | Get-Random -Count 3)
    $rest = $Length - $chars.Count
    $chars += ((48..57 + 65..90 + 97..122) | Get-Random -Count $rest | ForEach-Object { [char]$_ })
    -join ($chars | Get-Random -Count $chars.Count)
}
function Read-EnvFile([string]$Path) {
    $h = [ordered]@{}
    if (Test-Path $Path) {
        Get-Content $Path | ForEach-Object {
            if ($_ -match '^\s*([^#=\s]+)\s*=\s*(.*)$') { $h[$Matches[1]] = $Matches[2] }
        }
    }
    return $h
}
function Save-EnvFile([string]$Path, $h) {
    ($h.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) | Set-Content -Path $Path -Encoding ascii
}
function Get-AuthHeader([string]$Password) {
    @{ Authorization = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("admin:$Password")) }
}
function Wait-Http([string]$Url, [scriptblock]$Test, [int]$TimeoutSec = 420) {
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        try { if (& $Test (Invoke-RestMethod -Uri $Url -UseBasicParsing -TimeoutSec 5)) { return } } catch {}
        Start-Sleep -Seconds 5
    }
    throw "Delai depasse en attendant $Url"
}

docker info *> $null
if ($LASTEXITCODE -ne 0) { throw "Docker n'est pas demarre. Lancez Docker Desktop puis relancez ce script." }

# 1) Secrets locaux (.env, ignore par Git)
$envFile = Join-Path $PSScriptRoot '.env'
$cfg = Read-EnvFile $envFile
if (-not $cfg['JENKINS_ADMIN_PASSWORD']) { $cfg['JENKINS_ADMIN_PASSWORD'] = New-Secret 16 }
if (-not $cfg['SONAR_ADMIN_PASSWORD'])   { $cfg['SONAR_ADMIN_PASSWORD']   = New-StrongPassword 20 }
if (-not $cfg['STAGING_DB_PASSWORD'])    { $cfg['STAGING_DB_PASSWORD']    = New-Secret 20 }
if (-not $cfg['STAGING_JWT_SECRET'])     { $cfg['STAGING_JWT_SECRET']     = New-Secret 48 }
Save-EnvFile $envFile $cfg

# 2) SonarQube
Write-Host '>> Demarrage de SonarQube...'
docker compose up -d sonarqube
if ($LASTEXITCODE -ne 0) { throw 'Echec du demarrage de SonarQube.' }
$sonar = 'http://localhost:9000'
Wait-Http "$sonar/api/system/status" { param($r) $r.status -eq 'UP' }

$valid = $false
try { $valid = (Invoke-RestMethod "$sonar/api/authentication/validate" -Headers (Get-AuthHeader $cfg['SONAR_ADMIN_PASSWORD'])).valid } catch {}
if (-not $valid) {
    Write-Host '>> Changement du mot de passe admin SonarQube...'
    try {
        Invoke-RestMethod -Method Post "$sonar/api/users/change_password" -Headers (Get-AuthHeader 'admin') `
            -Body @{ login = 'admin'; previousPassword = 'admin'; password = $cfg['SONAR_ADMIN_PASSWORD'] } | Out-Null
    } catch {
        throw ("Changement du mot de passe SonarQube refuse : " + $_.ErrorDetails.Message)
    }
}
$auth = Get-AuthHeader $cfg['SONAR_ADMIN_PASSWORD']

if (-not $cfg['SONAR_TOKEN']) {
    Write-Host '>> Creation du token SonarQube pour Jenkins...'
    $name = 'jenkins-' + (Get-Date -Format 'yyyyMMddHHmmss')
    $cfg['SONAR_TOKEN'] = (Invoke-RestMethod -Method Post "$sonar/api/user_tokens/generate" -Headers $auth -Body @{ name = $name }).token
    Save-EnvFile $envFile $cfg
}

$hooks = Invoke-RestMethod "$sonar/api/webhooks/list" -Headers $auth
if (-not ($hooks.webhooks | Where-Object { $_.name -eq 'jenkins' })) {
    Write-Host '>> Creation du webhook SonarQube -> Jenkins (Quality Gate)...'
    Invoke-RestMethod -Method Post "$sonar/api/webhooks/create" -Headers $auth `
        -Body @{ name = 'jenkins'; url = 'http://jenkins:8080/sonarqube-webhook/' } | Out-Null
}

# 3) Jenkins (outils, credentials et jobs crees par casc.yaml)
Write-Host '>> Build et demarrage de Jenkins (la 1ere fois : plusieurs minutes)...'
docker compose up -d --build jenkins
if ($LASTEXITCODE -ne 0) { throw 'Echec du demarrage de Jenkins.' }
$deadline = (Get-Date).AddSeconds(420); $up = $false
while ((Get-Date) -lt $deadline -and -not $up) {
    try { $up = (Invoke-WebRequest 'http://localhost:8090/login' -UseBasicParsing -TimeoutSec 5).StatusCode -eq 200 } catch { Start-Sleep -Seconds 5 }
}
if (-not $up) { throw 'Jenkins ne repond pas. Voir : docker compose logs jenkins' }

Write-Host ''
Write-Host '=============================================================='
Write-Host ' Jenkins   : http://localhost:8090   (admin / voir .env)'
Write-Host ' SonarQube : http://localhost:9000   (admin / voir .env)'
Write-Host ' Jobs      : ecomflow-backend, ecomflow-frontend, ecomflow-all'
Write-Host ' Mot de passe Jenkins : ' $cfg['JENKINS_ADMIN_PASSWORD']
Write-Host '=============================================================='
Write-Host 'IMPORTANT : Jenkins lit le depot Git (branche master). Faites'
Write-Host '  git add -A ; git commit -m "ci"   avant de lancer un build.'
Start-Process 'http://localhost:8090/job/ecomflow-all/'
