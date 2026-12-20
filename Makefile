WORKING_DIR = $(PWD)

# Detect OS
UNAME_S := $(shell uname -s)
ifeq ($(UNAME_S),Darwin)
	PACKAGE_MANAGER = brew
	PLATFORM_PACKAGE = macos
	PACKAGE_FILE = packages/Brewfile
else
	PACKAGE_MANAGER = sudo pacman -S
	PLATFORM_PACKAGE = linux
	PACKAGE_FILE = packages/pkglist.txt
endif

# Stow packages
COMMON_PACKAGES = common shell
VERBOSE ?= 0

# Agent skills are declared in common/.config/mansk/skills.toml and
# installed reproducibly by mansk into Claude and the shared agents target.

# Cargo-installed CLI tools (own projects), installed from git for reproducibility.
CARGO_TOOLS = mansk servant
FORCE ?= 0

config: backup scripts install cargo-tools sync-skills herdr-extensions hooks

macos: packages config defaults

backup:
	@echo "Backing up current dotfiles to ~/.dotfiles.backup ..."
	@mkdir -p $(HOME)/.dotfiles.backup
	@# First backup files using stow packages to find what would be installed
	@for pkg in $(COMMON_PACKAGES) $(PLATFORM_PACKAGE); do \
		[ ! -d "$$pkg" ] && continue; \
		find "$$pkg" -type f | while read file; do \
			target="$(HOME)/$${file#*/}"; \
			[ -e "$$target" ] && cp "$$target" "$(HOME)/.dotfiles.backup/" 2>/dev/null || true; \
		done; \
	done
	@# Remove symlinks that might exist from previous stow installations
	@if command -v stow >/dev/null 2>&1; then \
		for pkg in $(COMMON_PACKAGES) $(PLATFORM_PACKAGE); do \
			[ ! -d "$$pkg" ] && continue; \
			stow -D $$pkg -t $(HOME) 2>/dev/null || true; \
		done; \
	fi

install:
	@echo "Installing dotfiles with stow..."
	@if ! command -v stow >/dev/null 2>&1; then \
		echo "Error: GNU Stow is not installed. Please install it first."; \
		echo "  macOS: brew install stow"; \
		echo "  Linux: sudo pacman -S stow (or equivalent)"; \
		exit 1; \
	fi
	@for pkg in $(COMMON_PACKAGES) $(PLATFORM_PACKAGE); do \
		[ ! -d "$$pkg" ] && continue; \
		[ $(VERBOSE) -ne 0 ] && echo "Stowing $$pkg"; \
		stow --no-folding --adopt $$pkg -t $(HOME); \
	done

migrate:
	@echo "Migrating to stow-based dotfiles management..."
	@if ! command -v stow >/dev/null 2>&1; then \
		echo "Error: GNU Stow is not installed. Please install it first."; \
		echo "  macOS: brew install stow"; \
		echo "  Linux: sudo pacman -S stow (or equivalent)"; \
		exit 1; \
	fi
	@# Remove existing symlinks that point to old dotfiles structure
	@echo "Cleaning up old symlinks..."
	@find $(HOME) -maxdepth 3 -type l -exec sh -c 'readlink "$$1" | grep -q "\.dotfiles/\." && rm "$$1"' _ {} \; 2>/dev/null || true
	@# Remove empty directories that might be left behind
	@find $(HOME)/.config -type d -empty -delete 2>/dev/null || true
	@# Now install with stow
	@for pkg in $(COMMON_PACKAGES) $(PLATFORM_PACKAGE); do \
		[ ! -d "$$pkg" ] && continue; \
		[ $(VERBOSE) -ne 0 ] && echo "Stowing $$pkg"; \
		stow --no-folding $$pkg -t $(HOME); \
	done

unstow:
	@echo "Removing dotfiles with stow..."
	@if command -v stow >/dev/null 2>&1; then \
		for pkg in $(COMMON_PACKAGES) $(PLATFORM_PACKAGE); do \
			[ ! -d "$$pkg" ] && continue; \
			[ $(VERBOSE) -ne 0 ] && echo "Unstowing $$pkg"; \
			stow -D $$pkg -t $(HOME); \
		done; \
	else \
		echo "Error: GNU Stow is not installed."; \
	fi

scripts:
	@echo "Installing my scripts..."
	@if [ ! -d ~/.scripts ]; then \
		git clone https://github.com/fsmiamoto/scripts.git ~/.scripts; \
	else \
		echo "Scripts directory already exists, skipping..."; \
	fi

# Personal Herdr plugins (Projects, Attention); bindings live in common/.config/herdr/config.toml.
herdr-extensions:
	@echo "Installing herdr extensions..."
	@if ! command -v herdr >/dev/null 2>&1; then \
		echo "herdr is not installed, skipping"; \
	else \
		if [ ! -d ~/Code/herdr-extensions ]; then \
			git clone https://github.com/fsmiamoto/herdr-extensions.git ~/Code/herdr-extensions; \
		fi; \
		herdr plugin link ~/Code/herdr-extensions/projects --enabled; \
		herdr plugin link ~/Code/herdr-extensions/attention --enabled; \
	fi

packages:
	@echo "Installing packages..."
