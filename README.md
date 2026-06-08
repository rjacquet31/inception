*This project has been created as part of the 42 curriculum by rjacquet.*

# Inception

## Description

Inception is a system administration project from the 42 curriculum. The goal is to build a small web infrastructure entirely with Docker, on a personal virtual machine. Every service runs in its own dedicated container, every image is built from a custom `Dockerfile` (no pulling of ready-made images, except the Debian base), and the whole stack is orchestrated with a single `docker-compose.yml` invoked from a `Makefile`.

The stack provides a fully functional WordPress site served over HTTPS:

- **NGINX** — TLS 1.2 / 1.3 reverse proxy, the sole entry point of the stack on port `443`.
- **WordPress + php-fpm** — application server, communicates with NGINX over FastCGI on port `9000`.
- **MariaDB** — relational database, reachable only inside the Docker network on port `3306`.

Two Docker named volumes provide persistent storage for the database and for the WordPress site files. They are backed by host directories under `/home/rjacquet/data/`. A dedicated bridge network isolates the containers from the host network. All sensitive values (database passwords, admin credentials) are injected through Docker secrets mounted at runtime; no password ever appears in a Dockerfile, in the `.env` file, or in the Git history.

## Instructions

### Prerequisites

- A Debian 12 (Bookworm) virtual machine
- Docker Engine and the `docker compose` plugin installed
- `make` installed
- The domain `rjacquet.42.fr` resolving to `127.0.0.1` (entry added to `/etc/hosts`)
- The host directories `/home/rjacquet/data/mariadb` and `/home/rjacquet/data/wordpress` created

### Build and launch

From the repository root:

```bash
make
```

This builds the three Docker images and starts the stack in detached mode. First build takes 3 to 5 minutes; subsequent runs are instant.

### Other Make targets

| Target | Effect |
|---|---|
| `make` / `make up` | Build images and start containers |
| `make stop` | Stop running containers (kept on disk) |
| `make start` | Restart stopped containers |
| `make down` | Stop and remove containers (volumes preserved) |
| `make clean` | `down` + prune unused Docker objects |
| `make fclean` | `clean` + remove named volumes and host data |
| `make re` | `fclean` + `up` — full reinstall from scratch |
| `make logs` | Follow the aggregated logs of all containers |
| `make ps` | List the running containers of the stack |

### Accessing the site

Open `https://rjacquet.42.fr/` in your browser. The TLS certificate is self-signed; you must accept the security warning once. The administration panel lives at `https://rjacquet.42.fr/wp-admin/`. Administrator credentials are stored in `secrets/credentials.txt`.

## Resources

Documentation and references consulted during the project:

- Official Docker documentation — <https://docs.docker.com/>
- Docker Compose specification — <https://docs.docker.com/compose/compose-file/>
- Docker best practices for Dockerfiles — <https://docs.docker.com/develop/develop-images/dockerfile_best-practices/>
- About PID 1 in containers — <https://blog.phusion.nl/2015/01/20/docker-and-the-pid-1-zombie-reaping-problem/>
- WordPress official documentation — <https://wordpress.org/documentation/>
- WP-CLI handbook — <https://make.wordpress.org/cli/handbook/>
- MariaDB Docker initialization — <https://mariadb.com/kb/en/installing-mariadb-binary-tarballs/>
- NGINX TLS configuration — <https://nginx.org/en/docs/http/configuring_https_servers.html>

### Use of AI

AI assistance (Claude) was used for the following limited purposes during the development of this project:

- Reviewing the structure of the `docker-compose.yml` to make sure named volumes pointing to a fixed host path are declared correctly.
- Double-checking that the entrypoint scripts of MariaDB and WordPress do not rely on forbidden patterns (`tail -f`, `sleep infinity`, `bash` as the final process), and that the final process is PID 1.
- Helping write the comparison sections in this README (VM vs Docker, secrets vs env vars, etc.).

All Dockerfiles, the Makefile, the NGINX configuration, and the initialization shell scripts were written and reviewed by hand. The author understands every line of every file in this repository.

## Project description

This project uses Docker to package three services (NGINX, WordPress + php-fpm, MariaDB) as independent containers, all orchestrated by Compose. Each image is built from the `debian:bookworm` base, which is the penultimate stable version of Debian as required by the subject. Each service is configured to restart automatically on failure (`restart: on-failure`).

The main design choices are:

- Three single-service containers instead of a monolithic one — each Dockerfile installs only what its service needs, which keeps the images small and the responsibilities clearly separated.
- Custom entrypoint scripts that handle one-time initialization (creating the database, downloading WordPress, creating the two users) on first boot, then `exec` into the actual service so that the long-running daemon becomes PID 1 inside the container.
- Named volumes with `driver_opts: bind` so that the data lives on the host under `/home/rjacquet/data/` (as required) while still being declared as named volumes in Compose (also required).
- All credentials are stored in plain-text files under `secrets/` (ignored by Git) and mounted by Compose into `/run/secrets/` inside the containers that need them. Non-sensitive configuration (database name, user, URL, etc.) lives in `srcs/.env`.

### Comparisons

**Virtual Machines vs Docker.** A virtual machine emulates an entire computer with its own kernel and consumes hundreds of megabytes of RAM just to boot. A Docker container shares the kernel of the host and starts in a fraction of a second. VMs provide stronger isolation (full OS boundary, including a separate kernel), while containers offer much higher density and faster iteration. For this project, the VM provides the development environment and a layer of isolation from the host machine; Docker provides the per-service isolation, the reproducible build chain, and the orchestration.

**Secrets vs environment variables.** Both are mechanisms to inject configuration into a running container. Environment variables are convenient but visible from `docker inspect`, from `/proc/<pid>/environ`, and they sometimes leak into logs. Docker secrets are mounted as files inside `/run/secrets/`, are stored only on the filesystem of the container that needs them, never appear in image layers, and have strict default permissions. Inception uses env vars for non-sensitive values (database name, WordPress URL, admin email) and secrets for everything confidential (the two database passwords and the WordPress admin password).

**Docker network vs host network.** With the `host` network mode, a container shares the network namespace of the host: there is no isolation, ports collide, and any container can reach any port on the host. A user-defined bridge network — like the `inception` network used here — gives each container its own network namespace with an IP on a private subnet, with automatic DNS resolution by container name. This is why `wordpress` can talk to `mariadb` simply by hostname, and why nothing inside the stack except NGINX is reachable from the outside.

**Docker volumes vs bind mounts.** A bind mount is just a host directory exposed inside the container at a given path; it ties the container to a specific filesystem layout. A named volume is a first-class Docker object, managed by the Docker daemon, with its own metadata, lifecycle, and driver options. Named volumes are portable across hosts, can be backed up with Docker tooling, and can be configured with custom drivers. Inception uses named volumes (required by the subject) with `driver_opts` that bind them to fixed host paths under `/home/rjacquet/data/`, which satisfies both requirements at once: the volumes are named (and listed by `docker volume ls`), while the actual data sits where the subject says it must sit.
