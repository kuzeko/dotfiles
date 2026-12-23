# Links this repository's files into place: dotfiles into $HOME, bin/ scripts
# onto PATH, etc/ into /etc. make help lists the targets.
SHELL := bash
UNAME := $(shell uname -s)

# A server gets the shell and git setup only: no X11, i3, fonts, or the
# .dockerfunc wrappers, which shadow real commands such as htop and aws with
# `docker run` of third-party images. Override with `make PROFILE=desktop`.
ifeq ($(UNAME), Darwin)
	PROFILE ?= desktop
else
	PROFILE ?= server
endif

# Dot-named entries at the top of the repository that make dotfiles never
# links into $HOME: git and CI files, agent and scratch folders, folders whose
# entries are linked one by one, files only make reads, and editor or Finder
# litter. Anything deeper than the top is never linked by this search: a
# target links it explicitly. One name per line keeps diffs to one line.
DOTFILES_EXCLUDE :=
DOTFILES_EXCLUDE += .git
DOTFILES_EXCLUDE += .github
DOTFILES_EXCLUDE += .gitignore
DOTFILES_EXCLUDE += .claude
DOTFILES_EXCLUDE += .temp
DOTFILES_EXCLUDE += .config
DOTFILES_EXCLUDE += .gnupg
DOTFILES_EXCLUDE += .excludes
DOTFILES_EXCLUDE += .DS_Store
DOTFILES_EXCLUDE += .*.swp

SERVER_SKIP := .dockerfunc .fonts .i3 .irssi .urxvt .Xdefaults .Xprofile \
	.Xresources .xsessionrc .gitconfig .bash_sessions_disable
ifeq ($(PROFILE), server)
	DOTFILES_SKIP := $(foreach f,$(SERVER_SKIP),-not -name "$(f)")
endif

# Where make bin links bin/: a server shares the scripts with every user, so
# /usr/local/bin with sudo; a desktop is one person's, so ~/.local/bin, which
# .path puts first on PATH.
ifeq ($(PROFILE), server)
	BIN_DIR := /usr/local/bin
	BIN_SUDO := sudo
else
	BIN_DIR := $(HOME)/.local/bin
	BIN_SUDO :=
endif

# The home directories make dotfiles and make bin write links into, rather
# than linking.
LINKED_HOME_DIRS := $(HOME)/.gnupg
ifneq ($(PROFILE), server)
	LINKED_HOME_DIRS += $(HOME)/.config $(HOME)/.local/share $(HOME)/.local/bin
endif

# mkdir -p succeeds on a link to a directory, so a home directory left as a
# link into this repository by an older install would put every link made
# there, and every file tools write there, into the repository. Stop rather
# than repair: moving what tools wrote there is the user's call. A directory
# that does not exist yet is checked through its nearest existing parent.
link_guard = repo=$$(cd $(CURDIR) && pwd -P); \
	for d in $(1); do \
		p=$$d; \
		while [ ! -e "$$p" ] && [ ! -L "$$p" ]; do p=$$(dirname "$$p"); done; \
		real=$$(cd "$$p" 2>/dev/null && pwd -P) || continue; \
		case "$$real/" in "$$repo/"*) \
			echo "$$d is inside this repository: $$p resolves to $$real." >&2; \
			echo "Replace $$p with a real directory, move into it what tools wrote there, and run make again." >&2; \
			exit 1;; \
		esac; \
	done

# bin/ scripts that only run on one platform. generate-go-project-files
# edits files with GNU sed -i, which macOS's BSD sed rejects.
LINUX_ONLY_BIN := browser-exec check-kconfig createvm fancy-i3lock htotheizzo \
	setup-tor-iptables update-firmware update-iwlwifi generate-go-project-files
MACOS_ONLY_BIN := macos-defaults
ifeq ($(UNAME), Darwin)
	BIN_SKIP := $(foreach f,$(LINUX_ONLY_BIN),-not -name "$(f)")
else
	BIN_SKIP := $(foreach f,$(MACOS_ONLY_BIN),-not -name "$(f)")
endif

.PHONY: all
all: bin dotfiles requirements config ## Installs the bin directory files and the dotfiles but not etc because they are dangerous.

