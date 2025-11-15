.PHONY: help build up down restart logs shell clean install migrate seed optimize test backup restore

# Couleurs pour l'affichage
GREEN  := \033[0;32m
YELLOW := \033[0;33m
RED    := \033[0;31m
NC     := \033[0m # No Color

help: ## Afficher l'aide
	@echo "$(GREEN)Bsissa - Commandes Docker disponibles$(NC)"
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "$(YELLOW)%-20s$(NC) %s\n", $$1, $$2}'

build: ## Build les images Docker
	@echo "$(GREEN)Building Docker images...$(NC)"
	docker-compose build --parallel

up: ## Démarrer tous les services
	@echo "$(GREEN)Starting services...$(NC)"
	docker-compose up -d
	@echo "$(GREEN)✓ Services started!$(NC)"
	@echo "$(YELLOW)Application: http://localhost:8000$(NC)"

down: ## Arrêter tous les services
	@echo "$(YELLOW)Stopping services...$(NC)"
	docker-compose down
	@echo "$(GREEN)✓ Services stopped$(NC)"

restart: down up ## Redémarrer tous les services

logs: ## Afficher les logs (Ctrl+C pour quitter)
	docker-compose logs -f

logs-app: ## Afficher les logs de l'application
	docker-compose logs -f app

logs-db: ## Afficher les logs de MySQL
	docker-compose logs -f mysql

ps: ## Afficher l'état des conteneurs
	docker-compose ps

shell: ## Accéder au shell du conteneur app
	docker-compose exec app sh

shell-root: ## Accéder au shell du conteneur app en root
	docker-compose exec -u root app sh

db-shell: ## Accéder au shell MySQL
	docker-compose exec mysql mysql -u bsissa -p bsissa

redis-cli: ## Accéder à Redis CLI
	docker-compose exec redis redis-cli

clean: ## Nettoyer les conteneurs et volumes (⚠️ supprime les données)
	@echo "$(RED)⚠️  This will remove all containers and volumes!$(NC)"
	@read -p "Are you sure? [y/N] " -n 1 -r; \
	echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		docker-compose down -v; \
		echo "$(GREEN)✓ Cleaned$(NC)"; \
	fi

install: build up ## Installation complète (build + start)
	@echo "$(GREEN)Running initial setup...$(NC)"
	docker-compose exec app php artisan key:generate
	docker-compose exec app php artisan storage:link
	@echo "$(GREEN)✓ Installation complete!$(NC)"

migrate: ## Exécuter les migrations
	@echo "$(GREEN)Running migrations...$(NC)"
	docker-compose exec app php artisan migrate --force
	@echo "$(GREEN)✓ Migrations completed$(NC)"

migrate-fresh: ## Réinitialiser et exécuter les migrations
	@echo "$(RED)⚠️  This will drop all tables!$(NC)"
	@read -p "Are you sure? [y/N] " -n 1 -r; \
	echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		docker-compose exec app php artisan migrate:fresh --force; \
		echo "$(GREEN)✓ Database reset$(NC)"; \
	fi

seed: ## Exécuter les seeders
	@echo "$(GREEN)Running seeders...$(NC)"
	docker-compose exec app php artisan db:seed --force
	@echo "$(GREEN)✓ Seeders completed$(NC)"

fresh: migrate-fresh seed ## Réinitialiser la DB et seeder

optimize: ## Optimiser l'application (cache)
	@echo "$(GREEN)Optimizing application...$(NC)"
	docker-compose exec app php artisan config:cache
	docker-compose exec app php artisan route:cache
	docker-compose exec app php artisan view:cache
	@echo "$(GREEN)✓ Application optimized$(NC)"

clear-cache: ## Nettoyer tous les caches
	@echo "$(GREEN)Clearing caches...$(NC)"
	docker-compose exec app php artisan config:clear
	docker-compose exec app php artisan cache:clear
	docker-compose exec app php artisan view:clear
	docker-compose exec app php artisan route:clear
	@echo "$(GREEN)✓ Caches cleared$(NC)"

composer-install: ## Installer les dépendances Composer
	docker-compose exec app composer install

composer-update: ## Mettre à jour les dépendances Composer
	docker-compose exec app composer update

npm-install: ## Installer les dépendances NPM
	docker-compose exec app npm install

npm-build: ## Build les assets frontend
	docker-compose exec app npm run build

npm-dev: ## Build les assets en mode dev
	docker-compose exec app npm run dev

test: ## Exécuter les tests
	docker-compose exec app php artisan test

test-coverage: ## Exécuter les tests avec coverage
	docker-compose exec app php artisan test --coverage

backup: ## Créer un backup de la base de données
	@mkdir -p backups
	@BACKUP_FILE=backups/backup_$$(date +%Y%m%d_%H%M%S).sql; \
	echo "$(GREEN)Creating backup to $$BACKUP_FILE...$(NC)"; \
	docker-compose exec mysql mysqldump -u bsissa -p$${DB_PASSWORD:-secret} bsissa > $$BACKUP_FILE; \
	echo "$(GREEN)✓ Backup created: $$BACKUP_FILE$(NC)"

restore: ## Restaurer un backup (usage: make restore FILE=backups/backup.sql)
	@if [ -z "$(FILE)" ]; then \
		echo "$(RED)Error: Please specify FILE=path/to/backup.sql$(NC)"; \
		exit 1; \
	fi
	@echo "$(YELLOW)Restoring from $(FILE)...$(NC)"
	docker-compose exec -T mysql mysql -u bsissa -p$${DB_PASSWORD:-secret} bsissa < $(FILE)
	@echo "$(GREEN)✓ Restore completed$(NC)"

update: ## Mettre à jour l'application (git pull + rebuild)
	@echo "$(GREEN)Updating application...$(NC)"
	git pull origin main
	docker-compose build app
	docker-compose up -d
	docker-compose exec app php artisan migrate --force
	docker-compose exec app php artisan optimize:clear
	@echo "$(GREEN)✓ Update completed$(NC)"

health: ## Vérifier l'état de santé de l'application
	@echo "$(GREEN)Checking application health...$(NC)"
	@curl -f http://localhost:8000/health || echo "$(RED)✗ Application is not healthy$(NC)"
	@echo ""
	@docker-compose ps

stats: ## Afficher les statistiques des conteneurs
	docker stats --no-stream

prune: ## Nettoyer les images et volumes non utilisés
	@echo "$(YELLOW)Cleaning unused Docker resources...$(NC)"
	docker system prune -af --volumes
	@echo "$(GREEN)✓ Cleanup completed$(NC)"

# Alias
start: up
stop: down
rebuild: build up
