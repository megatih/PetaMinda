import Testing
import MindaCore

@Test func nativeFileType() {
    #expect(MindaFormat.fileExtension == "petaminda")
    #expect(MindaFormat.version == 2)
    #expect(MindaFormat.supports(1))
    #expect(!MindaFormat.supports(0))
    #expect(MindaFormat.supports(2))
    #expect(!MindaFormat.supports(3))
    #expect(!MindaFormat.supports(Int.max))
}
