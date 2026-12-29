#!/bin/bash
# Gets the latest version, installs anything that is missing, and starts the app.
#
# Run it from Terminal with ./start.command, or double-click it in Finder.
# It is safe to run every time: steps that are already done are skipped.

set -euo pipefail
cd "$(dirname "$0")"

POSTGRES="postgresql@18"
# The port the app expects PostgreSQL on (see config/dev.exs).
DB_PORT="5433"
ELIXIR_NEEDED="1.15"
URL="http://localhost:4000"

step() { printf '\n\033[1m==> %s\033[0m\n' "$1"; }
stop() { printf '\n\033[31mStopped: %s\033[0m\n' "$1" >&2; exit 1; }

# Homebrew installs everything else. It lives in a different place on Apple and Intel Macs.
for brew_path in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [ -x "$brew_path" ]; then eval "$("$brew_path" shellenv)"; fi
done

if ! command -v brew >/dev/null; then
  stop "Homebrew is not installed. Install it from https://brew.sh (one command, pasted into Terminal), then run this again."
fi

step "Getting the latest version"
if ! command -v git >/dev/null; then
  echo "Git is not installed, so skipping the update. Install it with: xcode-select --install"
elif ! git pull --ff-only; then
  echo "Could not update (no internet, or files here were changed). Carrying on with the version already here."
fi

step "Checking Elixir"
if ! command -v elixir >/dev/null; then
  echo "Elixir is not installed. Installing it with Homebrew. This can take a few minutes."
  brew install elixir
fi

elixir_version="$(elixir -e 'IO.puts(System.version())')"
if [ "$(printf '%s\n%s\n' "$ELIXIR_NEEDED" "$elixir_version" | sort -V | head -n 1)" != "$ELIXIR_NEEDED" ]; then
  stop "Elixir $elixir_version is too old. This app needs $ELIXIR_NEEDED or newer. Update it with: brew upgrade elixir"
fi
echo "Elixir $elixir_version"

step "Checking PostgreSQL"
if ! brew list --versions "$POSTGRES" >/dev/null 2>&1; then
  echo "PostgreSQL 18 is not installed. Installing it with Homebrew."
  brew install "$POSTGRES"
fi

# Homebrew does not put this version's commands on the PATH, so point at them directly.
pg_bin="$(brew --prefix "$POSTGRES")/bin"

if ! "$pg_bin/pg_isready" -q -h localhost -p "$DB_PORT"; then
  brew services start "$POSTGRES"
  printf 'Waiting for PostgreSQL to start'
  for _ in $(seq 1 30); do
    if "$pg_bin/pg_isready" -q -h localhost -p "$DB_PORT"; then break; fi
    printf '.'
    sleep 1
  done
  echo
fi

if ! "$pg_bin/pg_isready" -q -h localhost -p "$DB_PORT"; then
  stop "PostgreSQL is not answering on port $DB_PORT. Check it is running and set to that port (port = $DB_PORT in postgresql.conf). See the service with: brew services info $POSTGRES"
fi
echo "PostgreSQL is running on port $DB_PORT"

# The app logs in to the database as "postgres" (see config/dev.exs). Homebrew's
# PostgreSQL starts with only a login named after this Mac's user, so add it once.
if ! PGPASSWORD=postgres "$pg_bin/psql" -h localhost -p "$DB_PORT" -U postgres -d postgres -tAc "select 1" >/dev/null 2>&1; then
  if ! "$pg_bin/psql" -h localhost -p "$DB_PORT" -d postgres -v ON_ERROR_STOP=1 -q \
    -c "create role postgres with superuser login password 'postgres'"; then
    stop "Could not create the database login the app uses. Check the login in config/dev.exs matches your PostgreSQL."
  fi
  echo "Created the database login the app uses"
fi

step "Installing packages and updating the database"
mix local.hex --force --if-missing
mix local.rebar --force --if-missing
mix setup

step "Starting the app"
echo "Opening $URL in your browser."
echo "Leave this window open while you use the app. To stop it, press Control-C twice or close the window."

# Open the browser once the app answers, without holding up the app itself.
(
  for _ in $(seq 1 60); do
    if curl -s -o /dev/null "$URL"; then open "$URL"; break; fi
    sleep 1
  done
) &

exec mix phx.server
