/// Constants shared between the document scene, the package writer and the validator.
public enum MindaFormat {
    public static let fileExtension = "petaminda"
    /// Version 1 had additive fields across previews. Earlier writers could
    /// save a new map without its notes, task details and slide deck.
    public static let version = 2

    public static func supports(_ candidate: Int) -> Bool {
        candidate == 1 || candidate == version
    }
}
