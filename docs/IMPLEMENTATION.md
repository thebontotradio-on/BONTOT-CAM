# Implementation plan

## Signaling protocol

All messages are JSON over WSS. The signaling service only forwards SDP and ICE messages between one `sender` and one `receiver` in a room.

- `join`: `{type, room, role}`
- `offer` / `answer`: `{type, data: RTCSessionDescriptionInit}`
- `ice`: `{type, data: RTCIceCandidateInit}`
- server events: `joined`, `peer-joined`, `peer-left`, `error`

## Production gaps (must close before live use)

1. Pair-code generation, expiry, one-time use, authentication and rate limiting.
2. WSS/TLS deployment and origin validation.
3. TURN server with time-limited credentials; STUN-only is not reliable across all NATs.
4. iOS WebRTC sender using AVFoundation capture and H.264 hardware encoding.
5. Receiver ICE candidate queueing (candidates arriving before remote description), renegotiation, reconnect and cleanup.
6. Adaptive bitrate and resolution; start around 6–8 Mbps for 1080p60, then validate actual uplink and stability.
7. OBS Browser Source compatibility tests on the exact OBS/CEF version.
8. Four-hour soak test, thermal and battery tests on iPhone 12.

## Acceptance tests

- Sender and receiver on different networks.
- Direct ICE succeeds where possible; TURN relay works when direct path is blocked.
- 1080p60 sustained with measured frame drops, RTT, bitrate and reconnect behavior.
- OBS receives video after browser source refresh and after temporary network interruption.
