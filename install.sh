#!/usr/bin/env bash
# Install pi and link this repo's configuration into the pi agent directory.
# Safe to run more than once.
set -euo pipefail

REPO_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$REPO_DIR/agent"
DEFAULTS_DIR="$REPO_DIR/defaults"
AGENT_DIR="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
PI_NPM_PACKAGE="@earendil-works/pi-coding-agent"
MIN_NODE="22.19.0"
MIN_PI="1.4.0"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"

log() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

# Prints 0 when $1 >= $2 (numeric x.y.z comparison), 1 otherwise.
version_ge() {
  node -e '
    const a = process.argv[1].split(".").map(Number);
    const b = process.argv[2].split(".").map(Number);
    for (let i = 0; i < 3; i++) {
      if ((a[i] || 0) !== (b[i] || 0)) process.exit((a[i] || 0) > (b[i] || 0) ? 0 : 1);
    }
  ' "$1" "$2"
}

check_node() {
  command -v node >/dev/null 2>&1 || die "node not found. Install Node.js $MIN_NODE or newer."
  command -v npm >/dev/null 2>&1 || die "npm not found. Install Node.js $MIN_NODE or newer."
  local node_version
  node_version="$(node -p 'process.versions.node')"
  version_ge "$node_version" "$MIN_NODE" || die "Node.js $node_version found, pi needs $MIN_NODE or newer."
  log "node $node_version, npm $(npm --version)"
}

install_pi() {
  if command -v pi >/dev/null 2>&1; then
    log "pi already installed"
  else
    log "installing pi ($PI_NPM_PACKAGE)"
    npm install -g --ignore-scripts "$PI_NPM_PACKAGE"
    hash -r
    command -v pi >/dev/null 2>&1 || die "pi was installed but is not on PATH. Add \"$(npm prefix -g)/bin\" to PATH."
  fi
  local pi_version
  pi_version="$(pi --version 2>/dev/null | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' | head -n 1)"
  [[ -n "$pi_version" ]] || die "could not read the pi version from 'pi --version'."
  version_ge "$pi_version" "$MIN_PI" || die "pi $pi_version found, this setup needs $MIN_PI or newer. Run: pi update"
  log "pi $pi_version"
}

# Link one repo file into the agent directory, moving any existing file aside first.
link_file() {
  local src="$1" rel="$2"
  local dest="$AGENT_DIR/$rel"

  if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
    log "ok      $rel"
    return
  fi

  mkdir -p "$(dirname "$dest")"
  if [[ -e "$dest" || -L "$dest" ]]; then
    local backup="$AGENT_DIR/backups/$TIMESTAMP/$rel"
    mkdir -p "$(dirname "$backup")"
    mv "$dest" "$backup"
    log "backup  $rel -> ${backup#"$AGENT_DIR"/}"
  fi
  ln -s "$src" "$dest"
  log "linked  $rel"
}

link_config() {
  log "linking config into $AGENT_DIR"
  mkdir -p "$AGENT_DIR"
  local src
  while IFS= read -r -d '' src; do
    link_file "$src" "${src#"$CONFIG_DIR"/}"
  done < <(find "$CONFIG_DIR" -type f ! -name '.DS_Store' -print0 | sort -z)
}

# Copy each file under defaults/ into the agent directory unless it already exists there.
# These are files a package rewrites in place, so they are copied, not linked.
copy_defaults() {
  [[ -d "$DEFAULTS_DIR" ]] || return 0
  local src rel dest
  while IFS= read -r -d '' src; do
    rel="${src#"$DEFAULTS_DIR"/}"
    dest="$AGENT_DIR/$rel"
    if [[ -e "$dest" || -L "$dest" ]]; then
      log "kept    $rel"
      continue
    fi
    mkdir -p "$(dirname "$dest")"
    cp "$src" "$dest"
    log "copied  $rel"
  done < <(find "$DEFAULTS_DIR" -type f ! -name '.DS_Store' -print0 | sort -z)
}

# Install every package declared in agent/settings.json, the single package list.
install_packages() {
  local sources
  sources="$(node -e '
    const settings = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
    for (const p of settings.packages || []) console.log(typeof p === "string" ? p : p.source);
  ' "$CONFIG_DIR/settings.json")"

  local failed=()
  local source
  while IFS= read -r source; do
    [[ -n "$source" ]] || continue
    log "pi install $source"
    pi install "$source" || failed+=("$source")
  done <<< "$sources"

  if (( ${#failed[@]} )); then
    die "failed to install: ${failed[*]}"
  fi
}

main() {
  [[ -f "$CONFIG_DIR/settings.json" ]] || die "missing $CONFIG_DIR/settings.json"
  check_node
  install_pi
  link_config
  copy_defaults
  install_packages
  log "done. Save your Anthropic API key with: pi auth login anthropic --api-key"
  log "then run: pi"
}

main "$@"
