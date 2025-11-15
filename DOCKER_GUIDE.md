# Guide Docker - Bsissa

Ce guide explique comment exécuter l'application Bsissa avec Docker.

## Prérequis

- **Docker** : version 20.10 ou supérieure
- **Docker Compose** : version 2.0 ou supérieure

### Installation de Docker

#### Windows
Télécharger [Docker Desktop for Windows](https://www.docker.com/products/docker-desktop)

#### macOS
```bash
brew install docker docker-compose
```

#### Linux (Ubuntu/Debian)
```bash
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
sudo usermod -aG docker $USER
```

## Architecture Docker

L'application utilise plusieurs conteneurs :

```
┌─────────────────────────────────────────┐
│           Docker Network                │
│  ┌────────────────────────────────────┐ │
│  │         bsissa-app                 │ │
│  │  (Nginx + PHP-FPM + Laravel)       │ │
│  │         Port: 8000                 │ │
│  └────────────┬───────────────────────┘ │
│               │                          │
│  ┌────────────┴───────────┬─────────┐   │
│  │                        │         │   │
│  ▼                        ▼         ▼   │
│ ┌─────────┐      ┌──────────┐  ┌─────┐ │
│ │PostgreSQL│      │  Redis   │  │Queue│ │
│ │Port: 5432│      │Port: 6379│  │Worker│ │
│ └─────────┘      └──────────┘  └─────┘ │
└─────────────────────────────────────────┘
```

### Services

1. **app** : Application Laravel avec Nginx et PHP-FPM
2. **postgres** : Base de données PostgreSQL 16
3. **redis** : Cache et sessions Redis 7
4. **queue-worker** : Worker pour les queues Laravel
5. **scheduler** : Scheduler pour les tâches planifiées

## Démarrage rapide

### 1. Configuration

Créer le fichier `.env` à partir du template Docker :

```bash
cp .env.docker .env
```

Éditer `.env` et configurer les valeurs nécessaires :

```env
APP_KEY=            # Sera généré automatiquement
DB_PASSWORD=votre_password_securise
REDIS_PASSWORD=votre_redis_password  # Optionnel
```

### 2. Build et démarrage

```bash
# Build les images
docker-compose build

# Démarrer tous les services
docker-compose up -d

# Vérifier les logs
docker-compose logs -f app
```

### 3. Initialisation

Les migrations s'exécutent automatiquement si `RUN_MIGRATIONS=true` dans `.env`.

Pour exécuter manuellement :

```bash
# Générer la clé d'application
docker-compose exec app php artisan key:generate

# Exécuter les migrations
docker-compose exec app php artisan migrate --force

# Exécuter les seeders (développement uniquement)
docker-compose exec app php artisan db:seed --force

# Créer le lien symbolique storage
docker-compose exec app php artisan storage:link
```

### 4. Accès à l'application

Ouvrir le navigateur à : **http://localhost:8000**

## Commandes utiles

### Gestion des conteneurs

```bash
# Démarrer
docker-compose up -d

# Arrêter
docker-compose down

# Redémarrer
docker-compose restart

# Voir les logs
docker-compose logs -f

# Voir les logs d'un service spécifique
docker-compose logs -f app
docker-compose logs -f postgres

# Voir les conteneurs en cours d'exécution
docker-compose ps

# Arrêter et supprimer les volumes (⚠️ supprime les données)
docker-compose down -v
```

### Exécuter des commandes Laravel

```bash
# Artisan
docker-compose exec app php artisan [commande]

# Exemples
docker-compose exec app php artisan migrate
docker-compose exec app php artisan cache:clear
docker-compose exec app php artisan queue:work
docker-compose exec app php artisan tinker

# Composer
docker-compose exec app composer install
docker-compose exec app composer update
docker-compose exec app composer require package/name

# NPM (build frontend)
docker-compose exec app npm install
docker-compose exec app npm run build
```

### Accès aux bases de données

#### PostgreSQL

```bash
# Accès via psql
docker-compose exec postgres psql -U bsissa -d bsissa

# Backup
docker-compose exec postgres pg_dump -U bsissa bsissa > backup.sql

# Restore
docker-compose exec -T postgres psql -U bsissa bsissa < backup.sql
```

#### Redis

```bash
# Accès via redis-cli
docker-compose exec redis redis-cli

# Vider le cache
docker-compose exec redis redis-cli FLUSHALL
```

### Accès shell

```bash
# Shell dans le conteneur app
docker-compose exec app sh

# Shell en tant que root
docker-compose exec -u root app sh

# Shell PostgreSQL
docker-compose exec postgres sh
```

## Environnements

### Développement

Fichier `docker-compose.override.yml` (créez-le) :

```yaml
version: '3.8'

services:
  app:
    environment:
      - APP_ENV=local
      - APP_DEBUG=true
    volumes:
      # Hot reload pour le développement
      - ./:/var/www/html:cached

  # Ajouter MailHog pour tester les emails
  mailhog:
    image: mailhog/mailhog:latest
    container_name: bsissa-mailhog
    ports:
      - "1025:1025"  # SMTP
      - "8025:8025"  # Web UI
    networks:
      - bsissa-network
```

Accéder à MailHog : http://localhost:8025

### Production

Pour la production, utilisez un fichier `docker-compose.prod.yml` :

```yaml
version: '3.8'

services:
  app:
    environment:
      - APP_ENV=production
      - APP_DEBUG=false
    restart: always
    # Ne pas monter le volume en production
    # volumes: []

  postgres:
    restart: always

  redis:
    restart: always
    command: redis-server --appendonly yes --requirepass ${REDIS_PASSWORD}
```

Démarrer en production :

```bash
docker-compose -f docker-compose.yml -f docker-compose.prod.yml up -d
```

## Optimisations

### 1. Build optimisé

Pour un build plus rapide :

```bash
# Build avec cache
docker-compose build --parallel

# Build sans cache (clean build)
docker-compose build --no-cache
```

### 2. Ressources

Limiter les ressources dans `docker-compose.yml` :

```yaml
services:
  app:
    deploy:
      resources:
        limits:
          cpus: '2'
          memory: 2G
        reservations:
          cpus: '0.5'
          memory: 512M
```

### 3. Multi-stage build

Le Dockerfile utilise déjà un multi-stage build pour optimiser la taille de l'image.

Taille approximative de l'image finale : ~150-200 MB

## Monitoring et debugging

### Health checks

Tous les services ont des health checks configurés :

```bash
# Vérifier l'état de santé
docker-compose ps

# App health check endpoint
curl http://localhost:8000/health
```

### Logs

```bash
# Tous les logs
docker-compose logs -f

# Logs spécifiques
docker-compose logs -f app
docker-compose logs -f postgres
docker-compose logs -f queue-worker

# Dernières 100 lignes
docker-compose logs --tail=100 app

# Suivre les logs depuis un timestamp
docker-compose logs --since 2024-01-01T00:00:00 app
```

### Métriques

Pour ajouter du monitoring, ajoutez Prometheus et Grafana :

```yaml
# Dans docker-compose.monitoring.yml
services:
  prometheus:
    image: prom/prometheus:latest
    volumes:
      - ./docker/prometheus:/etc/prometheus
    ports:
      - "9090:9090"

  grafana:
    image: grafana/grafana:latest
    ports:
      - "3000:3000"
    environment:
      - GF_SECURITY_ADMIN_PASSWORD=admin
```

## Troubleshooting

### Problème : Les migrations ne s'exécutent pas

```bash
# Vérifier que PostgreSQL est prêt
docker-compose exec postgres pg_isready

# Exécuter manuellement
docker-compose exec app php artisan migrate --force
```

### Problème : Permission denied sur storage/

```bash
# Corriger les permissions
docker-compose exec -u root app chown -R appuser:appgroup /var/www/html/storage
docker-compose exec -u root app chmod -R 775 /var/www/html/storage
```

### Problème : L'application ne démarre pas

```bash
# Vérifier les logs
docker-compose logs app

# Vérifier la configuration
docker-compose config

# Reconstruire l'image
docker-compose build --no-cache app
docker-compose up -d app
```

### Problème : Erreur de connexion à PostgreSQL

```bash
# Vérifier que PostgreSQL est accessible
docker-compose exec app ping postgres

# Vérifier les variables d'environnement
docker-compose exec app env | grep DB_
```

### Problème : Assets non compilés

```bash
# Rebuild des assets
docker-compose build --no-cache app

# Ou manuellement
docker-compose exec app npm install
docker-compose exec app npm run build
```

## Backup et restauration

### Backup complet

```bash
#!/bin/bash
# backup.sh

BACKUP_DIR="./backups/$(date +%Y%m%d_%H%M%S)"
mkdir -p $BACKUP_DIR

# Backup PostgreSQL
docker-compose exec postgres pg_dump -U bsissa bsissa > $BACKUP_DIR/database.sql

# Backup storage
docker cp bsissa-app:/var/www/html/storage $BACKUP_DIR/storage

# Backup .env
cp .env $BACKUP_DIR/.env

echo "Backup créé dans $BACKUP_DIR"
```

### Restauration

```bash
#!/bin/bash
# restore.sh

BACKUP_DIR=$1

# Restore PostgreSQL
docker-compose exec -T postgres psql -U bsissa bsissa < $BACKUP_DIR/database.sql

# Restore storage
docker cp $BACKUP_DIR/storage/. bsissa-app:/var/www/html/storage

# Restore .env (vérifier avant d'écraser)
cp $BACKUP_DIR/.env .env.restored

echo "Restauration terminée"
```

## Mise à jour

### Mise à jour de l'application

```bash
# 1. Pull les dernières modifications
git pull origin main

# 2. Rebuild l'image
docker-compose build app

# 3. Redémarrer avec les nouvelles images
docker-compose up -d

# 4. Exécuter les migrations
docker-compose exec app php artisan migrate --force

# 5. Clear cache
docker-compose exec app php artisan optimize:clear
```

### Mise à jour des dépendances

```bash
# Composer
docker-compose exec app composer update

# NPM
docker-compose exec app npm update
docker-compose exec app npm run build

# Rebuild l'image
docker-compose build app
docker-compose up -d
```

## Sécurité

### Bonnes pratiques

1. **Ne jamais commiter le fichier .env**
2. **Utiliser des mots de passe forts**
3. **Limiter l'exposition des ports**
4. **Utiliser HTTPS en production** (avec un reverse proxy comme Traefik ou Nginx Proxy Manager)
5. **Mettre à jour régulièrement les images**

### Scan de sécurité

```bash
# Scan avec Trivy
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
  aquasec/trivy image bsissa-app

# Scan avec Snyk
snyk container test bsissa-app
```

## Support

Pour plus d'informations :

- [Documentation Docker](https://docs.docker.com/)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [Laravel Documentation](https://laravel.com/docs)

## Changelog Docker

### Version 1.0

- ✅ Multi-stage build pour optimisation
- ✅ Nginx + PHP-FPM dans un seul conteneur
- ✅ Support PostgreSQL et MySQL
- ✅ Redis pour cache et sessions
- ✅ Queue worker et scheduler
- ✅ Health checks pour tous les services
- ✅ Scripts d'entrypoint automatisés
- ✅ Configuration optimisée pour production
