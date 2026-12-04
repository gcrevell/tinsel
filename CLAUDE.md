# Tinsel

SwiftUI app that controls Twinkly lights over their local API. See the README for how to build and test a change.

## Things that are easy to get wrong

- The project uses a synchronized folder group, so files added under `Tinsel/` are picked up without editing `project.pbxproj`.
- This repo is public. Keep light addresses, network names, layouts from a real tree, team IDs and personal domains out of it.
- The app is named Tinsel, not after Twinkly, which is a trademark. Name Twinkly only to say which lights it works with.
- Don't set `DEVELOPMENT_TEAM` in the project. The team is picked in Xcode.
- It targets iOS 27.0. Raise `IPHONEOS_DEPLOYMENT_TARGET` only when an API needs it, and then the README's requirements too.
