# Run `make` for the list of commands. Lint and test run in parallel with `make -j`.

ELIXIR := shared api auth alert
DEV    := docker compose -f docker/compose.development.yml
PROD   := docker compose -f docker/compose.production.yml

.PHONY: help setup lint test format clean dev dev-logs dev-down prod prod-logs prod-down smoke \
        web-setup web-lint web-test web-format \
        $(ELIXIR:%=%-setup) $(ELIXIR:%=%-lint) $(ELIXIR:%=%-test) $(ELIXIR:%=%-format)

help:
	@echo "On this machine (every command also exists per service, e.g. make auth-test):"
	@echo "  make setup      Install the dependencies"
	@echo "  make lint       Check formatting, compiler warnings, Credo, Biome and types"
	@echo "  make test       Run all tests; needs PostgreSQL and RabbitMQ on localhost"
	@echo "  make format     Format the code"
	@echo "  make clean      Delete the dependencies and build output"
	@echo ""
	@echo "Development stack in Docker:"
	@echo "  make dev        Build and start"
	@echo "  make dev-logs   Follow the logs"
	@echo "  make dev-down   Stop"
	@echo ""
	@echo "Production stack in Docker:"
	@echo "  make prod       Build, start and wait until it is healthy"
	@echo "  make prod-logs  Follow the logs"
	@echo "  make prod-down  Stop"
	@echo ""
	@echo "  make smoke      Follow one sign-up through the running stack"

setup:  $(ELIXIR:%=%-setup) web-setup
lint:   $(ELIXIR:%=%-lint) web-lint
test:   $(ELIXIR:%=%-test) web-test
format: $(ELIXIR:%=%-format) web-format

$(ELIXIR:%=%-setup): %-setup:
	cd $* && mix deps.get

$(ELIXIR:%=%-lint): %-lint:
	cd $* && mix format --check-formatted && mix compile --warnings-as-errors && mix credo --strict

$(ELIXIR:%=%-test): %-test:
	cd $* && mix test

$(ELIXIR:%=%-format): %-format:
	cd $* && mix format

web-setup:
	cd web && bun install --frozen-lockfile

web-lint:
	cd web && bun run lint && bun run typecheck

web-test:
	cd web && bun test

web-format:
	cd web && bun run format

clean:
	rm -rf $(ELIXIR:%=%/_build) $(ELIXIR:%=%/deps) web/node_modules web/dist

dev:
	$(DEV) up --build

dev-logs:
	$(DEV) logs -f

dev-down:
	$(DEV) down

prod: docker/.env
	$(PROD) up -d --build --wait

prod-logs:
	$(PROD) logs -f

prod-down:
	$(PROD) down

# Random secrets for the production stack. An existing file is kept.
docker/.env:
	@umask 077 && for name in POSTGRES_PASSWORD RABBITMQ_PASS SECRET_KEY_BASE JWT_SECRET_KEY; do \
		echo "$$name=$$(openssl rand -hex 32)"; \
	done > $@
	@echo "Wrote $@"

smoke:
	./scripts/smoke.sh
