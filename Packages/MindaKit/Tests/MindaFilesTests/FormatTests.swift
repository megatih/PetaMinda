import Testing
import MindaFiles

@Test func recognizesFileTypes() {
    #expect(ImportFormat(pathExtension: "IMX") == .map)
    #expect(ImportFormat(pathExtension: "imtx") == .templates)
    #expect(ImportFormat(pathExtension: "doc") == nil)
}
