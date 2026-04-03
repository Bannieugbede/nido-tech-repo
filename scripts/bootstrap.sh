#!/usr/bin/env bash

set -e

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo " NIDOL — Full Stack Dev Bootstrap"
echo " Moodle LMS + Next.js Public Website"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# ── Prerequisites ──────────────────────────────────────────────────────────────
if ! command -v docker &> /dev/null; then
  echo "❌ Docker not found. Install Docker Desktop: https://www.docker.com/products/docker-desktop/"
  exit 1
fi

if ! docker compose version &> /dev/null; then
  echo "❌ Docker Compose v2 required."
  exit 1
fi

if ! command -v git &> /dev/null; then
  echo "❌ Git not found. Install Git: https://git-scm.com/"
  exit 1
fi

# ── .env ──────────────────────────────────────────────────────────────────────
if [ ! -f ".env" ]; then
  echo "→ Creating .env from template..."
  cp .env.example .env
  echo ""
  echo "  ⚠  IMPORTANT: Edit .env and fill in:"
  echo "     BITBUCKET_REPO         = your-workspace/nidol-website"
  echo "     BITBUCKET_TOKEN         = your-bitbucket-access-token"
  echo ""
  echo "  Get an App Password at:"
  echo "  https://bitbucket.org/account/settings/app-passwords/"
  echo ""
  read -p "  Press ENTER after editing .env to continue..." _
else
  echo "✓ .env already exists."
fi

# Validate Bitbucket vars are set
set -a; source .env; set +a

if [ -z "$BITBUCKET_REPO" ] || [ "$BITBUCKET_REPO" = "your-workspace/nidol-website" ]; then
  echo "❌ BITBUCKET_REPO is not set in .env. Please edit it and run 'make setup' again."
  exit 1
fi

if [ -z "$BITBUCKET_TOKEN" ] || [ "$BITBUCKET_TOKEN" = "your-repository-access-token" ]; then
  echo "❌ BITBUCKET_TOKEN is not set in .env. Please edit it and run 'make setup' again."
  exit 1
fi

# ── Clone Moodle core ─────────────────────────────────────────────────────────
if [ ! -f "moodle/version.php" ]; then
  if [ -d "moodle" ]; then
    echo "→ Existing moodle/ directory is incomplete. Recreating it..."
    rm -rf moodle
  fi

  echo "→ Cloning Moodle 4.5 LTS core..."
  git clone --depth 1 --branch MOODLE_405_STABLE \
    https://github.com/moodle/moodle.git moodle
  echo "✓ Moodle core cloned."
else
  echo "✓ Moodle core already present."
fi

mkdir -p moodledata

# ── Build & start all containers ──────────────────────────────────────────────
echo ""
echo "→ Building and starting all containers..."
echo "  (This will also clone the Next.js repo from Bitbucket)"
docker compose up -d --build

# ── Wait for PostgreSQL ────────────────────────────────────────────────────────
echo ""
echo "→ Waiting for PostgreSQL to be healthy..."
until [ "$(docker inspect --format='{{.State.Health.Status}}' nidol-postgres 2>/dev/null)" = "healthy" ]; do
  printf "."
  sleep 2
done
echo " ready."

# ── Sync Moodle files into volume ─────────────────────────────────────────────
echo "→ Syncing Moodle files into container volume..."
docker compose exec php bash -c "
  if [ ! -f /var/www/html/version.php ]; then
    cp -r /tmp/moodle/. /var/www/html/
    echo 'Moodle files copied.'
  else
    echo 'Moodle files already in volume.'
  fi
" 2>/dev/null || {
  echo "Fallback: copying via docker cp..."
  docker cp moodle/. nidol-php:/var/www/html/
}

# ── Permissions ───────────────────────────────────────────────────────────────
echo "→ Setting file permissions..."
docker compose exec php bash -c "
  chown -R www-data:www-data /var/www/html /var/moodledata
  find /var/www/html -type f -exec chmod 644 {} \;
  find /var/www/html -type d -exec chmod 755 {} \;
  chmod -R 770 /var/moodledata
"

# ── Install Moodle (if not already installed) ─────────────────────────────────
if docker compose exec php test -f /var/www/html/config.php 2>/dev/null; then
  echo "✓ Moodle already installed."
