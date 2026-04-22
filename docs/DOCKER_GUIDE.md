# 🐳 Guide de Dockerisation - Match Prediction App

## 📋 Table des matières
1. [Architecture](#architecture)
2. [Concepts clés des Dockerfiles](#concepts-clés)
3. [Compilation des images](#compilation)
4. [Publication sur Docker Hub](#docker-hub)
5. [Déploiement](#déploiement)

---

## 🏗️ Architecture {#architecture}

### Deux APIs indépendantes containerisées :

```
┌─────────────────────────────────────────────────────────────┐
│                   Match Prediction App                       │
├─────────────────────────────────────────────────────────────┤
│                                                               │
│  ┌──────────────────┐          ┌──────────────────┐         │
│  │  API FastAPI     │          │   API ML         │         │
│  │  (Authentif.)    │          │  (Prédictions)   │         │
│  ├──────────────────┤          ├──────────────────┤         │
│  │ Port 8000        │          │ Port 8001        │         │
│  │ - Auth JWT       │          │ - Prédictions    │         │
│  │ - Historique     │          │ - Entraînement   │         │
│  │ - Favoris        │          │ - Stats          │         │
│  └────────┬─────────┘          └────────┬─────────┘         │
│           │                             │                    │
│           └─────────┬───────────────────┘                    │
│                     │                                        │
│           ┌─────────▼──────────┐                             │
│           │  PostgreSQL 15     │                             │
│           │  (Volume persistent)                            │
│           │  - footballapp_db      │                         │
│           │  - footballprediction_db│                        │
│           └────────────────────┘                             │
│                                                               │
└─────────────────────────────────────────────────────────────┘
```

---

## 🎯 Concepts clés des Dockerfiles {#concepts-clés}

### 1. **Multistage Build** 🏗️

**Qu'est-ce que c'est ?**  
Utiliser 2+ images intermédiaires pour réduire la taille finale.

**Pourquoi ?**
- Stage 1 (Builder) : compile les dépendances (lourd: gcc, g++, etc.)
- Stage 2 (Runtime) : copie uniquement le code et les binaires (léger)
- **Résultat** : Image finale ~60% plus légère

**Exemple :**
```dockerfile
FROM python:3.11-slim as builder
# Installer gcc, compiler les dépendances
RUN apt-get install gcc
RUN pip install -r requirements.txt

FROM python:3.11-slim
# Copier UNIQUEMENT les binaires compilés
COPY --from=builder /root/.local /usr/local
```

### 2. **Base Image Slim** 📦

- ❌ `python:3.11` (environ 900MB)
- ✅ `python:3.11-slim` (environ 150MB)

La version "slim" supprime les outils inutiles (gcc, apt, etc.) mais garde Python.

### 3. **Utilisateur Non-Root** 🔒

**Sécurité critique !**

```dockerfile
# Créer un utilisateur sans privilèges
RUN useradd -m -u 1000 appuser
USER appuser  # Utiliser cet utilisateur au démarrage
```

Pourquoi ? Si quelqu'un compromise le conteneur, il n'a pas les droits root.

### 4. **Health Check** 🏥

```dockerfile
HEALTHCHECK --interval=30s --timeout=10s --retries=3 \
    CMD curl -f http://localhost:8000/docs || exit 1
```

Docker peut arrêter automatiquement les conteneurs défaillants.

### 5. **Variables d'Environnement** 🔧

```dockerfile
ENV PYTHONUNBUFFERED=1         # Logs en temps réel
ENV PYTHONDONTWRITEBYTECODE=1  # Pas de fichiers .pyc
ENV PIP_NO_CACHE_DIR=1         # Réduit la taille
```

### 6. **Cache Docker Optimisé** ⚡

**L'ordre importe !**

```dockerfile
# ✅ BON - Les dépendances ne changent pas à chaque build
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY app/ ./app

# ❌ MAUVAIS - Reconstruire tout si le code change
COPY . .
RUN pip install -r requirements.txt
```

### 7. **ENTRYPOINT vs CMD** 🚀

```dockerfile
# CMD = commande par défaut, remplaçable
CMD ["uvicorn", "app.main:app"]
docker run myimage python script.py  # Remplace CMD

# ENTRYPOINT = point d'entrée fixe
ENTRYPOINT ["uvicorn"]
CMD ["app.main:app"]
# docker run myimage arg1 arg2 # arg1, arg2 sont des arguments

# On utilise CMD ici pour flexibility
```

---

## 🔨 Compilation des images {#compilation}

### Étape 1 : Configuration requise

```bash
# 1. Vérifier Docker
docker --version
docker system df  # Vérifier l'espace disque

# 2. Vérifier .env
cat .env
# Doit contenir DATABASE_URL et DATABASE_ML_URL

# 3. Vérifier PostgreSQL
docker ps | grep postgres-db
```

### Étape 2 : Builder les images

```bash
# Rendre exécutable
chmod +x ./scripts/build_images.sh

# Builder SANS pousser (recommandé d'abord)
./scripts/build_images.sh
```

**Que fait le script ?**

1. Vérifie `.env` existe
2. Vérifie l'espace disque (>5GB requis)
3. Compile `Dockerfile.api` → image API
4. Compile `Dockerfile.ml` → image ML
5. Crée des tags avec date

**Résultat :**
```
YOUR_DOCKERHUB_USERNAME/match-prediction-app:api-latest  (~300MB)
YOUR_DOCKERHUB_USERNAME/match-prediction-app:ml-latest   (~800MB)
```

### Étape 3 : Tester localement (IMPORTANT !)

```bash
chmod +x ./scripts/test_images.sh
./scripts/test_images.sh
```

**Que vérifie le script ?**

1. Démarre le conteneur API avec `--network host`
2. Teste `curl http://localhost:8000/docs` → HTTP 200 ?
3. Arrête le conteneur
4. Répète pour l'API ML (port 8001)

**Erreurs communes :**
```
❌ "Cannot connect to db"
  → PostgreSQL pas accessible depuis le conteneur
  → Vérifier DATABASE_URL dans .env

❌ "Module not found"
  → Dependances non installées
  → Re-builder sans cache: docker build --no-cache
```

---

## 📤 Publication sur Docker Hub {#docker-hub}

### Étape 1 : Créer un compte Docker Hub

1. Aller sur https://hub.docker.com/signup
2. Créer un compte (ex: `john-doe`)
3. Vérifier l'email

### Étape 2 : Personal Access Token (important !)

1. Aller sur https://hub.docker.com/settings/security
2. Créer nouveau token (scope: `read,write,delete`)
3. Copier le token (ne jamais le push sur git !)

### Étape 3 : Se connecter à Docker

```bash
docker login -u your-username -p your-token

# Ou interactif
docker login
# Username: your-username
# Password: your-token (ou password, pas affiché)

# Vérifier
docker info | grep "Username:"
```

### Étape 4 : Pousser les images

```bash
# Définir le registry
export REGISTRY=your-dockerhub-username

# Builder (si pas déjà fait)
./scripts/build_images.sh

# Tester (IMPORTANT !)
./scripts/test_images.sh

# Pousher vers Docker Hub
./scripts/push_images.sh
```

**Que fait le script ?**

1. Vérifie l'authentification Docker
2. Vérifie les images existent localement
3. Affiche les tailles
4. Pousse API vers `your-username/match-prediction-app:api-latest`
5. Pousse ML vers `your-username/match-prediction-app:ml-latest`
6. Crée des tags de version
7. Affiche l'URL Docker Hub

**Durée estimée :**
- API (~300MB) : 1-2 min
- ML (~800MB) : 3-5 min

### Étape 5 : Vérifier sur Docker Hub

1. Aller sur https://hub.docker.com/r/your-username
2. Vérifier les images
3. Relever la date/heure du push

---

## 🚀 Déploiement {#déploiement}

### Option 1 : Local

```bash
# Télécharger les images
docker pull your-username/match-prediction-app:api-latest
docker pull your-username/match-prediction-app:ml-latest

# Démarrer
docker run -d \
  --env-file .env \
  --network host \
  your-username/match-prediction-app:api-latest

docker run -d \
  --env-file .env \
  --network host \
  your-username/match-prediction-app:ml-latest

# Vérifier
curl http://localhost:8000/docs  # API
curl http://localhost:8001/docs  # ML
```

### Option 2 : Serveur distant

```bash
# Sur le serveur distant
ssh user@server

# Installer Docker
curl -fsSL https://get.docker.com | sh

# Login
docker login

# Pull et run
docker pull your-username/match-prediction-app:api-latest
docker run -d \
  --env-file .env \
  -p 8000:8000 \
  your-username/match-prediction-app:api-latest
```

### Option 3 : Kubernetes (avancé)

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api-deployment
spec:
  containers:
  - name: api
    image: your-username/match-prediction-app:api-latest
    ports:
    - containerPort: 8000
    env:
    - name: DATABASE_URL
      valueFrom:
        secretKeyRef:
          name: db-credentials
          key: url
```

---

## 📊 Tailles comparées

```
Approche                          Taille
────────────────────────────────────────
Sans multistage (exemple)         ~1.2GB ❌
Avec multistage (API)            ~300MB ✅
Avec multistage (ML)             ~800MB ✅

Contexte Docker (sans .dockerignore) ~2GB ❌
Contexte Docker (avec .dockerignore)  ~100MB ✅
```

---

## 🔍 Dépannage

### Image ne build pas
```bash
# Voir l'erreur complète
docker build --file Dockerfile.api . --progress=plain

# Nettoyer le cache
docker build --file Dockerfile.api . --no-cache
```

### Conteneur démarre mais ne répond pas
```bash
# Voir les logs
docker logs <container_id>

# Exécuter une commande dans le conteneur
docker exec -it <container_id> /bin/bash

# Vérifier la santé
docker inspect <container_id> | grep -A5 Health
```

### Push très lent
```bash
# Vérifier la connexion
speedtest-cli

# Utiliser une VPN plus rapide
# Ou pousser depuis un serveur/VPS
```

---

## ✅ Checklist finale

- [ ] `docker --version` >= 20.10
- [ ] `.env` configuré avec DATABASE_URL
- [ ] `postgres-db` conteneur actif et accessible
- [ ] `./scripts/build_images.sh` exécuté avec succès
- [ ] `./scripts/test_images.sh` tous les tests OK
- [ ] Account Docker Hub créé
- [ ] Personal Access Token généré
- [ ] `docker login` connecté
- [ ] `export REGISTRY=your-username` défini
- [ ] `./scripts/push_images.sh` exécuté
- [ ] Images visibles sur hub.docker.com/r/your-username
- [ ] Pull depuis une autre machine réussie

---

## 📚 Ressources

- Docker Docs: https://docs.docker.com/
- Best Practices: https://docs.docker.com/develop/dev-best-practices/
- Multistage Builds: https://docs.docker.com/build/building/multi-stage/
- Docker Hub: https://hub.docker.com/

---

**Auteur:** Match Prediction App  
**Date:** 2026-04-22  
**Version:** 1.0
