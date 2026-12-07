APP_NAME = AsciiDesk
VERSION ?= 1.0.0
BUILD_DIR = .build/release
APP_BUNDLE = $(APP_NAME).app
INFO_PLIST = Resources/Info.plist
DIST_DIR = dist
DMG_NAME = $(APP_NAME)-$(VERSION).dmg
DMG_STAGING = $(DIST_DIR)/dmg

.PHONY: build run app install dmg clean

build:
	swift build -c release

run: build
	$(BUILD_DIR)/$(APP_NAME)

app: build
	test -f $(INFO_PLIST)
	rm -rf $(APP_BUNDLE)
	mkdir -p $(APP_BUNDLE)/Contents/MacOS $(APP_BUNDLE)/Contents/Resources
	cp $(BUILD_DIR)/$(APP_NAME) $(APP_BUNDLE)/Contents/MacOS/$(APP_NAME)
	cp $(INFO_PLIST) $(APP_BUNDLE)/Contents/Info.plist
	cp $(INFO_PLIST) $(APP_BUNDLE)/Contents/Resources/Info.plist
	/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $(VERSION)" $(APP_BUNDLE)/Contents/Info.plist
	/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(VERSION)" $(APP_BUNDLE)/Contents/Info.plist
	codesign --force --deep --sign - $(APP_BUNDLE)
	@echo "Built $(APP_BUNDLE)"

install: app
	rm -rf /Applications/$(APP_BUNDLE)
	cp -R $(APP_BUNDLE) /Applications/

# Create a compressed disk image with an Applications shortcut for drag-and-drop install.
dmg: app
	rm -rf $(DMG_STAGING)
	mkdir -p $(DMG_STAGING)
	cp -R $(APP_BUNDLE) $(DMG_STAGING)/
	ln -s /Applications $(DMG_STAGING)/Applications
	rm -f $(DIST_DIR)/$(DMG_NAME)
	hdiutil create -volname "$(APP_NAME)" -srcfolder $(DMG_STAGING) -ov -format UDZO $(DIST_DIR)/$(DMG_NAME)
	rm -rf $(DMG_STAGING)
	@echo "Created $(DIST_DIR)/$(DMG_NAME)"

clean:
	swift package clean
	rm -rf $(APP_BUNDLE)
	rm -rf $(DIST_DIR)