ifeq ($(UNAME_S),Darwin)
	@if [ -f $(PACKAGE_FILE) ]; then \
		grep -E '^tap ' $(PACKAGE_FILE) | cut -d'"' -f2 | xargs -n1 brew trust; \
		brew bundle --file=$(PACKAGE_FILE); \
	else \
		echo "$(PACKAGE_FILE) not found, skipping package installation"; \
	fi
else
	$(PACKAGE_MANAGER) --needed - < $(PACKAGE_FILE)
endif

dump:
	@echo "Updating package list..."
ifeq ($(UNAME_S),Darwin)
	@brew bundle dump --file=$(PACKAGE_FILE) --force
	@echo "$(PACKAGE_FILE) updated with current packages"
else
	@pacman -Qqe > $(PACKAGE_FILE)
	@echo "$(PACKAGE_FILE) updated with current packages"
endif

homebrew:
	@echo "Installing Homebrew..."
ifeq ($(UNAME_S),Darwin)
	@if command -v brew >/dev/null 2>&1; then \
		echo "Homebrew already installed"; \
	else \
		/bin/bash -c "$$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"; \
	fi
else
	@echo "Homebrew installation is only supported on macOS"
endif

defaults:
ifeq ($(UNAME_S),Darwin)
	@echo "Updating MacOS defaults..."
	@defaults write NSGlobalDomain AppleShowAllExtensions -bool true
	@defaults write com.apple.dock autohide -bool true
	@defaults write NSGlobalDomain _HIHideMenuBar -bool true
	@defaults write com.apple.screencapture type -string "png"
	@mkdir -p "$$HOME/Documents/Screenshots"
	@defaults write com.apple.screencapture location -string "$$HOME/Documents/Screenshots"
	@# AeroSpace is more stable when all displays share one macOS Space (logout required).
	@defaults write com.apple.spaces spans-displays -bool true
	@killall SystemUIServer 2>/dev/null || true

	@defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool false
	@defaults write com.apple.finder ShowHardDrivesOnDesktop -bool false
	@defaults write com.apple.finder ShowMountedServersOnDesktop -bool false
	@defaults write com.apple.finder ShowRemovableMediaOnDesktop -bool false
	@defaults write com.apple.Finder AppleShowAllFiles -bool true

	@# Neutralize Cmd+M: remap Minimize to an unreachable chord (Ctrl+Opt+Shift+Cmd+M)
	@defaults write NSGlobalDomain NSUserKeyEquivalents -dict-add "Minimize" "@~^\$$m"
	@defaults write NSGlobalDomain NSUserKeyEquivalents -dict-add "Minimize All" "@~^\$$m"

	@defaults write net.ichi2.anki NSAppSleepDisabled -bool true
	@defaults write org.qt-project.Qt.QtWebEngineCore NSAppSleepDisabled -bool true

else
	@echo "Not on MacOS, skipping"
endif

theme-colors:
ifeq ($(UNAME_S),Darwin)
	@python3 ./macos/.config/sketchybar/scripts/update_colors.py
else
	@echo "sketchybar is only available on macOS"
endif

cargo-tools:
	@echo "Installing cargo tools..."
	@export PATH="$$HOME/.cargo/bin:$$PATH"; \
	if ! command -v cargo >/dev/null 2>&1; then \
		if command -v rustup >/dev/null 2>&1; then \
			echo "Bootstrapping stable Rust toolchain with rustup..."; \
			rustup default stable; \
		else \
			echo "Installing rustup + stable Rust toolchain..."; \
			curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | \
				sh -s -- -y --profile minimal --default-toolchain stable --no-modify-path; \
		fi; \
	fi; \
	if ! command -v cargo >/dev/null 2>&1; then \
		echo "Error: cargo bootstrap failed."; \
		exit 1; \
	fi; \
	for tool in $(CARGO_TOOLS); do \
		if [ $(FORCE) -eq 0 ] && command -v $$tool >/dev/null 2>&1; then \
			echo "$$tool already installed, skipping (use FORCE=1 to reinstall)"; \
		else \
			cargo install --git https://github.com/fsmiamoto/$$tool --locked --force || exit 1; \
		fi; \
	done

# Repo guardrail: shellcheck + skills lock drift on commit.
hooks:
	@git config core.hooksPath .githooks

sync-skills:
	@echo "Syncing agent skills with mansk..."
	@if ! command -v mansk >/dev/null 2>&1; then \
		echo "Error: mansk is not installed. Run 'make cargo-tools' first."; \
		exit 1; \
	fi
	@mansk sync
	@if command -v sakana >/dev/null 2>&1; then $(MAKE) sync-sakana; fi

sync-sakana:
	@python3 sakana/sync_skills.py
	@mkdir -p $(HOME)/.local/bin
	@if [ -e "$(HOME)/.local/bin/sakana-bg" ] && [ ! -L "$(HOME)/.local/bin/sakana-bg" ]; then \
		echo "Keeping existing ~/.local/bin/sakana-bg (not a symlink)"; \
	else \
		ln -sfn "../../.dotfiles/sakana/bin/sakana-bg" "$(HOME)/.local/bin/sakana-bg"; \
	fi

sakana-middleware:
	@bash sakana/install-middleware.sh

.PHONY: backup install migrate unstow packages dump scripts config homebrew defaults theme-colors sync-skills sync-sakana sakana-middleware cargo-tools herdr-extensions hooks
