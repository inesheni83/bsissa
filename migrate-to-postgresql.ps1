# Script de migration MySQL vers PostgreSQL pour Bsissa (Windows PowerShell)
# Usage: .\migrate-to-postgresql.ps1

Write-Host "=========================================" -ForegroundColor Cyan
Write-Host "Migration Bsissa vers PostgreSQL" -ForegroundColor Cyan
Write-Host "=========================================" -ForegroundColor Cyan
Write-Host ""

# Vérifier si PostgreSQL est installé
Write-Host "1. Vérification de PostgreSQL..." -ForegroundColor Yellow
try {
    $null = Get-Command psql -ErrorAction Stop
    Write-Host "✓ PostgreSQL est installé" -ForegroundColor Green
} catch {
    Write-Host "✗ PostgreSQL n'est pas installé." -ForegroundColor Red
    Write-Host "Téléchargez-le depuis: https://www.postgresql.org/download/windows/" -ForegroundColor Yellow
    exit 1
}
Write-Host ""

# Vérifier l'extension PHP pdo_pgsql
Write-Host "2. Vérification de l'extension PHP pdo_pgsql..." -ForegroundColor Yellow
$phpModules = php -m
if ($phpModules -notcontains "pdo_pgsql") {
    Write-Host "✗ L'extension PHP pdo_pgsql n'est pas installée." -ForegroundColor Red
    Write-Host "Décommentez 'extension=pdo_pgsql' dans php.ini" -ForegroundColor Yellow
    exit 1
}
Write-Host "✓ Extension pdo_pgsql installée" -ForegroundColor Green
Write-Host ""

# Demander les informations de connexion PostgreSQL
Write-Host "3. Configuration PostgreSQL" -ForegroundColor Yellow
$PG_HOST = Read-Host "Hôte PostgreSQL [127.0.0.1]"
if ([string]::IsNullOrWhiteSpace($PG_HOST)) { $PG_HOST = "127.0.0.1" }

$PG_PORT = Read-Host "Port PostgreSQL [5432]"
if ([string]::IsNullOrWhiteSpace($PG_PORT)) { $PG_PORT = "5432" }

$PG_DATABASE = Read-Host "Nom de la base de données [bsissa]"
if ([string]::IsNullOrWhiteSpace($PG_DATABASE)) { $PG_DATABASE = "bsissa" }

$PG_USERNAME = Read-Host "Nom d'utilisateur PostgreSQL [bsissa_user]"
if ([string]::IsNullOrWhiteSpace($PG_USERNAME)) { $PG_USERNAME = "bsissa_user" }

$SecurePassword = Read-Host "Mot de passe PostgreSQL" -AsSecureString
$PG_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecurePassword))
Write-Host ""

# Sauvegarder l'ancien .env
Write-Host "4. Sauvegarde de la configuration actuelle..." -ForegroundColor Yellow
if (Test-Path ".env") {
    Copy-Item ".env" ".env.mysql.backup"
    Write-Host "✓ Sauvegarde créée: .env.mysql.backup" -ForegroundColor Green
}
Write-Host ""

# Créer le nouveau fichier .env pour PostgreSQL
Write-Host "5. Création du nouveau fichier .env pour PostgreSQL..." -ForegroundColor Yellow
if (Test-Path ".env.pgsql.example") {
    Copy-Item ".env.pgsql.example" ".env"

    # Remplacer les valeurs
    (Get-Content ".env") -replace "DB_HOST=.*", "DB_HOST=$PG_HOST" `
                         -replace "DB_PORT=.*", "DB_PORT=$PG_PORT" `
                         -replace "DB_DATABASE=.*", "DB_DATABASE=$PG_DATABASE" `
                         -replace "DB_USERNAME=.*", "DB_USERNAME=$PG_USERNAME" `
                         -replace "DB_PASSWORD=.*", "DB_PASSWORD=$PG_PASSWORD" | Set-Content ".env"

    Write-Host "✓ Fichier .env mis à jour" -ForegroundColor Green
} else {
    Write-Host "✗ Fichier .env.pgsql.example non trouvé" -ForegroundColor Red
    exit 1
}
Write-Host ""

