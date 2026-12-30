#!/usr/bin/env bash
set -Eeuo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
LOG="$SRC/logs/configuration.log"
SONAR=http://192.168.33.10:9000
JENKINS=http://192.168.33.10:8080
CASC=/var/lib/jenkins/casc
mkdir -p "$SRC/logs"
echo "Debut : $(date)" > "$LOG"

dire() { echo "$1" | tee -a "$LOG"; }
arreter() { dire "ARRET : $1"; exit 1; }
trap 'dire "ARRET : erreur a la ligne $LINENO"' ERR

DOSSIER="$(mktemp -d)"
chmod 700 "$DOSSIER"
trap 'rm -rf "$DOSSIER"' EXIT

attendre() {
  for _ in $(seq 60); do
    if curl -fsS -m 10 "$1" 2>/dev/null | grep -q "$2"; then return 0; fi
    sleep 5
  done
  return 1
}

if [ "${1:-}" = "--reset" ]; then sudo rm -f "$CASC/secrets/ADMIN_PASSWORD" "$CASC/secrets/DOCKERHUB_TOKEN"; fi

if sudo test -s "$CASC/secrets/ADMIN_PASSWORD" && sudo test -s "$CASC/secrets/DOCKERHUB_TOKEN"; then
MDP="$(sudo cat "$CASC/secrets/ADMIN_PASSWORD")"
dire "Mot de passe et token deja enregistres dans la VM, rien a retaper"
else
echo
echo "1) Choisis UN mot de passe pour Jenkins ET SonarQube (utilisateur : admin)."
echo "   12 caracteres minimum : majuscule, minuscule, chiffre et un de ces signes : ! @ _ - . ?"
echo "   Rien ne s'affiche pendant la frappe, c'est normal."
while true; do
  read -rsp "Mot de passe : " MDP </dev/tty; echo
  read -rsp "Encore une fois : " MDP2 </dev/tty; echo
  if [ "$MDP" != "$MDP2" ]; then echo "Les deux sont differents, recommence."; continue; fi
  if [[ ! "$MDP" =~ ^[A-Za-z0-9!@_.?-]{12,}$ || ! "$MDP" =~ [A-Z] || ! "$MDP" =~ [a-z] || ! "$MDP" =~ [0-9] || ! "$MDP" =~ [!@_.?-] ]]; then
    echo "Regles non respectees, recommence."; continue
  fi
  break
done
unset MDP2

echo
echo "2) Colle ton token Docker Hub (clic droit pour coller), puis Entree. Il reste invisible."
while true; do
  read -rsp "Token Docker Hub : " JETON </dev/tty; echo
  JETON="${JETON//[[:space:]]/}"
  if printf '%s' "$JETON" | docker login -u amine270403 --password-stdin >/dev/null 2>&1; then break; fi
  echo "Connexion refusee par Docker Hub, verifie le token et recommence."
done
docker logout >/dev/null
printf '%s' "$MDP" > "$DOSSIER/mdp"
printf '%s' "$JETON" > "$DOSSIER/jeton"
sudo install -d -m 700 -o jenkins -g jenkins "$CASC" "$CASC/secrets"
sudo install -m 600 -o jenkins -g jenkins "$DOSSIER/mdp" "$CASC/secrets/ADMIN_PASSWORD"
sudo install -m 600 -o jenkins -g jenkins "$DOSSIER/jeton" "$CASC/secrets/DOCKERHUB_TOKEN"
dire "Token Docker Hub valide"
fi

dire "== SonarQube =="
attendre "$SONAR/api/system/status" '"status":"UP"' || arreter "SonarQube ne repond pas."
printf 'user = "admin:%s"\n' "$MDP" > "$DOSSIER/sonar"
printf '%s' "$MDP" > "$DOSSIER/mdp"
sonar() { curl -fsS -m 60 -K "$DOSSIER/sonar" "$@"; }

