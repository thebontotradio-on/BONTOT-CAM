import SwiftUI
import AVFoundation
import WebRTC

@MainActor
final class CameraSender: NSObject, ObservableObject {
    @Published var roomCode = ""
    @Published var signalingURL = "wss://YOUR-SIGNALING-HOST"
    @Published var status = "Idle"
    @Published var isConnected = false
    @Published var cameraName = "Back camera · wide"

    private var socket: URLSessionWebSocketTask?
    private let session = URLSession(configuration: .default)
    private var factory: RTCPeerConnectionFactory!
    private var peer: RTCPeerConnection?
    private var capturer: RTCCameraVideoCapturer?
    private var videoSource: RTCVideoSource?
    private var videoTrack: RTCVideoTrack?
    private var pendingCandidates: [RTCIceCandidate] = []

    override init() {
        super.init()
        RTCInitializeSSL()
        let encoder = RTCDefaultVideoEncoderFactory()
        let decoder = RTCDefaultVideoDecoderFactory()
        factory = RTCPeerConnectionFactory(encoderFactory: encoder, decoderFactory: decoder)
    }

    func connect() {
        guard let url = URL(string: signalingURL),
              ["ws", "wss"].contains(url.scheme ?? ""),
              roomCode.range(of: "^[A-Za-z0-9_-]{6,32}$", options: .regularExpression) != nil else {
            status = "Check signaling URL and room code (6–32 characters)."
            return
        }
        status = "Connecting to signaling…"
        socket = session.webSocketTask(with: url)
        socket?.resume()
        send(["type": "join", "room": roomCode, "role": "sender"])
        receiveMessages()
    }

    func disconnect() {
        socket?.cancel(with: .normalClosure, reason: nil)
        socket = nil
        peer?.close()
        peer = nil
        capturer?.stopCapture()
        capturer = nil
        isConnected = false
        status = "Disconnected"
    }

    private func send(_ object: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8) else { return }
        socket?.send(.string(text)) { [weak self] error in
            if let error { Task { @MainActor in self?.status = "Signaling send failed: \(error.localizedDescription)" } }
        }
    }

    private func receiveMessages() {
        socket?.receive { [weak self] result in
            guard let self else { return }
            Task { @MainActor in
                switch result {
                case .failure(let error):
                    self.status = "Signaling disconnected: \(error.localizedDescription)"
                    self.isConnected = false
                case .success(let message):
                    if case .string(let text) = message,
                       let data = text.data(using: .utf8),
                       let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        self.handle(object)
                    }
                    if self.socket != nil { self.receiveMessages() }
                @unknown default: break
                }
            }
        }
    }

    private func handle(_ message: [String: Any]) {
        switch message["type"] as? String {
        case "joined":
            status = "Joined room. Waiting for OBS receiver…"
        case "peer-joined":
            status = "Receiver found. Preparing camera…"
            prepareCameraAndPeer()
        case "offer":
            guard let sdp = message["data"] as? [String: Any],
                  let value = sdp["sdp"] as? String else { return }
            let description = RTCSessionDescription(type: .offer, sdp: value)
            peer?.setRemoteDescription(description) { [weak self] error in
                guard let self else { return }
                if let error { Task { @MainActor in self.status = "Offer error: \(error.localizedDescription)" }; return }
                self.peer?.answer(for: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)) { answer, error in
                    guard let answer, error == nil else { return }
                    self.peer?.setLocalDescription(answer) { _ in
                        Task { @MainActor in self.send(["type": "answer", "data": ["type": "answer", "sdp": answer.sdp]]) }
                    }
                }
            }
        case "ice":
            guard let value = message["data"] as? [String: Any],
                  let candidate = value["candidate"] as? String else { return }
            let ice = RTCIceCandidate(sdp: candidate,
                                      sdpMLineIndex: Int32(value["sdpMLineIndex"] as? Int ?? 0),
                                      sdpMid: value["sdpMid"] as? String)
            if peer?.remoteDescription != nil { peer?.add(ice) }
            else { pendingCandidates.append(ice) }
        case "peer-left":
            status = "Receiver disconnected."
            isConnected = false
        case "error":
            status = message["message"] as? String ?? "Signaling error"
        default: break
        }
    }

    private func prepareCameraAndPeer() {
        guard peer == nil else { return }
        let config = RTCConfiguration()
        config.iceServers = [RTCIceServer(urlStrings: ["stun:stun.l.google.com:19302"])]
        config.sdpSemantics = .unifiedPlan
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        guard let connection = factory.peerConnection(with: config, constraints: constraints, delegate: self) else {
            status = "Could not create WebRTC peer."
            return
        }
        peer = connection
        videoSource = factory.videoSource()
        capturer = RTCCameraVideoCapturer(delegate: videoSource!)
        let track = factory.videoTrack(with: videoSource!, trackId: "bontot-camera")
        videoTrack = track
        connection.add(track, streamIds: ["bontot-stream"])
        startBestCameraFormat()
    }

    private func startBestCameraFormat() {
        guard let capturer, let camera = RTCCameraVideoCapturer.captureDevices().first(where: { $0.position == .back }) ?? RTCCameraVideoCapturer.captureDevices().first else {
            status = "No camera device found."
            return
        }
        let formats = RTCCameraVideoCapturer.supportedFormats(for: camera)
        let chosen = formats.max { a, b in
            let ad = CMVideoFormatDescriptionGetDimensions(a.formatDescription)
            let bd = CMVideoFormatDescriptionGetDimensions(b.formatDescription)
            let aScore = (ad.width >= 1920 && ad.height >= 1080 ? 1_000_000 : 0) + Int(ad.width * ad.height)
            let bScore = (bd.width >= 1920 && bd.height >= 1080 ? 1_000_000 : 0) + Int(bd.width * bd.height)
            return aScore < bScore
        }
        guard let format = chosen else { status = "No supported camera format."; return }
        let maxFPS = format.videoSupportedFrameRateRanges.map { Int($0.maxFrameRate) }.max() ?? 30
        let fps = min(60, maxFPS)
        cameraName = camera.localizedName
        capturer.startCapture(with: camera, format: format, fps: fps) { [weak self] error in
            Task { @MainActor in
                if let error { self?.status = "Camera start failed: \(error.localizedDescription)" }
                else { self?.status = "Camera active · \(fps) FPS capture selected" }
            }
        }
    }
}

extension CameraSender: RTCPeerConnectionDelegate {
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {}
    nonisolated func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState) {
        Task { @MainActor in
            self.isConnected = newState == .connected || newState == .completed
            self.status = "WebRTC: \(newState)"
        }
    }
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {
        Task { @MainActor in
            self.send(["type": "ice", "data": ["candidate": candidate.sdp, "sdpMid": candidate.sdpMid as Any, "sdpMLineIndex": candidate.sdpMLineIndex]])
        }
    }
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {}
}
