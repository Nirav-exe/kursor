.PHONY: build test app zip run probe clean

build:
	swift build

test:
	swift test

app:
	scripts/bundle.sh

zip:
	scripts/bundle.sh --zip

run: app
	open dist/Kursor.app

# Example: make probe ARGS="list"
probe:
	swift run kursor-probe $(ARGS)

clean:
	rm -rf .build dist
