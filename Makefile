.PHONY: app run test clean

app:
	scripts/build-app.sh

run: app
	-pkill -x NotchMio
	open build/NotchMio.app

test:
	swift test

clean:
	rm -rf .build build
