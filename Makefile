.PHONY: lint test sim project app entitlements ui

lint:
	sh Packages/ColorBook/Tools/checksums.sh
	swift format lint --strict -r App Sources Tests

test:
	swift test --parallel -Xswiftc -warnings-as-errors

# Plays bots against each other. Example: make sim DUELS=2000
sim:
	swift run -c release duel-sim $(or $(DUELS),400)

project:
	xcodegen generate

app: project
	xcodebuild build -scheme NothingButTheHue -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
	xcodebuild build -scheme NothingButTheHue -destination 'platform=macOS' CODE_SIGN_IDENTITY=-

# Checks that a signed build would carry the right entitlements, without signing one.
entitlements: project
	xcodebuild -showBuildSettings -scheme NothingButTheHue -sdk iphoneos HUE_SIGNED=YES \
		| grep -E '^ *CODE_SIGN_ENTITLEMENTS = Config/Hue\.entitlements$$'
	xcodebuild -showBuildSettings -scheme NothingButTheHue -sdk macosx HUE_SIGNED=YES \
		| grep -E '^ *CODE_SIGN_ENTITLEMENTS = Config/Hue-macOS\.entitlements$$'

# Example: make ui DEVICE='iPhone 17'
ui: project
	rm -rf .build/ui.xcresult .build/pictures
	xcodebuild test -scheme NothingButTheHue -destination 'platform=iOS Simulator,name=$(DEVICE)' \
		-resultBundlePath .build/ui.xcresult CODE_SIGNING_ALLOWED=NO