.PHONY: bin
bin: ## Installs the bin directory files.
	@$(call link_guard,$(BIN_DIR))
	# add aliases for things in bin
	$(BIN_SUDO) mkdir -p $(BIN_DIR)
	for file in $(shell find $(CURDIR)/bin -type f -not -name "*-backlight" -not -name ".*.swp" $(BIN_SKIP)); do \
		f=$$(basename $$file); \
		if ! grep -qFx "bin/$$f" $(CURDIR)/.excludes; then \
			$(BIN_SUDO) ln -sf $$file $(BIN_DIR)/$$f; \
		fi \
	done

.PHONY: dotfiles
dotfiles: ## Installs the dotfiles.
	@$(call link_guard,$(LINKED_HOME_DIRS))
	# Clean any macOS DS_Store file first
	find . -type f -name '*.DS_Store' -ls -delete
	# add aliases for dotfiles
	for file in $(shell find $(CURDIR) -mindepth 1 -maxdepth 1 -name ".*" $(foreach f,$(DOTFILES_EXCLUDE),-not -name "$(f)") $(DOTFILES_SKIP)); do \
		f=$$(basename $$file); \
		ln -sfn $$file $(HOME)/$$f; \
	done;
	mkdir -p -m 700 $(HOME)/.gnupg;
	gpg --list-keys || true;
	ln -sfn $(CURDIR)/.gnupg/gpg.conf $(HOME)/.gnupg/gpg.conf;
	ln -sfn $(CURDIR)/.gnupg/gpg-agent.conf $(HOME)/.gnupg/gpg-agent.conf;
	ln -sfn $(CURDIR)/gitignore $(HOME)/.gitignore;
	ln -sfn $(CURDIR)/.gittemplates $(HOME)/.gittemplates;
	git update-index --skip-worktree $(CURDIR)/.gitconfig;
	ln -snf $(CURDIR)/.bash_profile $(HOME)/.profile;
ifeq ($(PROFILE), server)
	# The account is shared, so ~/.gitconfig is a real file that includes the
	# repository's one: `git config --global` then never writes into the
	# repository. Nobody's identity or signing key lives here; see
	# docs/shared-server.md.
	# Later entries win, so the include must come before the two settings. A
	# file this target did not write (no include of the repository's file) may
	# set them above where the include would land: move it aside and start
	# fresh. A file it wrote already has them in order.
	if [ -L $(HOME)/.gitconfig ]; then rm $(HOME)/.gitconfig; fi
	if [ -f $(HOME)/.gitconfig ] && ! git config --file $(HOME)/.gitconfig --get-all include.path | grep -qxF $(CURDIR)/.gitconfig; then \
		backup=$(HOME)/.gitconfig.before-dotfiles-$$(date +%Y%m%d_%H%M%S); \
		mv $(HOME)/.gitconfig "$$backup"; \
		echo "Moved the existing ~/.gitconfig to $$backup: copy back what you need with git config --global."; \
	fi
	if [ ! -f $(HOME)/.gitconfig ]; then git config --file $(HOME)/.gitconfig include.path $(CURDIR)/.gitconfig; fi
	git config --file $(HOME)/.gitconfig user.useConfigOnly true
	git config --file $(HOME)/.gitconfig commit.gpgsign false
else
	# Link entries into ~/.config one by one: it usually exists already, and
	# linking the directory itself would make applications write into the
	# repository.
	mkdir -p $(HOME)/.config;
	ln -snf $(CURDIR)/.config/fontconfig $(HOME)/.config/fontconfig;
	ln -snf $(CURDIR)/.i3 $(HOME)/.config/sway;
	mkdir -p $(HOME)/.local/share;
	ln -snf $(CURDIR)/.fonts $(HOME)/.local/share/fonts;
	# .path puts it on PATH; it must exist before an installer such as Codex
	# checks PATH, or that installer appends its own line to the shell
	# profile (~/.bash_profile on macOS, ~/.bashrc on Linux).
	mkdir -p $(HOME)/.local/bin;
	@echo "Before installing anything else, run exec bash -l in this terminal (or close every terminal and open a new one), so that ~/.local/bin is on PATH."
