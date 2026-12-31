# iOS sender implementation notes

Create an iOS App project in Xcode on macOS, then add this folder's Swift source. The first implementation milestone is native camera preview and capture capability discovery; WebRTC transport is a separate integration step.

## Capture requirements

- Use `AVCaptureDevice.DiscoverySession` to enumerate available wide/ultra-wide/telephoto cameras.
- Choose a supported `AVCaptureDevice.Format` whose dimensions and frame-rate ranges can satisfy 1920×1080 at 60 fps.
- Do not assume every lens supports 1080p60; query formats at runtime.
- Use `AVCaptureVideoDataOutput` and `AVAssetWriter` only for local capture/debugging. The live path should feed frames into WebRTC's video source and hardware H.264 encoder.
- Handle camera permission, thermal state, interruptions, orientation, and app lifecycle.

WebRTC iOS dependency and sender implementation are intentionally not included in this bootstrap because the package/version and Xcode target must be pinned and tested on a real iPhone before claiming a working build.
