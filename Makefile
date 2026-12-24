.PHONY: dev check test deploy status release

dev:
	ORLA_SHELL_DIR="$(CURDIR)/shell" nix run .

check:
	nix flake check

test:
	@out=$$(nix build --no-link --print-out-paths) && PATH="$$out/bin:$$PATH" bash tests/smoke.sh

# Keep the original one-argument deploy hook. Optional actions put the
# flag first so a legacy hook cannot mistake a status check for a deploy.
deploy status release:
	@hook="$${ORLA_DEPLOY:-$${XDG_CONFIG_HOME:-$$HOME/.config}/orla/deploy}"; \
	test -x "$$hook" || { echo "Set ORLA_DEPLOY to your own deployment script." >&2; exit 1; }; \
	exec "$$hook" $(if $(filter-out deploy,$@),--$@) "$$PWD"

deploy-%: export ORLA_REQUEST = $@
deploy-%:
	@hook="$${ORLA_DEPLOY:-$${XDG_CONFIG_HOME:-$$HOME/.config}/orla/deploy}"; \
	test -x "$$hook" || { echo "Set ORLA_DEPLOY to your own deployment script." >&2; exit 1; }; \
	exec "$$hook" "--$$ORLA_REQUEST" "$$PWD"
