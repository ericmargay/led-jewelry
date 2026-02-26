import Foundation
import CoreBluetooth
import Combine

let SERVICE_UUID        = CBUUID(string: "4fafc201-1fb5-459e-8fcc-c5c9c331914b")
let CHARACTERISTIC_UUID = CBUUID(string: "beb5483e-36e1-4688-b7f5-ea07361b26a8")

struct DiscoveredDevice: Identifiable, Equatable {
    let id: UUID
    let peripheral: CBPeripheral
    let name: String
    var rssi: Int

    static func == (lhs: DiscoveredDevice, rhs: DiscoveredDevice) -> Bool {
        lhs.id == rhs.id
    }
}

class BLEManager: NSObject, ObservableObject {

    private var centralManager: CBCentralManager!
    private var connectedPeripheral: CBPeripheral?
    private var characteristic: CBCharacteristic?
    private var keepAliveTimer: Timer?

    @Published var isConnected        = false
    @Published var isScanning         = false
    @Published var discoveredDevices  : [DiscoveredDevice] = []
    @Published var statusText         = "Looking for devices…"
    @Published var connectedDevice    : DiscoveredDevice?

    override init() {
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: nil)
    }

    // ─── SCAN ──────────────────────────────────────────────
    func startScan() {
        guard centralManager.state == .poweredOn else {
            statusText = "Bluetooth is off"
            return
        }
        discoveredDevices = []
        isScanning = true
        statusText = "Scanning…"
        // Scan for everything — filter by name in didDiscover
        centralManager.scanForPeripherals(withServices: nil,
                                          options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        // Stop after 8 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
            self?.stopScan()
        }
    }

    func stopScan() {
        centralManager.stopScan()
        isScanning = false
        if discoveredDevices.isEmpty {
            statusText = "No devices found"
        } else {
            statusText = "\(discoveredDevices.count) device(s) found"
        }
    }

    // ─── CONNECT ───────────────────────────────────────────
    func connect(to device: DiscoveredDevice) {
        statusText = "Connecting to \(device.name)…"
        centralManager.connect(device.peripheral, options: nil)
    }

    func disconnect() {
        stopKeepAlive()
        if let p = connectedPeripheral {
            centralManager.cancelPeripheralConnection(p)
        }
    }

    // ─── SEND COMMAND ──────────────────────────────────────
    func sendCommand(mode: Int, r: Int, g: Int, b: Int, brightness: Int) {
        guard let char = characteristic,
              let peripheral = connectedPeripheral else { return }
        let json = "{\"mode\":\(mode),\"r\":\(r),\"g\":\(g),\"b\":\(b),\"brightness\":\(brightness)}"
        if let data = json.data(using: .utf8) {
            peripheral.writeValue(data, for: char, type: .withoutResponse)
        }
    }

    // ─── KEEP ALIVE ────────────────────────────────────────
    // Sends a read request every 20s to prevent ESP32 from timing out
    private func startKeepAlive() {
        stopKeepAlive()
        keepAliveTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            guard let self = self,
                  let char = self.characteristic,
                  let peripheral = self.connectedPeripheral else { return }
            peripheral.readValue(for: char)
        }
    }

    private func stopKeepAlive() {
        keepAliveTimer?.invalidate()
        keepAliveTimer = nil
    }
}

// ─── CBCentralManagerDelegate ───────────────────────────────
extension BLEManager: CBCentralManagerDelegate {

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            // Auto-scan as soon as Bluetooth is ready
            startScan()
        } else {
            statusText = "Bluetooth unavailable"
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        // Only pick up LedJewelry devices
        guard let name = peripheral.name, name == "LedJewelry" else { return }

        let device = DiscoveredDevice(
            id: peripheral.identifier,
            peripheral: peripheral,
            name: name,
            rssi: RSSI.intValue
        )

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            // Avoid duplicates
            if !self.discoveredDevices.contains(where: { $0.id == device.id }) {
                self.discoveredDevices.append(device)
                self.statusText = "\(self.discoveredDevices.count) device(s) found"

                // If exactly one device found, auto-connect after a short delay
                // to allow for more devices to appear
                if self.discoveredDevices.count == 1 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                        guard let self = self else { return }
                        // Still only one device after 3s? Auto-connect
                        if self.discoveredDevices.count == 1 && !self.isConnected {
                            self.stopScan()
                            self.connect(to: device)
                        }
                    }
                }
            }
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        isConnected = true
        connectedDevice = discoveredDevices.first { $0.id == peripheral.identifier }
        statusText = "Connected to \(peripheral.name ?? "device") ✨"
        peripheral.delegate = self
        peripheral.discoverServices([SERVICE_UUID])
        startKeepAlive()
    }

    func centralManager(_ central: CBCentralManager,
                        didDisconnectPeripheral peripheral: CBPeripheral,
                        error: Error?) {
        isConnected = false
        connectedPeripheral = nil
        characteristic = nil
        connectedDevice = nil
        stopKeepAlive()
        statusText = "Disconnected — scanning again…"
        // Auto-rescan after disconnect
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.startScan()
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didFailToConnect peripheral: CBPeripheral,
                        error: Error?) {
        statusText = "Failed to connect, retrying…"
        startScan()
    }
}

// ─── CBPeripheralDelegate ───────────────────────────────────
extension BLEManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services where service.uuid == SERVICE_UUID {
            peripheral.discoverCharacteristics([CHARACTERISTIC_UUID], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didDiscoverCharacteristicsFor service: CBService,
                    error: Error?) {
        guard let chars = service.characteristics else { return }
        for char in chars where char.uuid == CHARACTERISTIC_UUID {
            self.characteristic = char
            self.connectedPeripheral = peripheral
            DispatchQueue.main.async { self.statusText = "Ready to control 🎉" }
        }
    }
}
