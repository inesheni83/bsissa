# Étape 1: Build des assets frontend
FROM node:20-alpine AS node-builder

WORKDIR /app

# Copier les fichiers de configuration npm
COPY package*.json ./
COPY vite.config.ts ./
COPY tsconfig.json ./

# Installer les dépendances
RUN npm ci

# Copier le code source
COPY resources ./resources
COPY public ./public

# Build des assets
RUN npm run build

# Étape 2: Image PHP pour production
FROM php:8.3-fpm-alpine

# Arguments
ARG USER_ID=1000
ARG GROUP_ID=1000

# Installer les dépendances système
RUN apk add --no-cache \
    curl \
    git \
    zip \
    unzip \
    libpng-dev \
    libjpeg-turbo-dev \
    freetype-dev \
    libzip-dev \
    postgresql-dev \
    mysql-client \
    postgresql-client \
    nginx \
    supervisor \
    bash

# Installer les extensions PHP requises
RUN docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j$(nproc) \
        pdo \
        pdo_mysql \
        pdo_pgsql \
        pgsql \
        gd \
        zip \
        bcmath \
        opcache

# Installer Redis extension
RUN apk add --no-cache --virtual .build-deps $PHPIZE_DEPS \
    && pecl install redis \
    && docker-php-ext-enable redis \
    && apk del .build-deps

# Installer Composer
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# Configuration PHP
COPY docker/php/php.ini /usr/local/etc/php/conf.d/custom.ini
COPY docker/php/opcache.ini /usr/local/etc/php/conf.d/opcache.ini

# Configuration Nginx
COPY docker/nginx/nginx.conf /etc/nginx/nginx.conf
COPY docker/nginx/default.conf /etc/nginx/http.d/default.conf

# Configuration Supervisor
COPY docker/supervisor/supervisord.conf /etc/supervisor/conf.d/supervisord.conf

# Créer l'utilisateur et le groupe
RUN addgroup -g ${GROUP_ID} -S appgroup && \
    adduser -u ${USER_ID} -S appuser -G appgroup

# Créer les répertoires nécessaires
RUN mkdir -p /var/www/html/storage /var/www/html/bootstrap/cache \
    && chown -R appuser:appgroup /var/www/html \
    && chmod -R 775 /var/www/html/storage /var/www/html/bootstrap/cache

WORKDIR /var/www/html

# Copier les fichiers de l'application
COPY --chown=appuser:appgroup . .

# Copier les assets buildés depuis node-builder
COPY --from=node-builder --chown=appuser:appgroup /app/public/build ./public/build

# Installer les dépendances PHP
RUN composer install --no-dev --optimize-autoloader --no-interaction

# Générer la clé d'application si elle n'existe pas
RUN if [ ! -f .env ]; then cp .env.example .env; fi

# Permissions finales
RUN chown -R appuser:appgroup /var/www/html \
    && chmod -R 775 storage bootstrap/cache \
    && chmod +x docker/entrypoint.sh

# Exposer le port
EXPOSE 80

# Script d'entrée
ENTRYPOINT ["docker/entrypoint.sh"]

# Démarrer Supervisor
CMD ["/usr/bin/supervisord", "-c", "/etc/supervisor/conf.d/supervisord.conf"]
