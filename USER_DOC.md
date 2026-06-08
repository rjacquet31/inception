# User documentation

This document explains how an end user or administrator interacts with the Inception stack.

## What the stack provides

Inception runs a self-hosted WordPress site behind an HTTPS reverse proxy. Three services cooperate inside Docker:

- **NGINX** terminates HTTPS on port 443. It is the only port reachable from outside the virtual machine.
- **WordPress** is the content management system; it serves the public site and the administration panel.
- **MariaDB** stores all WordPress data: posts, pages, users, settings.

Two named volumes keep the data safe across restarts: one for the database, one for the site files (themes, plugins, uploaded media).

## Start and stop the project

All commands are run from the repository root (the directory that contains the `Makefile`).

| Action | Command |
|---|---|
| Start everything | `make` |
| Stop everything (keep data) | `make stop` |
| Restart after a stop | `make start` |
| Tear down containers (keep data) | `make down` |
| Wipe everything and start fresh | `make re` |

The first `make` takes a few minutes because Docker has to download the Debian base image and install the packages. Subsequent runs are instant.

After the VM reboots, the containers are not started automatically. Run `make start` (or `make up` if `make down` had been called before) to bring the stack back online.

## Access the website

Make sure your machine resolves `rjacquet.42.fr` to `127.0.0.1`. On Linux/macOS, add it to `/etc/hosts`; on Windows, add it to `C:\Windows\System32\drivers\etc\hosts`.

Then open in your browser:

- Public site — <https://rjacquet.42.fr/>
- Administration panel — <https://rjacquet.42.fr/wp-admin/>

The TLS certificate is self-signed, so the browser will warn you about it on the first visit. This is expected.

## Credentials

All credentials are stored on disk, never in the Git repository.

| What | Where |
|---|---|
| WordPress admin login and password | `secrets/credentials.txt` |
| MariaDB root password | `secrets/db_root_password.txt` |
| MariaDB application user password | `secrets/db_password.txt` |

The administrator account is `boss42`. A second non-admin account, `guest42`, is created automatically with the role "author".

To change a password, edit the corresponding file in `secrets/`, then run `make re` to recreate the stack with the new value. The file `secrets/` is in `.gitignore` and must never be committed.

## Check that everything is running

From the virtual machine:

```bash
docker ps
```

The three containers `nginx`, `wordpress`, and `mariadb` must appear as `Up`.

To inspect the live logs of a service:

```bash
docker logs nginx
docker logs wordpress
docker logs mariadb
```

To follow the aggregated logs of the whole stack:

```bash
make logs
```

To confirm that the site is reachable from the virtual machine itself:

```bash
curl -kI https://rjacquet.42.fr/
```

A response starting with `HTTP/1.1 200 OK` confirms that NGINX, WordPress, and MariaDB are all responding correctly.

## Troubleshooting

| Symptom | What to check |
|---|---|
| Browser shows "site can't be reached" | The host's `hosts` file does not point `rjacquet.42.fr` to `127.0.0.1`, or the VirtualBox port forwarding rule for 443 is missing. |
| Browser shows certificate warning | Expected — the certificate is self-signed. Click "Advanced" and continue. |
| `docker ps` shows fewer than three containers | A service crashed during boot. Run `docker logs <service>` to see why. The most common cause is that MariaDB has not finished initializing before WordPress tries to connect; in that case WordPress retries automatically. |
| WordPress page asks for a fresh setup | The volumes were wiped (typically after `make re`). This is normal — the install script will recreate the two users on first boot. |
