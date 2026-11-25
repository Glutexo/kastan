SWIFT ?= swift

.DEFAULT_GOAL := build

.PHONY: build test test-live-idos

build:
	$(SWIFT) build

test:
	$(SWIFT) test

test-live-idos:
	KASTAN_RUN_LIVE_IDOS_TESTS=1 $(SWIFT) test --filter IDOSLiveTests
