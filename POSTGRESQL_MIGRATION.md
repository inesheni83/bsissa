# Migration vers PostgreSQL

Ce guide explique comment migrer l'application Bsissa de MySQL vers PostgreSQL.

## Prérequis

1. **PostgreSQL installé** (version 14 ou supérieure recommandée)
2. **Extension PHP pdo_pgsql** installée
3. **Accès à un serveur PostgreSQL**

## Étapes de migration

### 1. Créer la base de données PostgreSQL

```sql
CREATE DATABASE bsissa;
CREATE USER bsissa_user WITH ENCRYPTED PASSWORD 'votre_mot_de_passe';
GRANT ALL PRIVILEGES ON DATABASE bsissa TO bsissa_user;

-- Se connecter à la base de données
\c bsissa

-- Donner les privilèges sur le schéma public
GRANT ALL ON SCHEMA public TO bsissa_user;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO bsissa_user;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO bsissa_user;
```

### 2. Configurer Laravel pour PostgreSQL

Mettre à jour le fichier `.env` :

```env
DB_CONNECTION=pgsql
DB_HOST=127.0.0.1
DB_PORT=5432
DB_DATABASE=bsissa
DB_USERNAME=bsissa_user
DB_PASSWORD=votre_mot_de_passe
DB_CHARSET=utf8
```

### 3. Vérifier l'extension PHP

Assurez-vous que l'extension PostgreSQL est activée dans votre `php.ini` :

```ini
extension=pdo_pgsql
extension=pgsql
```

Pour vérifier :
```bash
php -m | grep pgsql
```

### 4. Exécuter les migrations

```bash
# Effacer le cache de configuration
php artisan config:clear

# Exécuter les migrations
php artisan migrate:fresh --seed
```

## Différences entre MySQL et PostgreSQL

### Types de données modifiés

Les migrations ont été adaptées pour être compatibles avec PostgreSQL :

1. **ENUM remplacé par VARCHAR avec CHECK constraint**
   - `users.role` : VARCHAR(20) avec CHECK
   - `product_weight_variants.weight_unit` : VARCHAR(10) avec CHECK
   - `delivery_fees.status` : VARCHAR(20) avec CHECK

2. **UNSIGNED remplacé par CHECK constraint**
   - `unsigned()` n'existe pas en PostgreSQL
   - Remplacé par des contraintes CHECK pour garantir des valeurs positives

### Fonctionnalités spécifiques

#### 1. Recherche Full-Text
PostgreSQL offre une meilleure recherche full-text que MySQL :

```php
// Exemple de recherche full-text en PostgreSQL
Product::whereRaw("to_tsvector('french', name) @@ to_tsquery('french', ?)", [$searchTerm])
    ->get();
```

#### 2. JSON/JSONB
PostgreSQL gère mieux les colonnes JSON avec le type `jsonb` :

```php
$table->jsonb('metadata')->nullable();
```

#### 3. Arrays natifs
PostgreSQL supporte les arrays natifs :

```php
$table->text('tags')->nullable(); // Pour compatibilité
// Ou avec array natif :
// SELECT ARRAY['tag1', 'tag2'] as tags;
```

## Migration des données existantes

Si vous avez déjà des données dans MySQL et souhaitez les migrer :

### Option 1 : Export/Import manuel

```bash
# 1. Exporter depuis MySQL
mysqldump -u root -p bsissa > bsissa_mysql.sql

# 2. Convertir avec pgloader
pgloader mysql://root:password@localhost/bsissa postgresql://bsissa_user:password@localhost/bsissa
```

### Option 2 : Utiliser pgloader (recommandé)

Installation de pgloader :
```bash
# Ubuntu/Debian
sudo apt-get install pgloader

# macOS
brew install pgloader

# Windows
# Télécharger depuis https://github.com/dimitri/pgloader/releases
```

Créer un fichier `migration.load` :
```
LOAD DATABASE
    FROM mysql://root:ordiges@localhost/bsissa
    INTO postgresql://bsissa_user:password@localhost/bsissa

WITH include drop, create tables, create indexes, reset sequences

SET maintenance_work_mem to '128MB',
    work_mem to '12MB'

CAST type datetime to timestamptz
     drop default drop not null using zero-dates-to-null,
     type date drop not null drop default using zero-dates-to-null;
```

Exécuter :
```bash
pgloader migration.load
```

## Optimisations PostgreSQL

### 1. Indexes

Les index ont été conservés, mais PostgreSQL offre plus d'options :

```php
// Index GiST pour recherche full-text
DB::statement('CREATE INDEX products_name_search_idx ON products USING gin(to_tsvector(\'french\', name))');

// Index partiel
DB::statement('CREATE INDEX active_products_idx ON products (id) WHERE deleted_at IS NULL');
```

### 2. Configuration PostgreSQL

Optimisations recommandées dans `postgresql.conf` :

```conf
shared_buffers = 256MB
effective_cache_size = 1GB
maintenance_work_mem = 64MB
checkpoint_completion_target = 0.9
wal_buffers = 16MB
default_statistics_target = 100
random_page_cost = 1.1
effective_io_concurrency = 200
work_mem = 4MB
min_wal_size = 1GB
max_wal_size = 4GB
```

## Tests après migration

Vérifier que tout fonctionne :

```bash
# Tester la connexion
php artisan tinker
>>> DB::connection()->getPdo();

# Vérifier les tables
php artisan db:show

# Exécuter les tests
php artisan test

# Vérifier les seeders
php artisan db:seed --class=DatabaseSeeder
```

## Rollback vers MySQL

Si nécessaire, pour revenir à MySQL :

1. Restaurer le fichier `.env` avec les anciennes valeurs MySQL
2. Exécuter `php artisan config:clear`
3. Exécuter `php artisan migrate:fresh --seed`

## Problèmes courants

### 1. Erreur "permission denied for schema public"

```sql
GRANT ALL ON SCHEMA public TO bsissa_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO bsissa_user;
```

### 2. Erreur "SQLSTATE[42P01]: Undefined table"

```bash
php artisan migrate:fresh
```

### 3. Problème de séquences

```sql
SELECT setval('users_id_seq', (SELECT MAX(id) FROM users));
```

## Support et documentation

- [Documentation PostgreSQL](https://www.postgresql.org/docs/)
- [Laravel avec PostgreSQL](https://laravel.com/docs/11.x/database#postgresql-configuration)
- [pgloader Documentation](https://pgloader.readthedocs.io/)
