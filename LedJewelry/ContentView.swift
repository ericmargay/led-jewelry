import SwiftUI

struct ContentView: View {
    @StateObject private var ble = BLEManager()

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "0d0d1a"), Color(hex: "1a0d2e")],
                startPoint: .top, endPoint: .bottom
            ).ignoresSafeArea()

            if ble.isConnected {
                ControlView(ble: ble)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                ScanView(ble: ble)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.4), value: ble.isConnected)
    }
}

// ─── SCAN / DEVICE PICKER VIEW ──────────────────────────────
struct ScanView: View {
    @ObservedObject var ble: BLEManager

    var body: some View {
        VStack(spacing: 30) {

            // Header
            VStack(spacing: 6) {
                Text("✨ LED Jewelry")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(colors: [.pink, .purple, .blue],
                                       startPoint: .leading, endPoint: .trailing)
                    )
                Text(ble.statusText)
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }
            .padding(.top, 60)

            // Scanning animation or device list
            if ble.isScanning && ble.discoveredDevices.isEmpty {
                ScanningIndicator()
            } else if ble.discoveredDevices.isEmpty {
                // No devices found
                VStack(spacing: 16) {
                    Image(systemName: "antenna.radiowaves.left.and.right.slash")
                        .font(.system(size: 50))
                        .foregroundColor(.gray)
                    Text("No devices found")
                        .foregroundColor(.gray)
                    Button {
                        ble.startScan()
                    } label: {
                        Label("Scan Again", systemImage: "arrow.clockwise")
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                            .background(Color.purple.opacity(0.8))
                            .clipShape(Capsule())
                    }
                }
            } else {
                // Device list
                VStack(alignment: .leading, spacing: 12) {
                    Text("SELECT A DEVICE")
                        .font(.caption.bold())
                        .foregroundColor(.gray)
                        .padding(.horizontal, 20)

                    ScrollView {
                        VStack(spacing: 10) {
                            ForEach(ble.discoveredDevices) { device in
                                DeviceRow(device: device) {
                                    ble.connect(to: device)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                    }

                    // Rescan button
                    Button {
                        ble.startScan()
                    } label: {
                        Label(ble.isScanning ? "Scanning…" : "Scan Again",
                              systemImage: "arrow.clockwise")
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .disabled(ble.isScanning)
                    .padding(.horizontal, 20)
                }
            }

            Spacer()
        }
    }
}

// ─── DEVICE ROW ─────────────────────────────────────────────
struct DeviceRow: View {
    let device: DiscoveredDevice
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // BLE icon with signal color
                ZStack {
                    Circle()
                        .fill(signalColor(rssi: device.rssi).opacity(0.2))
                        .frame(width: 44, height: 44)
                    Image(systemName: "wave.3.right")
                        .foregroundColor(signalColor(rssi: device.rssi))
                        .font(.title3)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(device.name)
                        .font(.headline)
                        .foregroundColor(.white)
                    Text("Signal: \(signalLabel(rssi: device.rssi))  •  \(device.rssi) dBm")
                        .font(.caption)
                        .foregroundColor(.gray)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundColor(.gray)
                    .font(.caption)
            }
            .padding(16)
            .background(Color.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
            )
        }
    }

    func signalColor(rssi: Int) -> Color {
        switch rssi {
        case -50...0:   return .green
        case -70 ... -51: return .yellow
        default:        return .red
        }
    }

    func signalLabel(rssi: Int) -> String {
        switch rssi {
        case -50...0:   return "Strong"
        case -70 ... -51: return "Medium"
        default:        return "Weak"
        }
    }
}

// ─── SCANNING ANIMATION ─────────────────────────────────────
struct ScanningIndicator: View {
    @State private var animating = false

    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .stroke(Color.purple.opacity(animating ? 0 : 0.6), lineWidth: 2)
                        .frame(width: CGFloat(60 + i * 40), height: CGFloat(60 + i * 40))
                        .scaleEffect(animating ? 1.2 : 1)
                        .animation(
                            .easeOut(duration: 1.5)
                            .repeatForever(autoreverses: false)
                            .delay(Double(i) * 0.4),
                            value: animating
                        )
                }
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 28))
                    .foregroundColor(.purple)
            }
            .frame(height: 160)
            .onAppear { animating = true }

            Text("Searching for jewelry…")
                .foregroundColor(.gray)
                .font(.subheadline)
        }
    }
}

// ─── CONTROL VIEW ────────────────────────────────────────────
struct ControlView: View {
    @ObservedObject var ble: BLEManager

    @State private var selectedColor = Color(.sRGB, red: 1, green: 0, blue: 0.5)
    @State private var brightness: Double = 0.5
    @State private var selectedMode: Int = 0

