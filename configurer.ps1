$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot
New-Item -ItemType Directory -Force -Path logs | Out-Null
$log = Join-Path $PSScriptRoot "logs\github.log"
"Debut : $(Get-Date)" | Out-File -FilePath $log -Encoding utf8
$depot = "https://github.com/Amine27403/4FINTECH_Mlouki.git"

function Ecrire($texte) {
    Write-Host $texte
    $texte | Out-File -FilePath $log -Append -Encoding utf8
}

function Arreter($texte) {
    Ecrire "ARRET : $texte"
    exit 1
}

function Git-Lancer {
    param([string[]]$Arguments)
    Ecrire ">>> git $($Arguments -join ' ')"
    & git @Arguments 2>&1 | ForEach-Object { Ecrire "$_" }
    $script:code = $LASTEXITCODE
}

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Arreter "Git n'est pas installe. Installe-le depuis https://git-scm.com/download/win puis relance."
}

if (-not (Test-Path ".git")) { Git-Lancer @("init", "-b", "main") }
Git-Lancer @("config", "user.name", "Amine Mlouki")
Git-Lancer @("config", "user.email", "Amine27403@users.noreply.github.com")
Git-Lancer @("add", ".")
& git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { Git-Lancer @("commit", "-q", "-m", "Mise a jour de la chaine DevOps") }
& git remote get-url origin 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { Git-Lancer @("remote", "add", "origin", $depot) }

Ecrire "Si une fenetre GitHub s'ouvre, connecte-toi avec le compte Amine27403."
& git push -u origin main
if ($LASTEXITCODE -ne 0) { Arreter "Le push a echoue. Verifie que le depot public 4FINTECH_Mlouki existe et que tu es connecte avec Amine27403." }
Ecrire "Code envoye sur GitHub"

& vagrant ssh -c "bash /vagrant/scripts/configurer.sh"
