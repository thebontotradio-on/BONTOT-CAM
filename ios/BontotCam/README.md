# iOS sender prototype

## Build environment

An iOS app must be built with Xcode on macOS. This repository cannot produce a signed iPhone app from Windows alone.

1. Create an iOS App project named `BontotCam` in Xcode (SwiftUI, iOS 15+).
2. Replace/add the Swift files in this folder and use the supplied `Info.plist` permission declarations.
3. From the `ios` folder run `pod install`, then open the generated `.xcworkspace`.
4. Set a unique bundle identifier and signing team.
5. Set the app's Signaling URL to the deployed WSS endpoint and enter the same room code as the OBS receiver.

## Current prototype limitations

- Camera sender source uses the GoogleWebRTC CocoaPods API and needs compilation against a pinned SDK/Xcode version.
- TURN is not configured; STUN-only connectivity is not guaranteed across mobile carriers, CGNAT and restrictive routers.
- The iOS sender is not yet validated on a physical iPhone 12.
- The selected camera format is chosen by available resolution and frame-rate capability; 1080p60 must be confirmed from runtime format data and measured stream stats.
- Pairing is currently a room string, not a secure production pairing mechanism.