if curl -fsS -u admin:admin "$SONAR/api/authentication/validate" | grep -q '"valid":true'; then
  curl -fsS -u admin:admin -X POST "$SONAR/api/users/change_password" \
    -d login=admin -d previousPassword=admin --data-urlencode "password@$DOSSIER/mdp"
  dire "Mot de passe SonarQube change"
fi
sonar "$SONAR/api/authentication/validate" | grep -q '"valid":true' \
  || { sudo rm -f "$CASC/secrets/ADMIN_PASSWORD"; arreter "Mot de passe SonarQube refuse. Relance et retape celui que tu avais choisi la premiere fois."; }

if ! sonar "$SONAR/api/projects/search?projects=gestion-projets" | grep -q '"key":"gestion-projets"'; then
  sonar -X POST "$SONAR/api/projects/create" -d project=gestion-projets -d name=gestion-projets -d mainBranch=main >/dev/null
  dire "Projet SonarQube cree"
fi
sonar -X POST "$SONAR/api/user_tokens/revoke" -d name=jenkins >/dev/null || true
sonar -X POST "$SONAR/api/user_tokens/generate" -d name=jenkins -d type=GLOBAL_ANALYSIS_TOKEN \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["token"], end="")' > "$DOSSIER/sonar-token"
dire "Token SonarQube cree"

dire "== Plugins Jenkins =="
if [ ! -s "$HOME/plugin-manager.jar" ]; then
  VERSION="$(curl -fsSIL -o /dev/null -w '%{url_effective}' https://github.com/jenkinsci/plugin-installation-manager-tool/releases/latest)"
  VERSION="${VERSION##*/}"
  curl -fsSL -o "$DOSSIER/pm.jar" "https://github.com/jenkinsci/plugin-installation-manager-tool/releases/download/$VERSION/jenkins-plugin-manager-${VERSION#v}.jar"
  mv "$DOSSIER/pm.jar" "$HOME/plugin-manager.jar"
fi
sudo systemctl stop jenkins
sudo mkdir -p /var/lib/jenkins/plugins
PLUGINS_OK=non
for ESSAI in $(seq 10); do
  dire "Telechargement des plugins, essai $ESSAI"
  CODE=0
  sudo java -jar "$HOME/plugin-manager.jar" --war /usr/share/java/jenkins.war \
    --plugin-download-directory /var/lib/jenkins/plugins \
    --plugin-file "$SRC/infra/jenkins/plugins.txt" --skip-failed-plugins > "$DOSSIER/plugins.log" 2>&1 || CODE=$?
  if [ "$CODE" -eq 0 ] && ! grep -q 'SKIP: Unable' "$DOSSIER/plugins.log"; then PLUGINS_OK=oui; break; fi
  tail -3 "$DOSSIER/plugins.log" | cut -c1-200 >> "$LOG"
  { grep -oE 'https://archives.jenkins.io/plugins/[^ ,]+\.hpi' "$DOSSIER/plugins.log" || true; } | sort -u > "$DOSSIER/manquants"
  while IFS=/ read -r _ _ _ _ NOM VERSION _; do
    if curl -fsSL --retry 4 --retry-delay 3 --retry-all-errors --connect-timeout 20 -m 300 \
        -o "$DOSSIER/plugin.hpi" "https://updates.jenkins.io/download/plugins/$NOM/$VERSION/$NOM.hpi" 2>>"$LOG" \
        && unzip -tq "$DOSSIER/plugin.hpi" >/dev/null 2>&1; then
      sudo install -m 644 "$DOSSIER/plugin.hpi" "/var/lib/jenkins/plugins/$NOM.jpi"
      dire "Plugin $NOM recupere"
    fi
  done < "$DOSSIER/manquants"
  sleep 5
done
if [ "$PLUGINS_OK" != oui ]; then arreter "Plugins Jenkins incomplets, probleme de connexion. Relance CONFIGURER.cmd, il reprendra la ou il s'est arrete."; fi
dire "Plugins Jenkins installes : $(sudo find /var/lib/jenkins/plugins -maxdepth 1 -name '*.jpi' | wc -l)"

