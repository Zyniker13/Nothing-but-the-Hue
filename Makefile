.PHONY: lint test sim project app entitlements ui

lint:
	sh Packages/ColorBook/Tools/checksums.sh
	python3 -I Tools/check-store-text.py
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
	grep -q com.apple.developer.declared-age-range Config/Hue.entitlements
	grep -q com.apple.developer.declared-age-range Config/Hue-macOS.entitlements
	grep -q com.apple.developer.ubiquity-kvstore-identifier Config/Hue.entitlements
	grep -q com.apple.developer.ubiquity-kvstore-identifier Config/Hue-macOS.entitlements
	xcodebuild -showBuildSettings -scheme NothingButTheHue -sdk iphoneos HUE_SIGNED=YES \
		| grep -E '^ *CODE_SIGN_ENTITLEMENTS = Config/Hue\.entitlements$$'
	xcodebuild -showBuildSettings -scheme NothingButTheHue -sdk macosx HUE_SIGNED=YES \
		| grep -E '^ *CODE_SIGN_ENTITLEMENTS = Config/Hue-macOS\.entitlements$$'

ifeq ($(DEVICE),Mac)
UI_FLAGS = -destination 'platform=macOS' CODE_SIGN_IDENTITY=-
else
UI_FLAGS = -destination 'platform=iOS Simulator,name=$(DEVICE)' CODE_SIGNING_ALLOWED=NO
endif

# Examples: make ui DEVICE='iPhone 17', and make ui DEVICE=Mac
ui: project
	rm -rf .build/ui.xcresult .build/pictures
	xcodebuild test -scheme NothingButTheHue -resultBundlePath .build/ui.xcresult $(UI_FLAGS)
