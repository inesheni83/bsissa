# Docker - Bsissa 🐳

Application Laravel Bsissa conteneurisée avec Docker.

## Démarrage rapide

### 1. Installation

```bash
# Cloner le projet
git clone <repository-url>
cd bsissa

# Créer le fichier .env
cp .env.docker .env

# Éditer .env et configurer les mots de passe
nano .env
```

### 2. Build et démarrage

#### Avec Make (recommandé)

```bash
# Afficher toutes les commandes disponibles
make help

# Installation complète
make install

# Démarrer
make up

# Voir les logs
make logs
```

#### Sans Make

```bash
# Build
docker-compose build

# Démarrer
docker-compose up -d

# Initialisation
docker-compose exec app php artisan key:generate
docker-compose exec app php artisan migrate --force
docker-compose exec app php artisan storage:link
```

### 3. Accès

- **Application** : http://localhost:8000
- **Health Check** : http://localhost:8000/health
- **PostgreSQL** : localhost:5432
- **Redis** : localhost:6379

## Commandes utiles

| Commande | Description |
|----------|-------------|
| `make up` | Démarrer les services |
| `make down` | Arrêter les services |
| `make restart` | Redémarrer les services |
| `make logs` | Voir les logs |
| `make shell` | Accéder au shell |
| `make migrate` | Exécuter les migrations |
| `make fresh` | Reset DB + seed |
| `make test` | Exécuter les tests |
| `make backup` | Backup de la DB |
| `make update` | Mettre à jour l'application |

Pour voir toutes les commandes : `make help`

## Architecture

```
Services Docker :
├── app (Laravel + Nginx + PHP-FPM) - Port 8000
├── postgres (PostgreSQL 16) - Port 5432
├── redis (Redis 7) - Port 6379
├── queue-worker (Laravel Queue)
└── scheduler (Laravel Scheduler)
```

## Stack technique

- **PHP** : 8.3 (Alpine)
- **Nginx** : Latest (Alpine)
- **PostgreSQL** : 16 (Alpine)
- **Redis** : 7 (Alpine)
- **Node** : 20 (Alpine, build stage only)

## Volumes persistants

- `postgres-data` : Données PostgreSQL
- `redis-data` : Données Redis
- `./storage` : Fichiers uploadés
- `./bootstrap/cache` : Cache Laravel

## Variables d'environnement

Principales variables dans `.env` :

```env
# Application
APP_ENV=production
APP_DEBUG=false
APP_KEY=<généré automatiquement>
APP_PORT=8000

# Database
DB_CONNECTION=pgsql
DB_HOST=postgres
DB_DATABASE=bsissa
DB_USERNAME=bsissa
DB_PASSWORD=<votre_password>

# Cache
CACHE_DRIVER=redis
SESSION_DRIVER=redis
QUEUE_CONNECTION=redis

# Redis
REDIS_HOST=redis
REDIS_PORT=6379

# Docker
RUN_MIGRATIONS=true
RUN_SEEDERS=false
```

## Développement

Pour le développement local, créez `docker-compose.override.yml` :

```yaml
version: '3.8'

services:
  app:
    environment:
      - APP_ENV=local
      - APP_DEBUG=true
    volumes:
      - ./:/var/www/html:cached
```

## Production

### Optimisations

```bash
# Cache de configuration
make optimize

# Limiter les ressources
# Éditez docker-compose.yml et ajoutez :
deploy:
  resources:
    limits:
      cpus: '2'
      memory: 2G
```

### HTTPS

Utilisez un reverse proxy (Traefik, Nginx Proxy Manager, etc.)

Exemple avec Traefik labels dans `docker-compose.yml` :

```yaml
services:
  app:
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.bsissa.rule=Host(`bsissa.com`)"
      - "traefik.http.routers.bsissa.entrypoints=websecure"
      - "traefik.http.routers.bsissa.tls.certresolver=letsencrypt"
```

## Maintenance

### Backup

```bash
# Backup automatique
make backup

# Backup manuel
docker-compose exec postgres pg_dump -U bsissa bsissa > backup.sql
```

### Restauration

```bash
make restore FILE=backups/backup_20240101_120000.sql
```

### Mise à jour

```bash
# Tout en une commande
make update

# Ou étape par étape
git pull origin main
docker-compose build app
docker-compose up -d
docker-compose exec app php artisan migrate --force
```

### Logs

```bash
# Tous les logs
make logs

# Logs d'un service
make logs-app
make logs-db

# Logs personnalisés
docker-compose logs --tail=100 -f app
docker-compose logs --since 2024-01-01T00:00:00 app
```

## Troubleshooting

### L'application ne démarre pas

```bash
# Vérifier les logs
make logs-app

# Rebuild from scratch
make down
docker-compose build --no-cache
make up
```

### Erreur de permissions

```bash
make shell-root
chown -R appuser:appgroup /var/www/html/storage
chmod -R 775 /var/www/html/storage
exit
```

### Erreur de connexion DB

```bash
# Vérifier que PostgreSQL est prêt
docker-compose exec postgres pg_isready

# Vérifier les variables
docker-compose exec app env | grep DB_
```

### Nettoyer tout

```bash
# Arrêter et supprimer les volumes
make clean

# Nettoyer Docker complètement
make prune
```

## Tests

```bash
# Tests unitaires
make test

# Tests avec coverage
make test-coverage

# Tests spécifiques
docker-compose exec app php artisan test --filter=UserTest
```

## Monitoring

### Health Check

```bash
# Endpoint HTTP
curl http://localhost:8000/health

# Via Make
make health
```

### Statistiques

```bash
# Stats en temps réel
make stats

# État des conteneurs
docker-compose ps
make ps
```

## Sécurité

### Bonnes pratiques

1. ✅ Ne jamais commiter `.env`
2. ✅ Utiliser des mots de passe forts
3. ✅ Mettre à jour régulièrement les images
4. ✅ Limiter l'exposition des ports en production
5. ✅ Utiliser HTTPS avec un reverse proxy

### Scan de vulnérabilités

```bash
# Avec Trivy
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
  aquasec/trivy image bsissa-app
```

## Support

- **Documentation complète** : [DOCKER_GUIDE.md](./DOCKER_GUIDE.md)
- **Issues** : Créer une issue sur le repository
- **Docker Docs** : https://docs.docker.com/

## Licence

Voir le fichier LICENSE du projet principal.

---

**Note** : Pour plus de détails, consultez [DOCKER_GUIDE.md](./DOCKER_GUIDE.md)
