#!/bin/bash

# Script de migration MySQL vers PostgreSQL pour Bsissa
# Usage: ./migrate-to-postgresql.sh

set -e

echo "========================================="
echo "Migration Bsissa vers PostgreSQL"
echo "========================================="
echo ""

# Couleurs
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Vérifier si PostgreSQL est installé
echo -e "${YELLOW}1. Vérification de PostgreSQL...${NC}"
if ! command -v psql &> /dev/null; then
    echo -e "${RED}PostgreSQL n'est pas installé. Veuillez l'installer avant de continuer.${NC}"
    echo "Installation:"
    echo "  - Ubuntu/Debian: sudo apt-get install postgresql postgresql-contrib"
    echo "  - macOS: brew install postgresql@14"
    echo "  - Windows: Télécharger depuis https://www.postgresql.org/download/windows/"
    exit 1
fi
echo -e "${GREEN}✓ PostgreSQL est installé${NC}"
echo ""

# Vérifier l'extension PHP pdo_pgsql
echo -e "${YELLOW}2. Vérification de l'extension PHP pdo_pgsql...${NC}"
if ! php -m | grep -q pdo_pgsql; then
    echo -e "${RED}L'extension PHP pdo_pgsql n'est pas installée.${NC}"
    echo "Installation:"
    echo "  - Ubuntu/Debian: sudo apt-get install php-pgsql"
    echo "  - macOS: Inclus avec PHP via Homebrew"
    echo "  - Windows: Décommenter extension=pdo_pgsql dans php.ini"
    exit 1
fi
echo -e "${GREEN}✓ Extension pdo_pgsql installée${NC}"
echo ""

# Demander les informations de connexion PostgreSQL
echo -e "${YELLOW}3. Configuration PostgreSQL${NC}"
read -p "Hôte PostgreSQL [127.0.0.1]: " PG_HOST
PG_HOST=${PG_HOST:-127.0.0.1}

read -p "Port PostgreSQL [5432]: " PG_PORT
PG_PORT=${PG_PORT:-5432}

read -p "Nom de la base de données [bsissa]: " PG_DATABASE
PG_DATABASE=${PG_DATABASE:-bsissa}

read -p "Nom d'utilisateur PostgreSQL [bsissa_user]: " PG_USERNAME
PG_USERNAME=${PG_USERNAME:-bsissa_user}

read -sp "Mot de passe PostgreSQL: " PG_PASSWORD
echo ""
echo ""

# Sauvegarder l'ancien .env
echo -e "${YELLOW}4. Sauvegarde de la configuration actuelle...${NC}"
if [ -f .env ]; then
    cp .env .env.mysql.backup
    echo -e "${GREEN}✓ Sauvegarde créée: .env.mysql.backup${NC}"
fi
echo ""

# Créer le nouveau fichier .env pour PostgreSQL
echo -e "${YELLOW}5. Création du nouveau fichier .env pour PostgreSQL...${NC}"
if [ -f .env.pgsql.example ]; then
    cp .env.pgsql.example .env

    # Remplacer les valeurs
    sed -i.bak "s/DB_HOST=.*/DB_HOST=$PG_HOST/" .env
    sed -i.bak "s/DB_PORT=.*/DB_PORT=$PG_PORT/" .env
    sed -i.bak "s/DB_DATABASE=.*/DB_DATABASE=$PG_DATABASE/" .env
    sed -i.bak "s/DB_USERNAME=.*/DB_USERNAME=$PG_USERNAME/" .env
    sed -i.bak "s/DB_PASSWORD=.*/DB_PASSWORD=$PG_PASSWORD/" .env

    rm .env.bak 2>/dev/null || true

    echo -e "${GREEN}✓ Fichier .env mis à jour${NC}"
else
    echo -e "${RED}Fichier .env.pgsql.example non trouvé${NC}"
    exit 1
fi
echo ""

# Créer la base de données PostgreSQL
echo -e "${YELLOW}6. Création de la base de données PostgreSQL...${NC}"
echo "Vous devrez peut-être entrer le mot de passe de l'administrateur PostgreSQL..."

PGPASSWORD=$PG_PASSWORD psql -h $PG_HOST -p $PG_PORT -U postgres <<EOF
-- Créer l'utilisateur s'il n'existe pas
DO \$\$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_user WHERE usename = '$PG_USERNAME') THEN
        CREATE USER $PG_USERNAME WITH ENCRYPTED PASSWORD '$PG_PASSWORD';
    END IF;
END
\$\$;

-- Créer la base de données si elle n'existe pas
SELECT 'CREATE DATABASE $PG_DATABASE OWNER $PG_USERNAME'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$PG_DATABASE')\gexec

-- Se connecter à la base de données
\c $PG_DATABASE

-- Donner les privilèges
GRANT ALL ON SCHEMA public TO $PG_USERNAME;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO $PG_USERNAME;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO $PG_USERNAME;

\q
EOF

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Base de données PostgreSQL créée${NC}"
else
    echo -e "${RED}Erreur lors de la création de la base de données${NC}"
    echo "Tentez de créer manuellement la base de données avec:"
    echo "sudo -u postgres psql"
    exit 1
fi
echo ""

# Nettoyer le cache Laravel
echo -e "${YELLOW}7. Nettoyage du cache Laravel...${NC}"
php artisan config:clear
php artisan cache:clear
echo -e "${GREEN}✓ Cache nettoyé${NC}"
echo ""

# Exécuter les migrations
echo -e "${YELLOW}8. Exécution des migrations...${NC}"
read -p "Voulez-vous exécuter 'php artisan migrate:fresh --seed' ? (y/n): " RUN_MIGRATIONS

if [ "$RUN_MIGRATIONS" = "y" ] || [ "$RUN_MIGRATIONS" = "Y" ]; then
    php artisan migrate:fresh --seed

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Migrations exécutées avec succès${NC}"
    else
        echo -e "${RED}Erreur lors de l'exécution des migrations${NC}"
        echo "Vérifiez les logs pour plus de détails"
        exit 1
    fi
else
    echo -e "${YELLOW}Migrations non exécutées. Vous pouvez les lancer manuellement avec:${NC}"
    echo "  php artisan migrate:fresh --seed"
fi
echo ""

# Tests de connexion
echo -e "${YELLOW}9. Test de connexion à PostgreSQL...${NC}"
php artisan tinker --execute="echo 'Connected to: ' . DB::connection()->getDatabaseName() . PHP_EOL;"

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Connexion réussie${NC}"
else
    echo -e "${RED}Erreur de connexion${NC}"
    exit 1
fi
echo ""

echo "========================================="
echo -e "${GREEN}Migration terminée avec succès !${NC}"
echo "========================================="
echo ""
echo "Prochaines étapes:"
echo "  1. Vérifiez que l'application fonctionne correctement"
echo "  2. Testez les fonctionnalités principales"
echo "  3. En cas de problème, restaurez .env.mysql.backup"
echo ""
echo "Pour revenir à MySQL:"
echo "  cp .env.mysql.backup .env"
echo "  php artisan config:clear"
echo "  php artisan migrate:fresh --seed"
echo ""