else
  echo ""
  echo "→ Running Moodle automated install..."
  set -a; source .env; set +a

  docker compose exec php php admin/cli/install.php \
    --wwwroot="${MOODLE_WWWROOT}" \
    --dataroot=/var/moodledata \
    --dbtype="${MOODLE_DB_TYPE}" \
    --dbhost="${MOODLE_DB_HOST}" \
    --dbname="${MOODLE_DB_NAME}" \
    --dbuser="${MOODLE_DB_USER}" \
    --dbpass="${MOODLE_DB_PASS}" \
    --fullname="NIDOL LMS" \
    --shortname="NIDOL" \
    --adminuser="${MOODLE_ADMIN_USER}" \
    --adminpass="${MOODLE_ADMIN_PASS}" \
    --adminemail="${MOODLE_ADMIN_EMAIL}" \
    --non-interactive \
    --agree-license

  echo "✓ Moodle installed."
fi

echo "→ Fixing Moodle config permissions..."
docker compose exec php sh -lc '
  if [ -f /var/www/html/config.php ]; then
    chown www-data:www-data /var/www/html/config.php
    chmod 640 /var/www/html/config.php
  fi
'

# ── Redis caching ─────────────────────────────────────────────────────────────
echo "→ Configuring Redis session caching..."
docker compose exec php php -r '
$cfgfile = "/var/www/html/config.php";
$config  = file_get_contents($cfgfile);
$redis   = "\$CFG->session_handler_class = \"\\\\core\\\\session\\\\redis\";\n"
         . "\$CFG->session_redis_host = \"redis\";\n"
         . "\$CFG->session_redis_port = 6379;\n"
         . "\$CFG->session_redis_database = 0;\n";
if (strpos($config, "session_redis_host") === false) {
    file_put_contents($cfgfile, $config . $redis);
    echo "Redis config added.\n";
} else {
    echo "Redis already configured.\n";
}
'

# ── Developer debug mode ──────────────────────────────────────────────────────
echo "→ Enabling developer debug mode..."
docker compose exec php php -r '
$cfgfile = "/var/www/html/config.php";
$config  = file_get_contents($cfgfile);
$dev     = "@error_reporting(E_ALL | E_STRICT);\n"
         . "@ini_set(\"display_errors\", \"1\");\n"
         . "\$CFG->debug = (E_ALL | E_STRICT);\n"
         . "\$CFG->debugdisplay = 1;\n";
if (strpos($config, "debugdisplay") === false) {
    file_put_contents($cfgfile, $config . $dev);
    echo "Debug mode enabled.\n";
} else {
    echo "Debug mode already configured.\n";
}
'

# ── Purge Moodle caches ───────────────────────────────────────────────────────
echo "→ Purging Moodle caches..."
docker compose exec php php admin/cli/purge_caches.php

# ── Automated Moodle Web Services setup ───────────────────────────────────────
echo ""
bash scripts/setup-moodle-webservices.sh

# ── Seed demo course catalogue ────────────────────────────────────────────────
echo ""
bash scripts/seed-moodle-courses.sh

# ── Restart Next.js so it picks up the freshly-written MOODLE_API_TOKEN ───────
echo "→ Restarting Next.js container to load new token..."
docker compose restart nextjs

# ── Wait for Next.js health ───────────────────────────────────────────────────
echo "→ Waiting for Next.js to be ready..."
RETRIES=0
until docker compose exec nextjs wget -qO- http://localhost:3000/api/health > /dev/null 2>&1; do
  printf "."
  sleep 5
  RETRIES=$((RETRIES + 1))
  if [ $RETRIES -ge 24 ]; then
    echo ""
    echo "⚠  Next.js health check timed out — check logs: make logs-next"
    break
  fi
done
echo " ready."

# ── Done ──────────────────────────────────────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo " ✅  NIDOL full stack is ready!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "  Moodle LMS:     http://lms.localhost"
echo "  Next.js site:   http://localhost:3000"
echo ""
echo "  Moodle admin:   ${MOODLE_ADMIN_USER} / ${MOODLE_ADMIN_PASS}"
echo ""
echo "  Useful commands:"
echo "    make up          — start all containers"
echo "    make down        — stop all containers"
echo "    make logs        — tail all logs"
echo "    make logs-next   — tail Next.js logs only"
echo "    make shell       — PHP container shell"
echo "    make shell-next  — Next.js container shell"
echo "    make pull-next   — pull latest website code"
echo "    make doctor      — environment diagnostics"
echo "    make reset       — full teardown + reinstall"
echo ""
