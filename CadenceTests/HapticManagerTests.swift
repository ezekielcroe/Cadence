//
//  HapticManagerTests.swift
//  CadenceTests
//

import Testing
import Foundation
@testable import Cadence

@MainActor
struct HapticManagerTests {

    @Test func hapticsAreOnUntilTurnedOff() {
        let defaults = UserDefaults(suiteName: "CadenceTests.\(UUID().uuidString)")!
        #expect(HapticManager.isEnabled(in: defaults))
        defaults.set(false, forKey: "hapticsEnabled")
        #expect(!HapticManager.isEnabled(in: defaults))
    }
}