# Créer la base de données PostgreSQL
Write-Host "6. Création de la base de données PostgreSQL..." -ForegroundColor Yellow
Write-Host "Vous devrez peut-être entrer le mot de passe de l'administrateur PostgreSQL..." -ForegroundColor Yellow

$env:PGPASSWORD = $PG_PASSWORD

$sqlScript = @"
-- Créer l'utilisateur s'il n'existe pas
DO `$`$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_user WHERE usename = '$PG_USERNAME') THEN
        CREATE USER $PG_USERNAME WITH ENCRYPTED PASSWORD '$PG_PASSWORD';
    END IF;
END
`$`$;

-- Créer la base de données si elle n'existe pas
SELECT 'CREATE DATABASE $PG_DATABASE OWNER $PG_USERNAME'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$PG_DATABASE')\gexec

-- Se connecter à la base de données
\c $PG_DATABASE

-- Donner les privilèges
GRANT ALL ON SCHEMA public TO $PG_USERNAME;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO $PG_USERNAME;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO $PG_USERNAME;
"@

$sqlScript | psql -h $PG_HOST -p $PG_PORT -U postgres

if ($LASTEXITCODE -eq 0) {
    Write-Host "✓ Base de données PostgreSQL créée" -ForegroundColor Green
} else {
    Write-Host "✗ Erreur lors de la création de la base de données" -ForegroundColor Red
    Write-Host "Tentez de créer manuellement la base de données" -ForegroundColor Yellow
    exit 1
}
Write-Host ""

# Nettoyer le cache Laravel
Write-Host "7. Nettoyage du cache Laravel..." -ForegroundColor Yellow
php artisan config:clear
php artisan cache:clear
Write-Host "✓ Cache nettoyé" -ForegroundColor Green
Write-Host ""

# Exécuter les migrations
Write-Host "8. Exécution des migrations..." -ForegroundColor Yellow
$runMigrations = Read-Host "Voulez-vous exécuter 'php artisan migrate:fresh --seed' ? (y/n)"

if ($runMigrations -eq "y" -or $runMigrations -eq "Y") {
    php artisan migrate:fresh --seed

    if ($LASTEXITCODE -eq 0) {
        Write-Host "✓ Migrations exécutées avec succès" -ForegroundColor Green
    } else {
        Write-Host "✗ Erreur lors de l'exécution des migrations" -ForegroundColor Red
        Write-Host "Vérifiez les logs pour plus de détails" -ForegroundColor Yellow
        exit 1
    }
} else {
    Write-Host "Migrations non exécutées. Vous pouvez les lancer manuellement avec:" -ForegroundColor Yellow
    Write-Host "  php artisan migrate:fresh --seed"
}
Write-Host ""

# Tests de connexion
Write-Host "9. Test de connexion à PostgreSQL..." -ForegroundColor Yellow
php artisan tinker --execute="echo 'Connected to: ' . DB::connection()->getDatabaseName() . PHP_EOL;"

if ($LASTEXITCODE -eq 0) {
    Write-Host "✓ Connexion réussie" -ForegroundColor Green
} else {
    Write-Host "✗ Erreur de connexion" -ForegroundColor Red
    exit 1
}
Write-Host ""

Write-Host "=========================================" -ForegroundColor Cyan
Write-Host "Migration terminée avec succès !" -ForegroundColor Green
Write-Host "=========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Prochaines étapes:"
Write-Host "  1. Vérifiez que l'application fonctionne correctement"
Write-Host "  2. Testez les fonctionnalités principales"
Write-Host "  3. En cas de problème, restaurez .env.mysql.backup"
Write-Host ""
Write-Host "Pour revenir à MySQL:"
Write-Host "  Copy-Item .env.mysql.backup .env"
Write-Host "  php artisan config:clear"
Write-Host "  php artisan migrate:fresh --seed"
Write-Host ""
