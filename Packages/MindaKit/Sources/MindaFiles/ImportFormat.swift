public enum ImportFormat: String, Sendable {
    case map = "imx"
    case templates = "imtx"

    public init?(pathExtension: String) {
        self.init(rawValue: pathExtension.lowercased())
    }
}
