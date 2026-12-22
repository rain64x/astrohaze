# Astrohaze

A self-hosted Vedic astrology app: birth charts, dashas, yogas, divisional charts and optional AI readings.

> **Rails rewrite in progress.** This branch is a from-scratch rewrite in Rails 8 + Hotwire. It runs and has accounts, but charts are not built yet. The earlier Laravel + Python version lives on the `main` branch.

## Self-hosting

You need a machine with [Docker](https://docs.docker.com/get-started/get-docker/) and about 2 GB of free memory. Nothing else has to be installed.

1. Get the code: `git clone -b rails https://github.com/rain64x/astrohaze.git && cd astrohaze`
2. Make your settings file: `cp .env.example .env`. The defaults work; the file explains each setting.
3. Start it: `docker compose up -d`. The first start builds the app, which can take 10 minutes or more on a small machine.
4. Open http://localhost:3000, or `http://<the machine's address>:3000` from another device on your network.
5. Click "Sign up" and create your account.

The database is created on the first start, and so is the secret that signs the sign-in cookies. Both are kept in Docker volumes, so they survive restarts and updates.

### Keeping it to yourself

Anyone who can open the site can create an account. Once you have yours, set `ALLOW_SIGNUPS=false` in `.env` and run `docker compose up -d`. The sign-up links disappear.

To add an account while sign-ups are closed (it asks for the password twice and does not show it):

```sh
docker compose exec web bin/rails users:add EMAIL=friend@example.com
```

### Forgotten password

"Forgot password?" needs a mail server. Fill in the `SMTP_` settings in `.env`, set `MAIL_FROM` to an address your mail provider lets you send from (often the address you log in with), and set `APP_HOST` to the address people use to reach the site. Then run `docker compose up -d`. Without a mail server the link is hidden, and you set a new password by hand. This also signs the account out everywhere:

```sh
docker compose exec web bin/rails users:password EMAIL=you@example.com
```

### HTTPS and a real domain

Out of the box the site speaks plain HTTP, which is fine on a home network. To put it on the internet, run a reverse proxy that handles HTTPS in front of it, such as [Caddy](https://caddyserver.com/docs/quick-starts/reverse-proxy) or a [Cloudflare Tunnel](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/), pointing at port 3000. Then set `FORCE_SSL=true` and `APP_HOST=your.domain` in `.env` and run `docker compose up -d`. If the proxy runs on the same machine, also set `HOST_BIND=127.0.0.1`, so the plain HTTP port is no longer open to the network. If it runs on another machine, add that machine's address to `TRUSTED_PROXIES`, so the sign-in limits count each visitor on their own.

Do not set `FORCE_SSL=true` while you still use `http://`: the app then expects HTTPS and refuses every form, so you can no longer sign in. Once a browser has opened the site over HTTPS with `FORCE_SSL=true`, it uses only HTTPS for that name for two years, so give Astrohaze a name of its own, such as `stars.example.org`, not one where other things run over plain HTTP.

### Updating

```sh
git pull
docker compose up -d --build
```

Database changes are applied when the new version starts.

### Backup

```sh
docker compose exec -T db pg_dump -U astrohaze -f /tmp/astrohaze-backup.sql astrohaze
docker compose cp db:/tmp/astrohaze-backup.sql astrohaze-backup.sql
```

This writes `astrohaze-backup.sql` into the current folder; keep a copy somewhere else too. The commands work in every shell, PowerShell included. Git and the image build both leave `.sql` files out, so the backup never ends up in a commit or in the app image.

Everything worth keeping is in the database. The secret that signs the sign-in cookies is not in the backup; on a new machine a fresh one is generated, and everyone simply signs in again.

To restore, on the same machine or on a fresh install that has been started once (a newer version than the backup is fine):

```sh
docker compose stop web
docker compose cp astrohaze-backup.sql db:/tmp/astrohaze-backup.sql
docker compose exec -T db dropdb -U astrohaze --if-exists astrohaze_restore
docker compose exec -T db createdb -U astrohaze astrohaze_restore
docker compose exec -T db psql -U astrohaze -q -o /dev/null -v ON_ERROR_STOP=1 --single-transaction -f /tmp/astrohaze-backup.sql astrohaze_restore
docker compose exec -T db dropdb -U astrohaze --force astrohaze
docker compose exec -T db psql -U astrohaze -d postgres -c "ALTER DATABASE astrohaze_restore RENAME TO astrohaze"
docker compose start web
```

Run the lines one at a time. The backup is loaded into a new database first; what you have now is replaced only by the last three lines, once the load has worked. If a line before them fails, stop and run `docker compose start web`: everything is as it was. When web starts, it brings a backup from an older version up to date.

### A local AI model (optional)

`docker compose --profile ollama up -d` also starts [Ollama](https://ollama.com) and downloads the model named by `OLLAMA_MODEL`. AI readings are not part of the rewrite yet, so nothing uses it for now.

### Troubleshooting

- **See what is happening:** `docker compose logs -f web`
- **The page does not load:** check `docker compose ps`. `web` should say "healthy"; right after a start it says "starting" for up to a minute.
- **Port 3000 is taken:** set `HOST_PORT` in `.env` to another port and run `docker compose up -d`.
- **Signing in or signing up says "The change you wanted was rejected":** you are on `http://` with `FORCE_SSL=true`. Set it to `false`.
- **The site will not start after editing `.env`:** on/off settings only take `true` or `false`; the log names the setting it could not read.
- **Start again from nothing:** `docker compose down -v` deletes the database and every account.

## Development

`docker compose -f compose.dev.yml up` runs the app with live reloading, and `bin/d <command>` runs anything else in the same container, for example `bin/d bin/rails test`. This is separate from the self-hosting setup above and keeps its own database.

## License

Astrohaze is free software, released under the [GNU Affero General Public License v3.0](LICENSE). You may use, change and self-host it. If you run a modified version as a public service, you must make your changes available under the same license.

## Credits

Planetary calculations use the [Swiss Ephemeris](https://www.astro.com/swisseph/) by Astrodienst AG, used here under its AGPL license.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Commits must be signed off (`git commit -s`).
