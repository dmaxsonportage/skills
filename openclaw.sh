#!/usr/bin/env bash
# OpenClaw installer
# Usage: curl -fsSL https://install.cmem.ai/openclaw.sh | bash

set -euo pipefail

# ── Colors ──────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

# ── Helpers ──────────────────────────────────────────────────────────────────
info()    { echo -e "${BLUE}→${NC}  $*"; }
success() { echo -e "${GREEN}✓${NC}  $*"; }
warn()    { echo -e "${YELLOW}!${NC}  $*"; }
die()     { echo -e "${RED}✗${NC}  $*" >&2; exit 1; }

header() {
  echo ""
  echo -e "${BOLD}  🦞 OpenClaw Installer${NC}"
  echo ""
}

# ── OS / arch detection ───────────────────────────────────────────────────────
detect_os() {
  case "$(uname -s)" in
    Linux*)  echo "linux" ;;
    Darwin*) echo "macos" ;;
    *)       die "Unsupported operating system: $(uname -s)" ;;
  esac
}

# ── Node.js version check ─────────────────────────────────────────────────────
# Requires Node 22.19+ (LTS); Node 24 is recommended.
MIN_NODE_MAJOR=22
MIN_NODE_MINOR=19

node_ok() {
  command -v node &>/dev/null || return 1
  local ver; ver="$(node --version | sed 's/^v//')"
  local major; major="$(echo "$ver" | cut -d. -f1)"
  local minor; minor="$(echo "$ver" | cut -d. -f2)"
  [ "$major" -gt "$MIN_NODE_MAJOR" ] && return 0
  [ "$major" -eq "$MIN_NODE_MAJOR" ] && [ "$minor" -ge "$MIN_NODE_MINOR" ] && return 0
  return 1
}

# ── Node.js installation ──────────────────────────────────────────────────────
install_node_nvm() {
  info "Installing Node.js 24 via nvm..."
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  if [ ! -s "$NVM_DIR/nvm.sh" ]; then
    curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
  fi
  # shellcheck source=/dev/null
  . "$NVM_DIR/nvm.sh"
  nvm install 24 --no-progress
  nvm use 24
  nvm alias default 24
}

install_node() {
  local os="$1"
  if [ "$os" = "macos" ] && command -v brew &>/dev/null; then
    info "Installing Node.js 24 via Homebrew..."
    brew install node@24 || brew upgrade node@24 || true
    # brew node@24 is keg-only; link it
    brew link --overwrite node@24 2>/dev/null || true
  else
    install_node_nvm
  fi
}

# ── Package manager selection ─────────────────────────────────────────────────
pick_pm() {
  if command -v pnpm &>/dev/null; then echo "pnpm"
  elif command -v bun &>/dev/null;  then echo "bun"
  else                                   echo "npm"
  fi
}

# ── Install OpenClaw ──────────────────────────────────────────────────────────
install_openclaw() {
  local pm; pm="$(pick_pm)"
  info "Installing openclaw via $pm..."
  case "$pm" in
    pnpm) pnpm add    -g openclaw@latest ;;
    bun)  bun  add    -g openclaw@latest ;;
    npm)  npm  install -g openclaw@latest ;;
  esac
}

# ── PATH reload helper ────────────────────────────────────────────────────────
refresh_path() {
  # Re-source common shell init files so the newly installed bin is visible
  # without requiring the user to open a new terminal.
  local profile
  for profile in "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.zshrc" "$HOME/.profile"; do
    # shellcheck source=/dev/null
    [ -f "$profile" ] && . "$profile" 2>/dev/null || true
  done
  # Also pick up nvm-installed node if applicable
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh" || true
}

# ── Main ───────────────────────────────────────────────────────────────────────
main() {
  header

  local os; os="$(detect_os)"
  info "Detected OS: $os"

  # ── Node.js ──
  if node_ok; then
    success "Node.js $(node --version) detected"
  else
    warn "Node.js v${MIN_NODE_MAJOR}.${MIN_NODE_MINOR}+ required (Node 24 recommended)"
    install_node "$os"
    refresh_path
    node_ok || die "Node.js installation failed. Install it manually: https://nodejs.org"
    success "Node.js $(node --version) installed"
  fi

  # ── OpenClaw ──
  install_openclaw

  refresh_path

  if ! command -v openclaw &>/dev/null; then
    warn "openclaw binary not found in PATH yet."
    echo ""
    echo "  Open a new terminal, then run:"
    echo ""
    echo -e "    ${BOLD}openclaw onboard --install-daemon${NC}"
    echo ""
    exit 0
  fi

  success "OpenClaw $(openclaw --version 2>/dev/null || echo '') installed"

  echo ""
  echo -e "  ${BOLD}Starting onboarding…${NC}"
  echo ""
  exec openclaw onboard --install-daemon
}

main "$@"
