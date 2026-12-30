# Gestion des projets : chaîne DevOps complète

Projet individuel d'Amine Mlouki, classe 4FINTECH3. Application du module : [DevOps-AppGestionDesProjets](https://github.com/Alaa-Rami/DevOps-AppGestionDesProjets) (Spring Boot 4.1, Angular 22, MySQL 8).

## Architecture

```
GitHub -> Jenkins -> Maven -> Tests -> SonarQube -> Quality Gate -> Docker -> Docker Hub -> Kubernetes

Navigateur -> :30080 Front (Nginx + Angular) -> /api -> spring-service:8080 (2 pods) -> mysql-service:3306
Prometheus -> VM + Jenkins + Spring Boot -> Grafana et Alertmanager
```

## Contenu

| Fichier | Rôle |
|---|---|
| `Vagrantfile`, `scripts/install-tools.sh` | Crée la VM Ubuntu et installe les outils |
| `scripts/start.sh` | Démarre les outils et Minikube |
| `scripts/check.sh` | Vérifie toute la plateforme |
| `Jenkinsfile` | Pipeline CI/CD |
| `backend/Dockerfile`, `frontend/Dockerfile` | Images de l'application |
| `docker-compose.yml` | Application complète sans Kubernetes |
| `k8s/` | Déploiement Kubernetes |
| `infra/` | SonarQube, Prometheus, Grafana, Alertmanager, Mailpit |

## Démarrage

```bash
vagrant up
vagrant ssh
cd /vagrant
bash scripts/start.sh
bash scripts/check.sh
```

## Application avec Docker Compose

```bash
cd backend && mvn clean package && cd ..
docker compose up -d --build
```

Front : http://192.168.33.10:8083, back : http://192.168.33.10:8081/entreprises

## Déploiement Kubernetes manuel

```bash
bash scripts/deploy-k8s.sh <image-backend> <image-frontend>
```

Front : http://192.168.33.10:30080, back : http://192.168.33.10:30081/entreprises

Les mots de passe présents dans `k8s/` et `docker-compose.yml` sont ceux des ateliers, pour un environnement local de démonstration.

## Endpoints REST

### Entreprise — `/entreprise`
| Méthode | URL | Description |
|---|---|---|
| GET | `/entreprises` ou `/entreprise/all` | Lister toutes les entreprises |
| GET | `/entreprise/get/{id}` | Obtenir une entreprise par ID |
| POST | `/entreprise/add` | Ajouter une entreprise |
| PUT | `/entreprise/update` | Modifier une entreprise |
| DELETE | `/entreprise/delete/{id}` | Supprimer une entreprise |

### Equipe — `/equipe`
| Méthode | URL | Description |
|---|---|---|
| GET | `/equipe/all` | Lister toutes les équipes |
| GET | `/equipe/get/{id}` | Obtenir une équipe par ID |
| POST | `/equipe/add` | Ajouter une équipe |
| PUT | `/equipe/update` | Modifier une équipe |
| DELETE | `/equipe/delete/{id}` | Supprimer une équipe |
| PUT | `/equipe/assign-entreprise/{equipeId}/{entrepriseId}` | Affecter une équipe à une entreprise |
| PUT | `/equipe/assign-projet/{equipeId}/{projetId}` | Affecter une équipe à un projet |

### Projet — `/projet`
| Méthode | URL | Description |
|---|---|---|
| GET | `/projet/all` | Lister tous les projets |
| GET | `/projet/get/{id}` | Obtenir un projet par ID |
| POST | `/projet/add` | Ajouter un projet |
| PUT | `/projet/update` | Modifier un projet |
| DELETE | `/projet/delete/{id}` | Supprimer un projet |

### Projet Détaillé — `/projet-detaille`
| Méthode | URL | Description |
|---|---|---|
| GET | `/projet-detaille/all` | Lister tous les projets détaillés |
| GET | `/projet-detaille/get/{id}` | Obtenir un projet détaillé par ID |
| POST | `/projet-detaille/add` | Ajouter un projet détaillé |
| PUT | `/projet-detaille/update` | Modifier un projet détaillé |
| DELETE | `/projet-detaille/delete/{id}` | Supprimer un projet détaillé |
| PUT | `/projet-detaille/assign-projet/{pdId}/{projetId}` | Affecter à un projet |
