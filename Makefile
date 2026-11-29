.PHONY: up down upgrade install-certificate install-certicate

# Use the socket for the active Docker context; override with make DOCKER_SOCKET=...
DOCKER_SOCKET ?= $(or $(shell docker context inspect --format '{{ .Endpoints.docker.Host }}' 2>/dev/null | sed -n 's#^unix://##p'),/var/run/docker.sock)
export DOCKER_SOCKET

up: install-certificate
	@docker volume inspect portainer_portainer_data >/dev/null 2>&1 || docker volume create portainer_portainer_data
	docker compose up -d --wait

down:
	docker compose down

upgrade: install-certificate
	@docker volume inspect portainer_portainer_data >/dev/null 2>&1 || docker volume create portainer_portainer_data
	docker compose pull
	docker compose up -d --wait
	docker image prune -f

install-certificate:
	sh scripts/install-certificate.sh

# Alias for the spelling in the original request.
install-certicate: install-certificate
