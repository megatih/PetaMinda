import Foundation
import MindaCore

public struct ExchangeFile: Sendable {
    public let data: Data
    public let notices: [ExchangeNotice]
    public init(data: Data, notices: Set<ExchangeNotice> = []) {
        self.data = data
        self.notices = notices.sorted { $0.rawValue < $1.rawValue }
    }
}

/// Use the same descriptions for previews and write results. A notice
/// identifies an actual conversion in this document, not a general alert.
public enum ExchangeNotice: String, Sendable, CaseIterable {
    case localLinks = "Links to files and child maps on this Mac are omitted."
    case attachments = "Some attachments or audio clips are omitted. Use Pack & Go to include local files."
    case stroke =
        "This copy fixes branch widths and bends. They can behave differently when you move or unfold ideas."
    case type = "Some shape and line treatments use their nearest available style."
    case layouts = "View-specific arrangements, 3D settings and saved filters stay in the native map."
    case task =
        "Time Map membership, task badges, swimlanes, milestones, status and dependency offsets may differ."
    case deck = "Presentation slides and media stay in the native map."
    case icons = "Personal icons, emoji or custom sizes may use a picture or be omitted."
    case draws = "Editable sketch or table sources become pictures."
    case labels = "Some text formatting, edge spacing or caption details may change."
    case content = "Some note formatting, tag groups, link labels and playback preferences may change."
    case placement = "Some pins, visibility and position settings may differ."
    case background = "Custom background artwork stays in the native map."
    case boundary = "Custom boundaries stay in the native map."
    case credits = "Illustration credits stay in the native map. Copy them from Map Library when sharing artwork."
    case metadata = "Additional source properties outside the supported schema are omitted."
    case connections = "Some relationship styling or control points may change."
    case levels =
        "This format supports a limited number of heading levels. Deeper topics use the innermost available level."
    case office =
        "This document transfers headings and selected details. Interactive controls and map layout stay in the original."
    case calculations =
        "The total excludes resource costs that are not simple decimal numbers. No currency conversion is applied."
    case legacyOffice =
        "The binary Word copy uses styled text. Pictures, page fields and advanced layout options are omitted."
    case media = "Slide motion, timing and audio may change. Export a movie to retain playback."
    case hidden = "The copy includes ideas that are hidden or collapsed in the editor."
    case web =
        "This page contains selected text and artwork. Comments, task details and private file links stay in the map."
    case disconnected = "Omitted file links will need reconnecting on the receiving Mac."
    case included = "Selected links become attachments. Nested maps exclude their own linked files."
    case publicLinks = "This page includes clickable web or email addresses. Opening a link can leave the page."
    case textOnly = "Plain text contains titles only. Line breaks become spaces and empty titles become Untitled."
    case experimental =
        "This older file variant has limited support. Review the hierarchy, text and pictures before saving."
    case outline =
        "An outline keeps the hierarchy. Visual details, relationships, tasks and unsupported extra content are omitted."
    case unsafeLink = "Some links or actions can’t be imported safely and were left out."
    case arranged =
        "PetaMinda arranges the ideas. Some original formatting, artwork and project details may change or be omitted."
    case roots = "Multiple top-level topics are grouped under a new central idea."
    case incomplete = "Some records, attachments or relationships couldn’t be converted."
    case fonts = "System font substitution can change text measurements."
}
