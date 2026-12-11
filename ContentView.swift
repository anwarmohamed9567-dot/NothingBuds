import SwiftUI

// Nothing-inspired look: near-black surface, dot-matrix feel, single red accent.
private let accent = Color(red: 0.84, green: 0.09, blue: 0.13)
private let card = Color(white: 0.11)

struct ContentView: View {
    @EnvironmentObject var buds: BudsConnection
    @State private var showConsole = false
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 14) {
            header
            batteryRow
            noiseControl
            if showSettings { settings }
            if showConsole { console }
            footer
        }
        .padding(16)
        .background(Color.black)
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
    }

    // MARK: Header
    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(buds.deviceName.uppercased())
                    .font(.system(.headline, design: .monospaced)).tracking(1.5)
                HStack(spacing: 6) {
                    Circle().fill(statusColor).frame(width: 7, height: 7)
                    Text(statusText).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button(buds.state == .connected ? "Disconnect" : "Connect") {
                buds.state == .connected ? buds.disconnect() : buds.connect()
            }
            .buttonStyle(PillButton(filled: buds.state != .connected))
        }
    }

    private var statusColor: Color {
        switch buds.state {
        case .connected: return .green
        case .connecting: return .orange
        case .failed: return accent
        case .disconnected: return .gray
        }
    }

    private var statusText: String {
        switch buds.state {
        case .connected: return "Connected"
        case .connecting: return "Connecting…"
        case .disconnected: return "Not connected"
        case .failed(let m): return m
        }
    }

    // MARK: Battery
    private var batteryRow: some View {
        HStack(spacing: 10) {
            BatteryTile(label: "L", value: buds.battery.left)
            BatteryTile(label: "CASE", value: buds.battery.caseLevel)
            BatteryTile(label: "R", value: buds.battery.right)
        }
    }

    // MARK: Noise control
    private var noiseControl: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("NOISE CONTROL").font(.system(.caption2, design: .monospaced)).tracking(2).foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(NoiseMode.allCases) { m in
                    Button { buds.setMode(m) } label: {
                        VStack(spacing: 6) {
                            Image(systemName: m.symbol).font(.title3)
                            Text(m.title).font(.caption)
                        }
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(buds.mode == m ? accent : card, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .disabled(buds.state != .connected)
                    .opacity(buds.state == .connected ? 1 : 0.4)
                }
            }
        }
    }

    // MARK: Settings / console
    private var settings: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SETTINGS").font(.system(.caption2, design: .monospaced)).tracking(2).foregroundStyle(.secondary)
            Stepper("RFCOMM channel: \(buds.channel)", value: $buds.channel, in: 1...30)
            Picker("Device", selection: .constant(0)) {
                ForEach(Array(buds.pairedNothingDevices.enumerated()), id: \.offset) { i, d in
                    Text(d.name ?? "Device").tag(i)
                }
            }
            Button("Rescan paired devices") { buds.refreshDevices() }.buttonStyle(PillButton(filled: false))
        }
        .padding(12).background(card, in: RoundedRectangle(cornerRadius: 14))
    }

    @State private var rawHex = ""
    private var console: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("RAW CONSOLE").font(.system(.caption2, design: .monospaced)).tracking(2).foregroundStyle(.secondary)
            ScrollView {
                Text(buds.log.suffix(30).joined(separator: "\n"))
                    .font(.system(size: 10, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }.frame(height: 90)
            HStack {
                TextField("55 60 01 …", text: $rawHex).textFieldStyle(.roundedBorder)
                Button("Send") { buds.sendRaw(hex: rawHex) }.buttonStyle(PillButton(filled: true))
            }
        }
        .padding(12).background(card, in: RoundedRectangle(cornerRadius: 14))
    }

    private var footer: some View {
        HStack {
            Button("Settings") { showSettings.toggle() }
            Button("Console") { showConsole.toggle() }
            Spacer()
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
        .buttonStyle(.plain).font(.caption).foregroundStyle(.secondary)
    }
}

struct BatteryTile: View {
    let label: String
    let value: Int?
    var body: some View {
        VStack(spacing: 6) {
            Text(label).font(.system(.caption2, design: .monospaced)).foregroundStyle(.secondary)
            Text(value.map { "\($0)%" } ?? "—").font(.system(.title3, design: .monospaced)).bold()
            ProgressView(value: Double(value ?? 0), total: 100).tint(accent)
        }
        .frame(maxWidth: .infinity).padding(10)
        .background(card, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct PillButton: ButtonStyle {
    var filled: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(filled ? accent : card, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
