# Portainer

This repository runs [Portainer Community Edition](https://www.portainer.io/) with Docker Compose. The Compose file pins the image to `portainer/portainer-ce:2.45.4` and exposes Portainer's HTTPS service at `https://localhost:8443` using a locally issued certificate.

## Requirements

- Linux with `make`, OpenSSL, and Docker with the Compose plugin (`docker compose`).
- Access to the active Docker daemon. The Makefile detects the socket from the active Docker context; override it with `make DOCKER_SOCKET=/path/to/docker.sock up` if needed. The Compose file defaults to `/var/run/docker.sock` when used without Make.
- NSS `certutil` for Chrome and Firefox certificate stores. `make install-certificate` installs it with the system package manager when missing and may ask for an administrator password.

## Start

On a new computer, run:

```sh
make up
```

`make up` generates the local CA and localhost certificate if needed, adds the CA to Chrome/Chromium and all initialized Firefox profiles (including Flatpak Firefox), creates the external data volume if needed, then waits for Portainer to start. The certificate covers `localhost` and `127.0.0.1`. If Firefox has no profile yet, open it once and run `make install-certificate` again. Restart any open browsers after the certificate is installed.

Open <https://localhost:8443> to complete Portainer's initial setup. The port is bound to `127.0.0.1`, so it is accessible only from the Docker host.

The certificate files are in `certs/`, which is ignored by Git. Keep `certs/local-ca.key` and `certs/localhost.key` private. Trusting this CA means it can issue certificates accepted by your browsers, so do not share its private key. Each computer running Portainer can generate its own local CA.

## Commands

| Command | Action |
| --- | --- |
| `make up` | Install the certificate if needed, create the data volume if needed, and start Portainer. |
| `make down` | Stop and remove the container while keeping the external data volume. |
| `make upgrade` | Pull the pinned image, recreate Portainer, and prune unused images. |
| `make install-certificate` | Generate and trust the local certificate in Chrome and existing Firefox profiles. |

`make install-certicate` is also accepted as an alias.

To trust the CA in system tools such as the operating system's `curl`, you can also install it in the system trust store on Ubuntu based distributions:

```sh
sudo install -m 0644 certs/local-ca.crt /usr/local/share/ca-certificates/portainer-local-ca.crt
sudo update-ca-certificates
```

Check the service with `docker compose ps` or view its logs with `docker compose logs -f portainer`.

## Update

Change the pinned image tag in `docker-compose.yml` to the version you intend to run, then run:

```sh
make upgrade
```

The external volume retains Portainer's data across container recreation. `make upgrade` also runs `docker image prune -f`, which removes unused images from the Docker daemon. `make down` does not delete the external data volume.
