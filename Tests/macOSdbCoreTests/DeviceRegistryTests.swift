import Foundation
import Testing

@testable import macOSdbCore

@Suite("DeviceRegistry tests")
struct DeviceRegistryTests {

    // MARK: - Chip lookups

    @Test("Known M1 devices resolve correctly")
    func m1Devices() {
        #expect(DeviceRegistry.chip(for: "MacBookAir10,1") == .m1)
        #expect(DeviceRegistry.chip(for: "MacBookPro17,1") == .m1)
        #expect(DeviceRegistry.chip(for: "Macmini9,1") == .m1)
        #expect(DeviceRegistry.chip(for: "iMac21,1") == .m1)
        #expect(DeviceRegistry.chip(for: "iMac21,2") == .m1)
    }

    @Test("M1 Pro/Max/Ultra devices resolve correctly")
    func m1ProMaxUltra() {
        #expect(DeviceRegistry.chip(for: "MacBookPro18,1") == .m1Pro)
        #expect(DeviceRegistry.chip(for: "MacBookPro18,3") == .m1Pro)
        #expect(DeviceRegistry.chip(for: "MacBookPro18,2") == .m1Max)
        #expect(DeviceRegistry.chip(for: "MacBookPro18,4") == .m1Max)
        #expect(DeviceRegistry.chip(for: "Mac13,1") == .m1Max)
        #expect(DeviceRegistry.chip(for: "Mac13,2") == .m1Ultra)
    }

    @Test("M2 family devices resolve correctly")
    func m2Family() {
        #expect(DeviceRegistry.chip(for: "Mac14,2") == .m2)
        #expect(DeviceRegistry.chip(for: "Mac14,7") == .m2)
        #expect(DeviceRegistry.chip(for: "Mac14,9") == .m2Pro)
        #expect(DeviceRegistry.chip(for: "Mac14,5") == .m2Max)
        #expect(DeviceRegistry.chip(for: "Mac14,14") == .m2Ultra)
    }

    @Test("M4 Pro vs Max disambiguation — the key fix")
    func m4ProMaxDisambiguation() {
        // These are all in the T6041 (M4 Max) kernel but have different actual chips
        #expect(DeviceRegistry.chip(for: "Mac16,7") == .m4Pro)
        #expect(DeviceRegistry.chip(for: "Mac16,8") == .m4Pro)
        #expect(DeviceRegistry.chip(for: "Mac16,11") == .m4Pro)
        #expect(DeviceRegistry.chip(for: "Mac16,5") == .m4Max)
        #expect(DeviceRegistry.chip(for: "Mac16,6") == .m4Max)
        #expect(DeviceRegistry.chip(for: "Mac16,9") == .m4Max)
    }

    @Test("M5 family devices resolve to the tier their board code names")
    func m5Family() {
        #expect(DeviceRegistry.chip(for: "Mac17,2") == .m5)
        // Board codes in the 27.3.1 BuildManifest.plist: s is Pro, c is Max, d is Ultra.
        for model in ["Mac17,8", "Mac17,9", "Mac17,12", "Mac17,13", "Mac17,16"] {
            #expect(DeviceRegistry.chip(for: model) == .m5Pro, "\(model)")
        }
        for model in ["Mac17,6", "Mac17,7", "Mac17,10", "Mac17,11", "Mac17,14"] {
            #expect(DeviceRegistry.chip(for: model) == .m5Max, "\(model)")
        }
        #expect(DeviceRegistry.chip(for: "Mac17,15") == .m5Ultra)
    }

    @Test("M6 family devices resolve correctly")
    func m6Family() {
        for model in ["Mac18,1", "Mac18,2", "Mac18,3", "Mac18,4", "Mac18,5"] {
            #expect(DeviceRegistry.chip(for: model)?.displayName == "M6", "\(model)")
        }
    }

    @Test("M3 Max vs Ultra disambiguation")
    func m3MaxUltraDisambiguation() {
        // Mac15,14 is in the T6031 (M3 Max) kernel but is actually M3 Ultra
        #expect(DeviceRegistry.chip(for: "Mac15,8") == .m3Max)
        #expect(DeviceRegistry.chip(for: "Mac15,14") == .m3Ultra)
    }

    @Test("Virtual Mac resolves correctly")
    func virtualMac() {
        #expect(DeviceRegistry.chip(for: "VirtualMac2,1") == .virtualMac)
    }

    @Test("Unknown model returns nil")
    func unknownModel() {
        #expect(DeviceRegistry.chip(for: "Mac99,1") == nil)
        #expect(DeviceRegistry.chip(for: "iPhone15,1") == nil)
    }

    // MARK: - Device info

    @Test("Full device info includes marketing name")
    func deviceInfo() {
        let info = DeviceRegistry.info(for: "Mac16,1")
        #expect(info?.chip == .m4)
        #expect(info?.marketingName == "MacBook Pro (14-inch, M4, Late 2024)")
    }

    @Test("M1 iMac model identifiers distinguish their physical port counts")
    func iMacPortCounts() {
        // Apple's model inventory: https://support.apple.com/108054
        #expect(DeviceRegistry.info(for: "iMac21,1")?.marketingName == "iMac (24-inch, M1, 2021) 4-port")
        #expect(DeviceRegistry.info(for: "iMac21,2")?.marketingName == "iMac (24-inch, M1, 2021) 2-port")
    }

    // MARK: - Coverage

    @Test("All devices have valid chip families")
    func allDevicesValid() {
        for (model, info) in DeviceRegistry.allDevices {
            #expect(info.model == model, "Model key mismatch for \(model)")
        }
    }

    @Test("Marketing names state the registered chip")
    func marketingNamesMatchChips() {
        // Apple's names for these two do not include a chip.
        let chipless: Set = ["Mac17,5", "VirtualMac2,1"]
        // No published source agrees on which product this is.
        let unnamed: Set = ["Mac18,2"]
        for (model, info) in DeviceRegistry.allDevices {
            let name: String? = info.marketingName
            #expect((name ?? "").isEmpty == unnamed.contains(model), "\(model)")
            guard let name, !chipless.contains(model) else { continue }
            #expect(name.contains("\(info.chip.displayName), "), "\(model): \(name)")
        }
    }
}
