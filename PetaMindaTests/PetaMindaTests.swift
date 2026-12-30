import Foundation
import Testing
@testable import PetaMinda

@Test func applicationIdentity() {
    #expect(Bundle.main.bundleIdentifier == "io.github.megatih.PetaMinda")
}
