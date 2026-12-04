# Tinsel

An iPhone and iPad app that controls Twinkly lights over the local network, with no cloud account. It groups lights so they act as one, maps where every LED is with the camera, and designs patterns that follow that 3D shape. So far it lists your lights and groups, shows what each is playing, and turns them on and off.

## Requirements

- Xcode 27 or later
- An iPhone or iPad on iOS 27 or later, on the same network as the lights
- An Apple ID signed in to Xcode. A free Personal Team is enough.

## Install on your iPhone

1. Open `Tinsel.xcodeproj` in Xcode.
2. Select the **Tinsel** target, open **Signing & Capabilities**, and pick your team under **Team**. If Xcode says the bundle ID is taken, change `com.tinsel.Tinsel` to something unique.
3. Connect your iPhone with a cable, or pair it over Wi-Fi in **Window › Devices and Simulators**, and select it as the run destination.
4. Press **⌘R**. The first time, iOS asks you to turn on **Developer Mode** (Settings › Privacy & Security › Developer Mode) and restart.

## Build and test a change

The code that talks to the lights is in the `TinselKit` package, and its tests run on the Mac against a fake light:

```sh
swift test --package-path TinselKit
```

Build the app for the simulator from the command line:

```sh
xcodebuild -project Tinsel.xcodeproj -scheme Tinsel \
  -destination 'generic/platform=iOS Simulator' build
```

The build should finish with no warnings.

The UI tests in `TinselUITests` tap through the app on the demo lights, so they never change a real light. Each one keeps a screenshot in the result bundle:

```sh
rm -rf ui.xcresult shots
xcodebuild test -project Tinsel.xcodeproj -scheme Tinsel \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' \
  -only-testing:TinselUITests -resultBundlePath ui.xcresult
xcrun xcresulttool export attachments --path ui.xcresult --output-path shots
```

To try the app without lights, or to take screenshots, add `-demo` to the scheme's **Arguments Passed On Launch**: Tinsel then uses four lights that exist only in memory, two of them grouped as a tree, and doesn't touch your saved lights.

Run it on the iPhone 18 Pro Max and iPad mini simulators, and check that each screen you changed looks right on both, in light and dark.
