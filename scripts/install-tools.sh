#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

echo "== DNS et disque =="
install -d /etc/systemd/resolved.conf.d
printf "[Resolve]\nDNS=1.1.1.1 8.8.8.8\n" > /etc/systemd/resolved.conf.d/dns.conf
systemctl restart systemd-resolved
lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv || true

echo "== Paquets de base, JDK 21, Maven, Git =="
dpkg --configure -a
apt-get update -q
apt-get install -y -q ca-certificates curl wget unzip fontconfig openjdk-21-jdk maven git

echo "== Docker =="
if ! docker compose version >/dev/null 2>&1; then
  curl -fsSL https://get.docker.com | sh
fi
systemctl enable --now docker

echo "== Jenkins =="
if ! dpkg -s jenkins >/dev/null 2>&1; then
  install -d /etc/apt/keyrings
  wget -qO /etc/apt/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key
  echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" > /etc/apt/sources.list.d/jenkins.list
  apt-get update -q
  apt-get install -y -q jenkins
fi
install -d /etc/systemd/system/jenkins.service.d
cat > /etc/systemd/system/jenkins.service.d/memoire.conf <<'CONF'
[Service]
Environment="JAVA_OPTS=-Djava.awt.headless=true -Xmx768m"
CONF

echo "== kubectl et Minikube =="
if ! command -v kubectl >/dev/null; then
  VERSION="$(curl -fsSL https://dl.k8s.io/release/stable.txt)"
  curl -fsSLo /tmp/kubectl "https://dl.k8s.io/release/${VERSION}/bin/linux/amd64/kubectl"
  install -m 0755 /tmp/kubectl /usr/local/bin/kubectl
  rm /tmp/kubectl
fi
if ! command -v minikube >/dev/null; then
  curl -fsSLo /tmp/minikube https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
  install -m 0755 /tmp/minikube /usr/local/bin/minikube
  rm /tmp/minikube
fi

echo "== Droits Docker pour vagrant et jenkins =="
usermod -aG docker vagrant
usermod -aG docker jenkins

echo "== Reglages systeme =="
echo "vm.max_map_count=524288" > /etc/sysctl.d/99-sonarqube.conf
sysctl -q --system
if [ ! -f /swapfile-devops ]; then
  fallocate -l 4G /swapfile-devops
  chmod 600 /swapfile-devops
  mkswap /swapfile-devops
  echo "/swapfile-devops none swap sw 0 0" >> /etc/fstab
  swapon /swapfile-devops
fi

systemctl daemon-reload
systemctl enable jenkins
systemctl restart jenkins

echo "== Versions =="
java -version
mvn -version | head -1
docker --version
docker compose version
kubectl version --client
minikube version
echo "Installation terminee"