dire "== Configuration de Jenkins =="
sudo install -d -m 700 -o jenkins -g jenkins "$CASC" "$CASC/secrets"
sudo install -m 600 "$SRC/infra/jenkins/jenkins.yaml" "$CASC/jenkins.yaml"
sudo install -m 600 "$DOSSIER/sonar-token" "$CASC/secrets/SONAR_TOKEN"
sudo mkdir -p /var/lib/jenkins/jobs/gestion-projets
if [ -d "$HOME/.m2/repository" ] && ! sudo test -d /var/lib/jenkins/.m2/repository; then
  sudo mkdir -p /var/lib/jenkins/.m2
  sudo cp -r "$HOME/.m2/repository" /var/lib/jenkins/.m2/
  sudo chown -R jenkins:jenkins /var/lib/jenkins/.m2
fi
if ! sudo test -f /var/lib/jenkins/jobs/gestion-projets/config.xml; then
  sudo install -m 644 "$SRC/infra/jenkins/job/config.xml" /var/lib/jenkins/jobs/gestion-projets/config.xml
fi
sudo chown -R jenkins:jenkins "$CASC" /var/lib/jenkins/plugins /var/lib/jenkins/jobs
sudo tee /etc/systemd/system/jenkins.service.d/zz-casc.conf >/dev/null <<CONF
[Service]
Environment="JAVA_OPTS=-Djava.awt.headless=true -Xmx768m -Djenkins.install.runSetupWizard=false"
Environment="CASC_JENKINS_CONFIG=$CASC/jenkins.yaml"
Environment="SECRETS=$CASC/secrets"
CONF
sudo systemctl daemon-reload
if ! sudo systemctl start jenkins || ! attendre "$JENKINS/login" 'j_username'; then
  sudo journalctl -u jenkins -n 60 --no-pager | grep -vi password >> "$LOG" || true
  arreter "Jenkins ne demarre pas."
fi

printf 'user = "admin:%s"\ncookie-jar = "%s/cookies"\ncookie = "%s/cookies"\n' "$MDP" "$DOSSIER" "$DOSSIER" > "$DOSSIER/jenkins"
jenkins() { curl -fsS -m 60 -K "$DOSSIER/jenkins" "$@"; }
jenkins "$JENKINS/job/gestion-projets/api/json" >/dev/null || arreter "Connexion a Jenkins refusee."
MIETTE="$(jenkins "$JENKINS/crumbIssuer/api/json" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["crumbRequestField"]+": "+d["crumb"])')"
jenkins -X POST -H "$MIETTE" "$JENKINS/job/gestion-projets/build" >/dev/null
dire "Jenkins configure, premier build lance"

suivi() { sudo cat /var/lib/jenkins/jobs/gestion-projets/builds/"$NUMERO"/log 2>/dev/null; }
NUMERO=""
for _ in $(seq 30); do
  sleep 2
  NUMERO="$(sudo cat /var/lib/jenkins/jobs/gestion-projets/nextBuildNumber 2>/dev/null || true)"
  if [ -n "$NUMERO" ]; then NUMERO=$((NUMERO - 1)); if [ "$NUMERO" -ge 1 ]; then break; fi; fi
done
echo "Le pipeline tourne : $JENKINS/job/gestion-projets/ (utilisateur admin)"
for _ in $(seq 360); do
  suivi > "$SRC/logs/build.log" || true
  if grep -qa '^Finished: ' "$SRC/logs/build.log"; then break; fi
  sleep 10
done
dire "Build $NUMERO : $(grep -a '^Finished: ' "$SRC/logs/build.log" || echo 'pas encore fini')"
bash "$SRC/scripts/check.sh" 2>&1 | tee -a "$LOG" || true
dire "CONFIGURATION TERMINEE"
