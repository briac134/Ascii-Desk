APP_NAME = AsciiDesk
BUILD_DIR = .build/release
APP_BUNDLE = $(APP_NAME).app
INFO_PLIST = Resources/Info.plist

.PHONY: build run app install clean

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
	codesign --force --deep --sign - $(APP_BUNDLE)
	@echo "Built $(APP_BUNDLE)"

install: app
	rm -rf /Applications/$(APP_BUNDLE)
	cp -R $(APP_BUNDLE) /Applications/

clean:
	swift package clean
	rm -rf $(APP_BUNDLE)
