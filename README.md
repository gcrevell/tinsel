# Tinsel

An iPhone and iPad app that controls Twinkly lights over the local network, with no cloud account. It groups lights so they act as one, maps where every LED is with the camera, and designs patterns that follow that 3D shape. So far it lists your lights and groups, shows each one's LEDs in 3D and what it's playing, turns them on and off, dims them, shows any color on them, and plays their built-in effects.

## Requirements

- Xcode 27 or later
- An iPhone or iPad on iOS 27 or later, on the same network as the lights
- An Apple ID signed in to Xcode. A free Personal Team is enough.

## Install on your iPhone

1. Open `Tinsel.xcodeproj` in Xcode.
2. Select the **Tinsel** target, open **Signing & Capabilities**, and pick your team under **Team**. If Xcode says the bundle ID is taken, change `com.tinsel.Tinsel` to something unique.
3. Connect your iPhone with a cable, or pair it over Wi-Fi in **Window › Devices and Simulators**, and select it as the run destination.
4. Press **⌘R**. The first time, iOS asks you to turn on **Developer Mode** (Settings › Privacy & Security › Developer Mode) and restart.

## Ship to TestFlight

Needs a paid Apple Developer Program membership, with your Apple ID signed in to Xcode (Settings › Accounts).

Once, in [App Store Connect](https://appstoreconnect.apple.com/apps), create the app: **+ › New App**, platform iOS, name **Tinsel**, a bundle ID, and any SKU (e.g. `tinsel`). The project's bundle ID is `com.tinsel.Tinsel`. To use your own, like `com.example.Tinsel`, pass it to the script as `TINSEL_BUNDLE_ID`. If the bundle ID isn't in the list, register it under [Identifiers](https://developer.apple.com/account/resources/identifiers/list) first. App Store names are unique, so if Tinsel is taken, use another name there, like Tinsel Lights. The home screen still shows Tinsel.

Then, for each build, from any branch:

```sh
TINSEL_BUNDLE_ID=<your bundle ID> scripts/testflight
```

Leave out `TINSEL_BUNDLE_ID` to use `com.tinsel.Tinsel`. To skip typing it, put `TINSEL_BUNDLE_ID=<your bundle ID>` in a `.env` file at the top of your checkout. Git ignores it, and builds from worktrees read it too. The script uses the team signed in to Xcode; if there's more than one, set `DEVELOPMENT_TEAM` to your team ID. It runs TinselKit's tests in a Release build and stops if any fail, then archives a Release build and uploads it. Xcode creates the distribution certificate and provisioning profile the first time. After App Store Connect finishes processing, which usually takes a few minutes, the build appears under **TestFlight**. Add yourself to an internal testing group there, then install it with the TestFlight app on your iPhone.

A build of a commit that the Version workflow tagged `v2026.12.19` is version 2026.12.19. A build from a branch is the next version `main` hasn't used this month, 2026.12.20 in that case. Build numbers count up from 1 for each version, and the script records each upload under `refs/testflight/` in your clone. `scripts/testflight --dry-run` prints the version and build number without building anything.

`scripts/testflight` is shared by all of gcrevell's iOS apps and must match `ios/testflight` in [gcrevell/workflows](https://github.com/gcrevell/workflows#iostestflight-upload-to-testflight), whose README explains the numbering in full. Change it there first. What's specific to Tinsel is in `scripts/testflight.conf`.

The app declares that it uses no non-exempt encryption, since it only talks to lights over plain HTTP and UDP on the local network, so builds don't stop at the export compliance question.

## Build and test a change

The code that talks to the lights is in the `TinselKit` package, and its tests run on the Mac against a fake light:

```sh
swift test --package-path TinselKit
```

TestFlight ships a Release build, which the compiler optimizes, and some bugs only show up there. `scripts/testflight` runs the tests in Release before it uploads. To run them that way yourself:

```sh
swift test --package-path TinselKit -c release -Xswiftc -enable-testing
```

Build the app for the simulator from the command line:

```sh
xcodebuild -project Tinsel.xcodeproj -scheme Tinsel \
  -destination 'generic/platform=iOS Simulator' build
```

The build should finish with no warnings.

The UI tests in `TinselUITests` tap through the app on the demo lights, so they never change a real light. Each one keeps a screenshot in the result bundle. They run on the simulator itself rather than a clone, so the screenshots take its appearance and status bar:

```sh
sim=$(xcrun simctl list devices available | grep -m1 'iPhone 18 Pro Max' | grep -oE '[0-9A-F-]{36}')
xcrun simctl bootstatus "$sim" -b
xcrun simctl status_bar "$sim" override --time 9:41
xcrun simctl ui "$sim" appearance dark
rm -rf ui.xcresult shots
xcodebuild test -project Tinsel.xcodeproj -scheme Tinsel \
  -destination "id=$sim" -parallel-testing-enabled NO \
  -only-testing:TinselUITests -resultBundlePath ui.xcresult
xcrun xcresulttool export attachments --path ui.xcresult --output-path shots
```

To try the app without lights, or to take screenshots, add `-demo` to the scheme's **Arguments Passed On Launch**: Tinsel then uses four lights that exist only in memory, two of them grouped as a tree, and doesn't touch your saved lights. Add `-unplug demo-porch` too, or any other demo light's host from `DemoLights.hosts`, to see how Tinsel shows a light it can't reach, or `-no-lights` to start with none saved, with the demo lights still there to add.

Run it on the iPhone 18 Pro Max and iPad mini simulators, and check that each screen you changed looks right on both, in light and dark. The tests in `SplitViewTests` only run on an iPad, so swap `'iPhone 18 Pro Max'` for `'iPad mini'` in the commands above to run them.
