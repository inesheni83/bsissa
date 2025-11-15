#!/bin/bash
set -e

echo "🚀 Starting Bsissa Application..."

# Déterminer le type de base de données
DB_DRIVER=${DB_CONNECTION:-mysql}

# Attendre que la base de données soit prête
if [ "$DB_DRIVER" = "mysql" ]; then
    echo "⏳ Waiting for MySQL..."
    until mysqladmin ping -h "${DB_HOST:-mysql}" -P "${DB_PORT:-3306}" -u "${DB_USERNAME:-bsissa}" -p"${DB_PASSWORD:-secret}" --silent; do
      echo "MySQL is unavailable - sleeping"
      sleep 2
    done
    echo "✅ MySQL is ready!"
elif [ "$DB_DRIVER" = "pgsql" ]; then
    echo "⏳ Waiting for PostgreSQL..."
    until pg_isready -h ${DB_HOST:-postgres} -p ${DB_PORT:-5432} -U ${DB_USERNAME:-bsissa}; do
      echo "PostgreSQL is unavailable - sleeping"
      sleep 2
    done
    echo "✅ PostgreSQL is ready!"
fi

# Attendre que Redis soit prêt
echo "⏳ Waiting for Redis..."
until redis-cli -h ${REDIS_HOST:-redis} -p ${REDIS_PORT:-6379} ping; do
  echo "Redis is unavailable - sleeping"
  sleep 2
done
echo "✅ Redis is ready!"

# Vérifier si .env existe, sinon copier .env.example
if [ ! -f .env ]; then
    echo "📝 Creating .env file from .env.example..."
    cp .env.example .env
fi

# Générer la clé d'application si elle n'existe pas
if ! grep -q "APP_KEY=base64:" .env; then
    echo "🔑 Generating application key..."
    php artisan key:generate --force
fi

# Créer les liens symboliques de stockage
if [ ! -L public/storage ]; then
    echo "🔗 Creating storage symbolic link..."
    php artisan storage:link
fi

# Nettoyer le cache
echo "🧹 Clearing cache..."
php artisan config:clear
php artisan cache:clear
php artisan view:clear
php artisan route:clear

# Optimisations pour la production
if [ "$APP_ENV" = "production" ]; then
    echo "⚡ Running production optimizations..."
    php artisan config:cache
    php artisan route:cache
    php artisan view:cache
fi

# Exécuter les migrations
if [ "${RUN_MIGRATIONS:-false}" = "true" ]; then
    echo "🗄️  Running database migrations..."
    php artisan migrate --force
fi

# Exécuter les seeders (uniquement en développement)
if [ "$APP_ENV" != "production" ] && [ "${RUN_SEEDERS:-false}" = "true" ]; then
    echo "🌱 Running database seeders..."
    php artisan db:seed --force
fi

# Permissions
echo "🔒 Setting permissions..."
chown -R appuser:appgroup /var/www/html/storage /var/www/html/bootstrap/cache
chmod -R 775 /var/www/html/storage /var/www/html/bootstrap/cache

echo "✨ Application is ready!"

# Exécuter la commande passée au conteneur
exec "$@"
