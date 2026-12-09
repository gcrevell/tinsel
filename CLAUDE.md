# Tinsel

SwiftUI app that controls Twinkly lights over their local API. See the README for how to build and test a change.

- `Tinsel/` is the app's views.
- `TinselUITests/` taps through the app. Launch it with `XCUIApplication.demo()`, so a test never reaches a real light.
- `TinselKit/` is a Swift package with everything that doesn't need UIKit or SwiftUI, so it's tested with `swift test` on the Mac. `Light/` talks to one light's `/xled/v1` API. Its tests use `FakeLight`, an in-memory stand-in for that API; add to it when you add a call. `Model/AppModel` is the app's state: the saved lights and groups (`Library/`), and what each light last said.

## Things that are easy to get wrong

- The project uses a synchronized folder group, so files added under `Tinsel/` are picked up without editing `project.pbxproj`.
- The app's permission prompts are `INFOPLIST_KEY_*` build settings. `Tinsel/Info.plist` holds only what those can't set (App Transport Security), and is left out of the synchronized group so it isn't copied as a resource.
- This repo is public. Keep light addresses, network names, layouts from a real tree, team IDs and personal domains out of it.
- The app is named Tinsel, not after Twinkly, which is a trademark. Name Twinkly only to say which lights it works with.
- Signing in to a light ends any other session on it, Home Assistant's included. `Light` signs in only when a call needs a token, and signs in again once after a 401.
- Don't set `DEVELOPMENT_TEAM` in the project, or a bundle ID that names a person. The team is picked in Xcode. `scripts/testflight` takes `BUNDLE_ID` from the environment or `.env` and passes it as the `TINSEL_BUNDLE_ID` build setting. The app's `PRODUCT_BUNDLE_IDENTIFIER` is `$(TINSEL_BUNDLE_ID)` so that one setting changes only the app.
- Leave `CURRENT_PROJECT_VERSION` at 1. `scripts/testflight` sets the build number for each upload.
- `scripts/testflight`, `ExportOptions.plist` and the TestFlight action in `t3.json` are copied from gcrevell/ios-template and shared with the other iOS apps. Change them there, then copy them here; put what only Tinsel needs in `scripts/testflight.conf`. `template-sync <repo> --ios` reports a copy that differs.
- `ITSAppUsesNonExemptEncryption` is `NO` because the app only uses plain HTTP and UDP. If it ever uses HTTPS, CryptoKit or other encryption, revisit that answer.
- The app icon is drawn in `docs/app-icon.svg`. After changing it, export `Tinsel/Assets.xcassets/AppIcon.appiconset/AppIcon.png` at 1024×1024 with no alpha channel, or App Store Connect rejects the upload.
- It targets iOS 27.0. Raise `IPHONEOS_DEPLOYMENT_TARGET` only when an API needs it, and then the README's requirements too.
