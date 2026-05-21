# App Information

## Identity

App name: Dr. Kuwajerwala

Bundle identifier: `com.augustine.drkuwajerwala`

Xcode scheme: `DrKuwajerwala`

Project file: `ios/DrKuwajerwala.xcodeproj`

## Technical Details

The app is a native SwiftUI iOS application using Swift 6.0. It targets iOS 18.0 and supports iPhone and iPad simulator/device builds.

The project has no special device-data entitlements. App resources live under `ios/DrKuwajerwala/Resources`.

## Verification

A full simulator debug build completed successfully on May 21, 2026:

```sh
xcodebuild -project ios/DrKuwajerwala.xcodeproj -scheme DrKuwajerwala -sdk iphonesimulator -configuration Debug build
```

The exported GitHub folder was also checked for old app-name remnants. No old app-name text or file paths remain in the packaged project.
