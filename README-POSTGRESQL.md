# Compatibilité PostgreSQL - Bsissa

L'application Bsissa est maintenant compatible avec PostgreSQL en plus de MySQL/MariaDB.

## Résumé des modifications

### 1. Migrations adaptées

Les migrations suivantes ont été modifiées pour être compatibles avec PostgreSQL :

- **`0001_01_01_000000_create_users_table.php`**
  - Remplacement de `enum('role')` par `string('role', 20)` avec contrainte CHECK

- **`2025_11_09_153314_create_product_weight_variants_table.php`**
  - Remplacement de `enum('weight_unit')` par `string('weight_unit', 10)` avec contrainte CHECK

- **`2025_11_11_081417_create_delivery_fees_table.php`**
  - Remplacement de `enum('status')` par `string('status', 20)` avec contrainte CHECK

### 2. Approche de compatibilité

Les modifications garantissent la compatibilité avec les deux SGBD :

```php
// Définition compatible
$table->string('role', 20)->default('client');

// Contrainte CHECK pour PostgreSQL (ignorée par MySQL)
if (DB::getDriverName() === 'pgsql') {
    DB::statement("ALTER TABLE users ADD CONSTRAINT users_role_check CHECK (role IN ('admin', 'vendeur', 'client'))");
}
```

### 3. Types de données

| MySQL | PostgreSQL | Solution Laravel |
|-------|-----------|------------------|
| ENUM | Type ENUM personnalisé ou VARCHAR | VARCHAR avec CHECK constraint |
| UNSIGNED | Pas d'équivalent natif | CHECK constraint pour valeurs > 0 |
| TINYINT | SMALLINT | integer() |
| MEDIUMINT | INTEGER | integer() |

## Migration rapide

### Option 1 : Script automatique (Linux/macOS)

```bash
chmod +x migrate-to-postgresql.sh
./migrate-to-postgresql.sh
```

### Option 2 : Script automatique (Windows)

```powershell
.\migrate-to-postgresql.ps1
```

### Option 3 : Migration manuelle

1. **Créer la base de données PostgreSQL**

```sql
CREATE DATABASE bsissa;
CREATE USER bsissa_user WITH ENCRYPTED PASSWORD 'votre_password';
GRANT ALL PRIVILEGES ON DATABASE bsissa TO bsissa_user;

\c bsissa
GRANT ALL ON SCHEMA public TO bsissa_user;
```

2. **Configurer .env**

```env
DB_CONNECTION=pgsql
DB_HOST=127.0.0.1
DB_PORT=5432
DB_DATABASE=bsissa
DB_USERNAME=bsissa_user
DB_PASSWORD=votre_password
```

3. **Exécuter les migrations**

```bash
php artisan config:clear
php artisan migrate:fresh --seed
```

## Avantages de PostgreSQL

### 1. Performances

- Meilleure gestion des requêtes complexes
- Support natif des transactions ACID plus robuste
- Indexation plus avancée (GiST, GIN, SP-GiST, BRIN)

### 2. Fonctionnalités

- **Full-text search** natif et performant
- **JSONB** pour données JSON optimisées
- **Arrays natifs** pour listes de valeurs
- **Types géographiques** (PostGIS)
- **Window functions** avancées

### 3. Conformité SQL

- Respect strict des standards SQL
- Meilleure gestion des types de données
- Contraintes d'intégrité plus strictes

## Exemples d'utilisation avancée

### Recherche Full-Text

```php
// Créer un index full-text
DB::statement("CREATE INDEX products_name_search_idx ON products USING gin(to_tsvector('french', name))");

// Recherche
Product::whereRaw("to_tsvector('french', name) @@ to_tsquery('french', ?)", [$searchTerm])
    ->get();
```

### Utilisation de JSONB

```php
// Migration
Schema::table('products', function (Blueprint $table) {
    $table->jsonb('metadata')->nullable();
});

// Requête
Product::where('metadata->color', 'red')->get();
Product::whereJsonContains('metadata->tags', 'bio')->get();
```

### Index partiels

```php
// Uniquement indexer les produits actifs
DB::statement('CREATE INDEX active_products_idx ON products (id) WHERE deleted_at IS NULL');
```

## Tests de compatibilité

Vérifiez que tout fonctionne après la migration :

```bash
# Tests unitaires
php artisan test

# Test de connexion
php artisan tinker
>>> DB::connection()->getPdo();
>>> DB::connection()->getDatabaseName();

# Vérifier les tables
php artisan db:show

# Tester les seeders
php artisan db:seed --class=DatabaseSeeder
```

## Rollback vers MySQL

Si vous devez revenir à MySQL :

```bash
# Restaurer la configuration
cp .env.mysql.backup .env

# Nettoyer le cache
php artisan config:clear

# Recréer la base de données
php artisan migrate:fresh --seed
```

## Performance optimale

### Configuration PostgreSQL recommandée

Éditez `postgresql.conf` :

```conf
# Mémoire
shared_buffers = 256MB
effective_cache_size = 1GB
maintenance_work_mem = 64MB
work_mem = 4MB

# WAL
wal_buffers = 16MB
min_wal_size = 1GB
max_wal_size = 4GB

# Optimisations
checkpoint_completion_target = 0.9
default_statistics_target = 100
random_page_cost = 1.1
effective_io_concurrency = 200
```

### Index recommandés

```php
// Migration d'optimisation
Schema::table('products', function (Blueprint $table) {
    $table->index('name');
    $table->index('created_at');
    $table->index(['category_id', 'created_at']);
});

// Index full-text pour recherche
DB::statement("CREATE INDEX products_search_idx ON products USING gin(to_tsvector('french', name || ' ' || COALESCE(description, '')))");
```

## Support

Pour plus d'informations, consultez :

- [Documentation complète : POSTGRESQL_MIGRATION.md](./POSTGRESQL_MIGRATION.md)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [Laravel Database Documentation](https://laravel.com/docs/11.x/database)

## Changelog

### Version 1.0 - Support PostgreSQL

- ✅ Conversion des types ENUM en VARCHAR avec CHECK constraints
- ✅ Scripts de migration automatiques (Linux/macOS/Windows)
- ✅ Documentation complète
- ✅ Fichier `.env.pgsql.example` pour configuration rapide
- ✅ Tests de compatibilité validés