endif
	#mkdir -p $(HOME)/Pictures;
	#ln -snf $(CURDIR)/central-park.jpg $(HOME)/Pictures/central-park.jpg;

.PHONY: etc
etc: ## Installs the etc directory files.
	@[ "$(UNAME)" = Linux ] || { echo "make etc is for Linux only" >&2; exit 1; }
	@# etc/ is a laptop's system config (systemd-networkd, Tor, X11): on a
	@# server it would replace the network setup.
	@[ "$(PROFILE)" != server ] || { echo "make etc is for the desktop profile only; review etc/, then run make etc PROFILE=desktop" >&2; exit 1; }
	sudo mkdir -p /etc/docker/seccomp
	for file in $(shell find $(CURDIR)/etc -type f -not -name ".*.swp"); do \
		f=$$(echo $$file | sed -e 's|$(CURDIR)||'); \
		sudo mkdir -p $$(dirname $$f); \
		sudo ln -f $$file $$f; \
	done
	systemctl --user daemon-reload || true
	sudo systemctl daemon-reload

	# https://github.com/systemd/systemd/issues/9450
	if [ -f /run/systemd/resolve/stub-resolv.conf ]; then \
		sudo ln -snf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf; \
	fi

.PHONY: keygen
keygen: ## Generates SSH key if this is not already present.
	@[ -f .extra ] || { echo "Create .extra first: copy extra.example and fill in GMAIL" >&2; exit 1; }
	mailaddr=$$(grep -e 'export GMAIL=' .extra | sed -e 's|export GMAIL=||'); \
	echo "Mail address set to $$mailaddr in .extra"; \
	ssh-keygen -o -a 100 -t ed25519 -f ~/.ssh/id_ed25519 -C  $$(echo $$mailaddr)


.PHONY: requirements
requirements: ## Checks for commands to be installed.
	@missing=0; \
	for cmd in 'mapfile' 'git-lfs' 'screen' 'htop' 'gpg-connect-agent' 'unzip' $(if $(filter desktop,$(PROFILE)),'docker' $(if $(filter Linux,$(UNAME)),'xclip')); do \
		command -v $$cmd >/dev/null 2>&1 || { echo >&2 "$$cmd is not installed."; missing=1; } \
	done; \
	if [ $$missing -eq 0 ]; then echo "All required commands are installed."; fi
ifeq ($(PROFILE), desktop)
	@ls $(HOME)/.ssh/id_* >/dev/null 2>&1 || echo "You need to setup SSH keys, use make keygen";
else
	@command -v docker >/dev/null 2>&1 || echo "Suggested, not required: docker is not installed, see https://docs.docker.com/engine/install/"
endif

.PHONY: config
config: ## Shows how to configure basic stuff
	@echo "Configure .excludes file";
	@echo "";
	@sed -e 's/# //' .excludes;
	@echo "";
	@echo "Configure .extra file: copy extra.example to .extra and fill it in"
	@echo "";
	@sed -e 's/# //' extra.example;

.PHONY: test
test: shellcheck ## Runs all the tests on the files in the repository.

# if this session isn't interactive, then we don't want to allocate a
# TTY, which would fail, but if it is interactive, we do want to attach
# so that the user can send e.g. ^C through.
INTERACTIVE := $(shell [ -t 0 ] && echo 1 || echo 0)
ifeq ($(INTERACTIVE), 1)
	DOCKER_FLAGS += -t
endif

.PHONY: shellcheck
shellcheck: ## Runs the shellcheck tests on the scripts.
	# test.sh needs shellcheck and file; without them, use the same Ubuntu
	# packages CI uses.
	if command -v shellcheck >/dev/null && command -v file >/dev/null; then \
		./test.sh; \
	else \
		docker run --rm -i $(DOCKER_FLAGS) \
			--name df-shellcheck \
			-v $(CURDIR):/usr/src:ro \
			--workdir /usr/src \
			ubuntu:24.04 bash -c 'apt-get update -qq && apt-get install -y -qq shellcheck file >/dev/null && ./test.sh'; \
	fi

.PHONY: help
help:
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-30s\033[0m %s\n", $$1, $$2}'
