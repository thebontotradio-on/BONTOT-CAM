# BONTOT CAM

Wireless iPhone camera → Windows/OBS receiver prototype. Target: 1920×1080 at 60 fps; cross-network operation.

> Status: bootstrap scaffold. This is not yet a production-ready camera app. The iOS capture/encode path, authenticated pairing, TURN deployment, and OBS end-to-end validation remain to be implemented and tested on real devices.

## Architecture

- `ios/`: native iOS sender (Swift + AVFoundation; WebRTC integration planned)
- `server/`: small WebSocket signaling service; it relays signaling only, never video
- `receiver/`: browser receiver intended to be opened as an OBS Browser Source
- `docs/`: build and deployment notes

Media is intended to travel peer-to-peer over WebRTC where possible. STUN helps discover network paths; TURN is required as a relay fallback when direct connectivity fails. Different Wi-Fi networks alone do not guarantee connectivity.

## Requirements

- Node.js 22+
- iPhone 12 running a supported iOS version
- Xcode on macOS to build/install the iOS app (Windows cannot compile an iOS app)
- Public HTTPS/WSS signaling endpoint
- STUN/TURN service for reliable cross-network operation
- OBS Studio with Browser Source enabled

## Run signaling service locally

```bash
cd server
npm install
npm start
```

Default signaling endpoint: `ws://localhost:8787`. For real cross-network use, deploy behind HTTPS/WSS and configure TURN. Do not expose the local development server directly to the public internet.

## OBS prototype

Start the server, then open `http://localhost:8787/receiver/` in an OBS Browser Source. The receiver UI is a scaffold until a compatible iOS WebRTC sender is implemented.

## Security notes

- Pairing codes must be short-lived, single-use, and rate-limited before production.
- Use TLS (HTTPS/WSS), authenticated sessions, and private TURN credentials.
- Never embed TURN secrets in a public iOS binary; use short-lived credentials from a backend.
- Do not reuse a fixed room ID in production.

## Milestones

1. Signaling and receiver shell.
2. Native iOS capture with AVFoundation and WebRTC H.264.
3. Secure QR/pair-code pairing.
4. TURN fallback and adaptive bitrate.
5. OBS Browser Source validation at 1080p60 across different networks.
6. Thermal, battery, reconnect, and 4-hour stability tests.
