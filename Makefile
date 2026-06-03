SHELL := /bin/sh

COMPOSE ?= docker compose
LINES ?= 20
LEVEL ?= info
SERVICE ?= manual
MESSAGE ?= manual event from make
USER_NAME ?= lab-user
AUTO_GENERATE_LOGS ?= false
LOG_INTERVAL_SECONDS ?= 2

.DEFAULT_GOAL := help

.PHONY: help intro examples doctor config up up-auto fresh fresh-auto dev dev-auto auto-on auto-off stop down reset restart restart-agent status logs logs-agent logs-generator validate add critical warn output metrics playground

help: ## Show this help menu.
	@printf "\nFluent Bit Lab CLI\n"
	@printf "==================\n\n"
	@printf "Usage:\n"
	@printf "  make <command> [VARIABLE=value]\n\n"
	@printf "Core commands:\n"
	@awk 'BEGIN {FS = ":.*## "; found = 0} /^[a-zA-Z0-9_-]+:.*## / {found = 1; printf "  %-18s %s\n", $$1, $$2} END {if (!found) print "  No help entries found."}' $(MAKEFILE_LIST)
	@printf "\nCommon examples:\n"
	@printf "  make up\n"
	@printf "  make fresh\n"
	@printf "  make up-auto LOG_INTERVAL_SECONDS=1\n"
	@printf "  make auto-on\n"
	@printf "  make logs-agent\n"
	@printf "  make add LEVEL=critical SERVICE=payments MESSAGE=\"manual outage\"\n"
	@printf "  make output LINES=10\n"
	@printf "  make reset\n\n"

intro: ## Explain how this lab is organized.
	@printf "\nThis lab runs a log generator and Fluent Bit in Docker.\n"
	@printf "Input logs, processed output and tail state live in Docker volumes.\n"
	@printf "By default it starts without automatic logs; use make auto-on when you want a stream.\n"
	@printf "Edit fluent-bit/*.yaml to experiment with parsers, inputs, filters and outputs.\n\n"

examples: ## Print copy-paste examples for learning sessions.
	@printf "\nExamples\n"
	@printf "%s\n" "--------"
	@printf "make up\n"
	@printf "make fresh\n"
	@printf "make up AUTO_GENERATE_LOGS=true LOG_INTERVAL_SECONDS=1\n"
	@printf "make up-auto LOG_INTERVAL_SECONDS=1\n"
	@printf "make fresh-auto LOG_INTERVAL_SECONDS=1\n"
	@printf "make validate\n"
	@printf "make add LEVEL=info SERVICE=auth MESSAGE=\"manual login ok\"\n"
	@printf "make add LEVEL=critical SERVICE=payments MESSAGE=\"database unavailable\"\n"
	@printf "make auto-on\n"
	@printf "make auto-off\n"
	@printf "make output LINES=15\n"
	@printf "make restart-agent\n"
	@printf "make reset\n\n"

doctor: ## Check local tools required by the lab.
	@printf "Checking Docker...\n"
	@command -v docker >/dev/null 2>&1 || { echo "docker is not installed or not in PATH"; exit 1; }
	@docker --version
	@$(COMPOSE) version
	@printf "OK: local tools are available.\n"

config: ## Render and validate docker-compose.yml syntax.
	@$(COMPOSE) config

up: ## Start the lab in the background without automatic logs by default. Vars: AUTO_GENERATE_LOGS, LOG_INTERVAL_SECONDS.
	@AUTO_GENERATE_LOGS="$(AUTO_GENERATE_LOGS)" LOG_INTERVAL_SECONDS="$(LOG_INTERVAL_SECONDS)" $(COMPOSE) up -d --force-recreate
	@printf "\nLab started. Automatic logs: $(AUTO_GENERATE_LOGS). Try: make add, make output, make auto-on\n"

up-auto: ## Start the lab in the background with automatic logs enabled. Vars: LOG_INTERVAL_SECONDS.
	@AUTO_GENERATE_LOGS=true LOG_INTERVAL_SECONDS="$(LOG_INTERVAL_SECONDS)" $(COMPOSE) up -d --force-recreate
	@printf "\nLab started with automatic logs every $(LOG_INTERVAL_SECONDS)s. Try: make logs-agent\n"

