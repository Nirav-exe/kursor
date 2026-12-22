.PHONY: build test app run release zip probe clean

build:
	swift build

test:
	swift test

# Development app: "dist-dev/Kursor Dev.app". Never touches dist/Kursor.app.
app:
	scripts/bundle.sh

run: app
	open "dist-dev/Kursor Dev.app"

# Release app: replaces dist/Kursor.app.
release:
	scripts/bundle.sh --release

zip:
	scripts/bundle.sh --release --zip

# Example: make probe ARGS="list"
probe:
	swift run kursor-probe $(ARGS)

# Leaves dist/ alone: it can hold the Kursor.app you use every day.
clean:
	rm -rf .build dist-dev
