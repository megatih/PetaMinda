/// Constants shared between the document scene, the package writer and the validator.
public enum MindaFormat {
    public static let fileExtension = "petaminda"
    public static let version = 1

    public static func supports(_ candidate: Int) -> Bool {
        candidate == version
    }
}
