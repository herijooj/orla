.PHONY: dev check test deploy

dev:
	ORLA_SHELL_DIR="$(CURDIR)/shell" nix run .

check:
	nix flake check

test:
	PATH="$$(nix build --no-link --print-out-paths)/bin:$$PATH" bash tests/smoke.sh

# Deployments are personal. The hook takes the absolute checkout as its sole argument.
deploy:
	@hook="$${ORLA_DEPLOY:-$${XDG_CONFIG_HOME:-$$HOME/.config}/orla/deploy}"; \
	test -x "$$hook" || { echo "Set ORLA_DEPLOY to your own deployment script." >&2; exit 1; }; \
	exec "$$hook" "$(CURDIR)"
