.PHONY: build test app universal release run install clean

INSTALL_DIR ?= /Applications
export CLANG_MODULE_CACHE_PATH := $(CURDIR)/.build/clang-cache

build:
	swift build --disable-sandbox

test:
	swift test --disable-sandbox

app:
	bash Scripts/build_app.sh

universal:
	bash Scripts/build_app.sh --universal

release: universal
	bash Scripts/package_release.sh

run: app
	open dist/NotchBar.app

install: app
	swift -module-cache-path "$(CLANG_MODULE_CACHE_PATH)" Scripts/install_app.swift dist/NotchBar.app "$(INSTALL_DIR)"

clean:
	rm -rf .build dist
