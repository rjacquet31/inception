# Developer documentation

This document describes how to set up the Inception project from scratch and how to operate it as a developer.

## Setting up the environment from scratch

### Host requirements

The project runs on a Debian 12 (Bookworm) virtual machine. Any hypervisor works — VirtualBox is the most common choice in the 42 ecosystem. The VM needs at least 2 GB of RAM and 10 GB of disk space.

Inside the VM, install the system dependencies:

```bash
sudo apt update
sudo apt install -y make curl ca-certificates gnupg lsb-release git
```

### Docker installation

The project requires Docker Engine and the `docker compose` plugin (not the legacy `docker-compose` v1). Install them from the official Docker APT repository:

```bash
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg | \
  sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
https://download.docker.com/linux/debian $(lsb_release -cs) stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker $USER
```

Log out and back in so the `docker` group membership takes effect. Verify the installation with `docker run hello-world`.

### DNS

Configure the local DNS so that `rjacquet.42.fr` resolves to the loopback address:

```bash
echo "127.0.0.1 rjacquet.42.fr" | sudo tee -a /etc/hosts
```

### Configuration files

The project expects the following files. They are all created by `setup_inception.sh` if they do not already exist:

| File | Purpose |
|---|---|
| `Makefile` | Wrapper around `docker compose` |
| `srcs/docker-compose.yml` | Stack definition (services, network, volumes, secrets) |
| `srcs/.env` | Non-sensitive configuration loaded by Compose |
| `srcs/requirements/<service>/Dockerfile` | Build instructions for each service |
| `srcs/requirements/<service>/conf/*` | Configuration files copied into the image |
| `srcs/requirements/<service>/tools/init.sh` | Entrypoint script that handles first-boot initialization |
| `secrets/db_password.txt` | Password of the MariaDB application user |
| `secrets/db_root_password.txt` | Password of the MariaDB root user |
| `secrets/credentials.txt` | WordPress administrator login, password, and email |

The `secrets/` directory and `srcs/.env` are gitignored. They must never be committed.

### Host directories for persistent data

The named volumes are backed by host directories that must exist before the first `make`:

```bash
mkdir -p /home/rjacquet/data/mariadb /home/rjacquet/data/wordpress
```

The `Makefile` recreates these directories on every `make up` to be safe.

## Build and launch

From the repository root:

```bash
make
```

The Makefile invokes `docker compose -f srcs/docker-compose.yml -p inception up -d --build`. Compose reads the YAML file, builds the three images (`nginx:inception`, `wordpress:inception`, `mariadb:inception`), creates the `inception` bridge network and the two named volumes, mounts the secrets into the relevant containers, and starts everything in detached mode.

## Useful container and volume management commands

| Goal | Command |
|---|---|
| List the stack's containers | `make ps` or `docker ps` |
| Follow live logs | `make logs` |
| Tail one service's logs | `docker logs -f nginx` |
| Enter a running container | `docker exec -it wordpress bash` |
| Inspect a container | `docker inspect mariadb` |
| List Docker images | `docker images` |
| List named volumes | `docker volume ls` |
| Inspect a volume | `docker volume inspect wordpress` |
| Remove unused objects | `docker system prune -f` |
| Rebuild a single service | `docker compose -f srcs/docker-compose.yml -p inception build nginx` |
| Force a clean rebuild | `make re` |

To run a one-off WP-CLI command:

```bash
docker exec wordpress wp user list --allow-root --path=/var/www/html
```

To check the database directly:

```bash
docker exec -it mariadb mariadb -uroot -p$(cat secrets/db_root_password.txt) wordpress
```

## Data storage and persistence

Two named volumes provide persistent storage:

| Volume | Container path | Host path |
|---|---|---|
| `mariadb` | `/var/lib/mysql` | `/home/rjacquet/data/mariadb` |
| `wordpress` | `/var/www/html` | `/home/rjacquet/data/wordpress` |

Both are declared in `docker-compose.yml` with `driver_opts: type: none, o: bind, device: <host path>`. This pattern keeps the volume name (visible in `docker volume ls`) while pinning the underlying storage to a fixed host directory, as required by the subject.

What survives what:

- A container crash, a `docker restart`, a `make stop`/`make start`, a `make down`/`make up`, and even a VM reboot leave the data intact, because the data lives outside the container layer, on the host filesystem.
- `make fclean` and `make re` deliberately wipe the volumes and the host directories. Use them only when you want a fresh install.

To take a manual backup of the WordPress database without stopping the stack:

```bash
docker exec mariadb mariadb-dump -uroot -p$(cat secrets/db_root_password.txt) \
  wordpress > backup.sql
```

To back up the WordPress files:

```bash
sudo tar -C /home/rjacquet/data -czf wordpress_files.tar.gz wordpress
```

## Network

A single user-defined bridge network named `inception` connects the three containers. Compose registers each container under its name (`nginx`, `wordpress`, `mariadb`) in the embedded DNS server, which is why NGINX can talk to `wordpress:9000` and WordPress can talk to `mariadb:3306` without hard-coded IPs.

Only NGINX publishes a port to the host (`443:443`). The other two services are reachable exclusively from inside the `inception` network, never from the host or from the outside world.

## Secrets

Three files under `secrets/` hold the sensitive material:

- `db_root_password.txt`
- `db_password.txt`
- `credentials.txt` (key=value pairs: `WP_ADMIN_LOGIN`, `WP_ADMIN_PASSWORD`, `WP_ADMIN_EMAIL`)

Compose mounts each secret file inside the container at `/run/secrets/<secret_name>`, with permissions that limit reading to the container's user. The entrypoint scripts read those files at runtime; no password is ever stored in an image layer or in an environment variable.

To rotate a password: edit the file under `secrets/`, then `make re` to recreate the volumes and containers with the new value. The data wipe is expected — passwords stored inside MariaDB are bound to the initial bootstrap.
