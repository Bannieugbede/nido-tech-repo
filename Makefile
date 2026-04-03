# NIDOL LMS Developer Commands

setup:
	bash scripts/bootstrap.sh

up:
	docker compose up -d

down:
	docker compose down

build:
	docker compose up -d --build

logs:
	docker compose logs -f

cron:
	docker compose exec php php admin/cli/cron.php

cache:
	docker compose exec php php admin/cli/purge_caches.php

seed-courses:
	bash scripts/seed-moodle-courses.sh

shell:
	docker compose exec php bash

db:
	docker compose exec postgres psql -U moodle -d moodle

reset:
	docker compose down -v
	rm -rf moodle
	rm -rf moodledata
	make setup

doctor:
	@echo "Checking Docker..."
	@docker --version

	@echo "\nChecking Docker Compose..."
	@docker compose version

	@echo "\nChecking running containers..."
	@docker compose ps

	@echo "\nChecking PostgreSQL health..."
	@docker inspect --format='{{.State.Health.Status}}' nidol-postgres

	@echo "\nChecking Redis..."
	@docker compose exec redis redis-cli ping

	@echo "\nChecking Moodle CLI..."
	@docker compose exec php php admin/cli/checks.php

	@echo "\nEnvironment check completed."