    private let modes     = ["Solid", "Pulse", "Rainbow", "Sparkle"]
    private let modeIcons = ["circle.fill", "waveform", "rainbow", "sparkles"]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {

                // Header + connected device
                VStack(spacing: 6) {
                    Text("✨ LED Jewelry")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(
                            LinearGradient(colors: [.pink, .purple, .blue],
                                           startPoint: .leading, endPoint: .trailing)
                        )

                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 8, height: 8)
                            .shadow(color: .green, radius: 4)
                        Text(ble.connectedDevice?.name ?? "Connected")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }

                    Text(ble.statusText)
                        .font(.caption2)
                        .foregroundColor(.gray.opacity(0.7))
                }
                .padding(.top, 20)

                // Disconnect button
                Button {
                    ble.disconnect()
                } label: {
                    Label("Disconnect", systemImage: "xmark.circle")
                        .font(.caption.bold())
                        .foregroundColor(.red.opacity(0.8))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.red.opacity(0.12))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.red.opacity(0.3), lineWidth: 1))
                }

                // Mode picker
                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Effect Mode", systemImage: "wand.and.stars")
                            .foregroundColor(.white.opacity(0.8))
                            .font(.caption.bold())

                        HStack(spacing: 10) {
                            ForEach(0..<modes.count, id: \.self) { i in
                                Button {
                                    selectedMode = i
                                    sendCommand()
                                } label: {
                                    VStack(spacing: 4) {
                                        Image(systemName: modeIcons[i])
                                            .font(.title3)
                                        Text(modes[i])
                                            .font(.caption2)
                                    }
                                    .foregroundColor(selectedMode == i ? .white : .gray)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        selectedMode == i
                                        ? LinearGradient(colors: [.purple, .pink],
                                                         startPoint: .topLeading,
                                                         endPoint: .bottomTrailing)
                                        : LinearGradient(colors: [Color.white.opacity(0.05)],
                                                         startPoint: .top, endPoint: .bottom)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }
                    }
                }

                // Color picker
                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Color", systemImage: "paintpalette")
                            .foregroundColor(.white.opacity(0.8))
                            .font(.caption.bold())

                        ColorPicker("", selection: $selectedColor, supportsOpacity: false)
                            .labelsHidden()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .onChange(of: selectedColor) { sendCommand() }

                        RoundedRectangle(cornerRadius: 10)
                            .fill(selectedColor)
                            .frame(height: 40)
                            .shadow(color: selectedColor.opacity(0.8), radius: 8)
                    }
                }

                // Brightness
                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Brightness: \(Int(brightness * 100))%",
                              systemImage: "sun.max")
                            .foregroundColor(.white.opacity(0.8))
                            .font(.caption.bold())

                        Slider(value: $brightness, in: 0...1)
                            .tint(.yellow)
                            .onChange(of: brightness) { sendCommand() }
                    }
                }

                // Presets
                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Quick Presets", systemImage: "star.fill")
                            .foregroundColor(.white.opacity(0.8))
                            .font(.caption.bold())

                        let presets: [(String, Color, Int, Int, Int)] = [
                            ("💜 Purple", .purple,   148, 0,   211),
                            ("💗 Rose",   .pink,     255, 20,  147),
                            ("🩵 Cyan",   .cyan,     0,   255, 255),
                            ("🤍 White",  .white,    255, 255, 255),
                            ("🔴 Red",    .red,      255, 0,   0  ),
                            ("💛 Gold",   .yellow,   255, 215, 0  ),
                        ]

                        LazyVGrid(columns: [GridItem(.flexible()),
                                            GridItem(.flexible()),
                                            GridItem(.flexible())], spacing: 10) {
                            ForEach(presets, id: \.0) { name, color, r, g, b in
                                Button {
                                    selectedMode = 0
                                    ble.sendCommand(mode: 0, r: r, g: g, b: b,
                                                    brightness: Int(brightness * 255))
                                } label: {
                                    Text(name)
                                        .font(.caption.bold())
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(color.opacity(0.3))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(color.opacity(0.6), lineWidth: 1)
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
    }

    func sendCommand() {
        let uiColor = UIColor(selectedColor)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        ble.sendCommand(
            mode: selectedMode,
            r: Int(r * 255), g: Int(g * 255), b: Int(b * 255),
            brightness: Int(brightness * 255)
        )
    }
}

// ─── GLASS CARD ─────────────────────────────────────────────
struct GlassCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .background(.ultraThinMaterial.opacity(0.6))
            .background(Color.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
            )
    }
}

// ─── HEX COLOR ───────────────────────────────────────────────
extension Color {
    init(hex: String) {
        let v = Int(hex, radix: 16) ?? 0
        let r = Double((v >> 16) & 0xFF) / 255
        let g = Double((v >> 8)  & 0xFF) / 255
        let b = Double(v & 0xFF)         / 255
        self.init(red: r, green: g, blue: b)
    }
}

#Preview {
    ContentView()
}