fresh: ## Reset volumes and start the lab without automatic logs.
	@$(MAKE) reset
	@$(MAKE) up AUTO_GENERATE_LOGS=false

fresh-auto: ## Reset volumes and start the lab with automatic logs enabled. Vars: LOG_INTERVAL_SECONDS.
	@$(MAKE) reset
	@$(MAKE) up-auto LOG_INTERVAL_SECONDS="$(LOG_INTERVAL_SECONDS)"

dev: ## Start the lab in the foreground without automatic logs by default. Vars: AUTO_GENERATE_LOGS, LOG_INTERVAL_SECONDS.
	@AUTO_GENERATE_LOGS="$(AUTO_GENERATE_LOGS)" LOG_INTERVAL_SECONDS="$(LOG_INTERVAL_SECONDS)" $(COMPOSE) up --force-recreate

dev-auto: ## Start the lab in the foreground with automatic logs enabled. Vars: LOG_INTERVAL_SECONDS.
	@AUTO_GENERATE_LOGS=true LOG_INTERVAL_SECONDS="$(LOG_INTERVAL_SECONDS)" $(COMPOSE) up --force-recreate

auto-on: ## Enable automatic logs by recreating only log-generator. Vars: LOG_INTERVAL_SECONDS.
	@AUTO_GENERATE_LOGS=true LOG_INTERVAL_SECONDS="$(LOG_INTERVAL_SECONDS)" $(COMPOSE) up -d --force-recreate --no-deps log-generator
	@printf "\nAutomatic logs enabled every $(LOG_INTERVAL_SECONDS)s. Try: make logs-agent\n"

auto-off: ## Disable automatic logs by recreating only log-generator.
	@AUTO_GENERATE_LOGS=false LOG_INTERVAL_SECONDS="$(LOG_INTERVAL_SECONDS)" $(COMPOSE) up -d --force-recreate --no-deps log-generator
	@printf "\nAutomatic logs disabled. Manual logs still work with make add.\n"

stop: ## Stop containers but keep Docker volumes.
	@$(COMPOSE) stop

down: ## Remove containers and network but keep Docker volumes.
	@$(COMPOSE) down --remove-orphans

reset: ## Stop the lab and remove Docker volumes and tmp files.
	@./scripts/reset-lab.sh

restart: ## Restart every service.
	@$(COMPOSE) restart

restart-agent: ## Restart only Fluent Bit after editing fluent-bit/*.yaml.
	@$(COMPOSE) restart fluent-bit

status: ## Show running lab containers.
	@$(COMPOSE) ps

logs: ## Follow logs from every service.
	@$(COMPOSE) logs -f

logs-agent: ## Follow Fluent Bit logs only.
	@$(COMPOSE) logs -f fluent-bit

logs-generator: ## Follow the generator logs only.
	@$(COMPOSE) logs -f log-generator

validate: ## Dry-run the Fluent Bit configuration.
	@./scripts/validate-config.sh

add: ## Add a manual log. Vars: LEVEL, SERVICE, MESSAGE, USER_NAME.
	@./scripts/add-log.sh "$(LEVEL)" "$(SERVICE)" "$(MESSAGE)" "$(USER_NAME)"

critical: ## Add a critical payments log quickly. Vars: MESSAGE, USER_NAME.
	@./scripts/add-log.sh critical payments "$(MESSAGE)" "$(USER_NAME)"

warn: ## Add a warn catalog log quickly. Vars: MESSAGE, USER_NAME.
	@./scripts/add-log.sh warn catalog "$(MESSAGE)" "$(USER_NAME)"

output: ## Show processed and alert output files. Vars: LINES.
	@./scripts/show-output.sh "$(LINES)"

metrics: ## Fetch Fluent Bit metrics from http://localhost:2020/api/v1/metrics.
	@command -v curl >/dev/null 2>&1 || { echo "curl is not installed. Open http://localhost:2020/api/v1/metrics"; exit 1; }
	@curl -s http://localhost:2020/api/v1/metrics

playground: ## Show where to add temporary experiments.
	@printf "Edit fluent-bit/playground.yaml, then run:\n"
	@printf "  make validate\n"
	@printf "  make restart-agent\n"
