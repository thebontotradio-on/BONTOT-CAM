import SwiftUI

@main
struct BontotCamApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @StateObject private var sender = CameraSender()
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("BONTOT CAM").font(.system(size: 23, weight: .black, design: .rounded))
                Spacer()
                Circle().fill(sender.isConnected ? .green : .orange).frame(width: 9, height: 9)
                Text(sender.isConnected ? "CONNECTED" : "STANDBY").font(.caption.bold())
            }
            Text("WIRELESS CAMERA SENDER").font(.caption).foregroundStyle(.secondary)
            TextField("Signaling WSS URL", text: $sender.signalingURL)
                .textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
                .padding().background(.thinMaterial).clipShape(RoundedRectangle(cornerRadius: 12))
            TextField("Pairing code", text: $sender.roomCode)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .padding().background(.thinMaterial).clipShape(RoundedRectangle(cornerRadius: 12))
            HStack {
                Button("CONNECT") { sender.connect() }.buttonStyle(.borderedProminent).tint(.teal)
                Button("DISCONNECT") { sender.disconnect() }.buttonStyle(.bordered)
            }
            Text(sender.status).font(.callout).foregroundStyle(.secondary)
            Spacer()
            Text("Camera capture prototype · WebRTC · H.264")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(22)
        .preferredColorScheme(.dark)
    }
}
