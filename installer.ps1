$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot
New-Item -ItemType Directory -Force -Path logs | Out-Null
$log = Join-Path $PSScriptRoot "logs\installation.log"
"Debut : $(Get-Date)" | Out-File -FilePath $log -Encoding utf8

function Ecrire($texte) {
    Write-Host $texte
    $texte | Out-File -FilePath $log -Append -Encoding utf8
}

function Lancer {
    param([string[]]$Arguments)
    Ecrire ">>> vagrant $($Arguments -join ' ')"
    & vagrant @Arguments 2>&1 | ForEach-Object { Ecrire "$_" }
    $script:code = $LASTEXITCODE
}

function Arreter($texte) {
    Ecrire "ARRET : $texte"
    exit 1
}

if (-not (Get-Command vagrant -ErrorAction SilentlyContinue)) { Arreter "Vagrant est introuvable." }
if (Get-Process -Name vagrant -ErrorAction SilentlyContinue) {
    Arreter "Une commande vagrant tourne encore. Fais Ctrl+C dans son PowerShell, attends la fin, puis relance ce fichier."
}
$libre = [math]::Round((Get-PSDrive C).Free / 1GB)
Ecrire "Espace libre sur C : $libre Go"
if ($libre -lt 20) { Arreter "Il faut 20 Go libres sur C." }

$existe = Test-Path ".vagrant\machines\default\vmware_desktop\id"

if ($existe) {
    Lancer @("up", "--provision")
    if ($script:code -ne 0) { Arreter "vagrant up a echoue." }
} else {
    if (Test-Connection 192.168.33.10 -Count 2 -Quiet) {
        Lancer @("global-status", "--prune")
        Arreter "Une autre VM utilise deja 192.168.33.10. Eteins-la avec vagrant halt, puis relance ce fichier."
    }
    Lancer @("up", "--provider=vmware_desktop", "--provision")
    if ($script:code -ne 0) { Arreter "vagrant up a echoue." }
}

Lancer @("ssh", "-c", "free -h; df -h /; bash /vagrant/scripts/start.sh")
if ($script:code -ne 0) { Arreter "start.sh a echoue." }

Lancer @("ssh", "-c", "bash /vagrant/scripts/premier-test.sh")
if ($script:code -ne 0) { Arreter "Le premier test a echoue." }

Ecrire "TOUT EST PRET : http://192.168.33.10:30080"
