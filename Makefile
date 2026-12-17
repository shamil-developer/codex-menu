.DEFAULT_GOAL := help

APP := dist/Codex Menu.app

.PHONY: help build test run

help:
	@printf '%s\n' 'make build  Build the macOS app.' \
	                 'make test   Run the unit tests.' \
	                 'make run    Build and open the app.'

build:
	./build.sh

test:
	./test.sh

run: build
	/usr/bin/open "$(APP)"
