COMPOSE = docker compose --env-file srcs/.env -f srcs/docker-compose.yml
BONUS = $(COMPOSE) -f srcs/bonus.yml

.PHONY: bonus bonus-check
bonus: setup
	@sh srcs/tools/setup.sh bonus
	$(BONUS) up --build -d

bonus-check: check
	$(BONUS) exec -T wordpress runuser -u www-data -- wp redis status | grep 'Status: Connected'
	@sh srcs/tools/check-https.sh /status

.DEFAULT_GOAL := all

.PHONY: all setup build up down stop start re ps logs check check-storage
all: up

setup:
	@sh srcs/tools/setup.sh
	@$(COMPOSE) config -q

build: setup
	$(COMPOSE) build

up: setup
	$(COMPOSE) up --build -d --remove-orphans

start: setup
	$(COMPOSE) up -d --remove-orphans

down:
	$(COMPOSE) down --remove-orphans

stop:
	$(BONUS) stop

re: down
	$(MAKE) up

ps:
	$(BONUS) ps

logs:
	$(BONUS) logs --tail 60

check:
	$(COMPOSE) exec -T nginx nginx -t
	$(COMPOSE) exec -T wordpress runuser -u www-data -- wp user list --fields=user_login,roles
	@sh srcs/tools/check-https.sh

check-storage:
	@sh srcs/tools/check-storage.sh
