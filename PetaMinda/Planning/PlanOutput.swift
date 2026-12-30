import Foundation
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

nonisolated enum PlanOutput: String, CaseIterable, Identifiable, Sendable {
    case pdf, csv, time, gantt, table
    var id: Self { self }
    var title: String {
        switch self {
        case .pdf: "Project Report (PDF)"
        case .csv: "Project Data (CSV)"
        case .time: "Time Map (PNG)"
        case .gantt: "Gantt Chart (PNG)"
        case .table: "Task Table (PNG)"
        }
    }
    var filename: String {
        switch self {
        case .pdf: "Project Report.pdf"
        case .csv: "Project Data.csv"
        case .time: "Time Map.png"
        case .gantt: "Gantt Chart.png"
        case .table: "Task Table.png"
        }
    }
    var type: UTType {
        switch self {
        case .pdf: .pdf;
        case .csv: .commaSeparatedText;
        default: .png
        }
    }

    @concurrent func data(from map: MindMap, only: Set<IdeaID>?) async throws -> Data {
        try Task.checkCancellation()
        if self == .csv { return try ScheduleReport.csv(map, only: only) }
        let job = try ScheduleScene(
            map, mode: self == .time ? .time : .gantt,
            width: self == .pdf ? ScheduleScene.pageChartWidth : 1100, only: only)
        guard self == .time ? !job.layout.lanes.isEmpty : !job.layout.rows.isEmpty else {
            throw ScheduleError.invalidTask
        }
        if self == .pdf {
            let title = only == nil ? job.layout.index.roots.first.map(job.title) ?? "Project" : "Selected Tasks"
            return try job.report(title: title)
        }
        return try job.png(tableOnly: self == .table)
    }
}

extension EditorSession {
    func exportPlanning(_ output: PlanOutput, selectionOnly: Bool) async {
        let only = selectionOnly ? Set(selection) : nil
        let view = selectionOnly || output == .csv ? document.file.map : presentedMap
        let revision = document.revision
        let note = document.hasPassword ? "This report won’t have the map’s password protection." : nil
        guard let url = await LocalFiles.destination(name: output.filename, types: [output.type], message: note)
        else { return }
        do {
            let suffix = (output.filename as NSString).pathExtension
            guard MapOutput.valid(url, suffix: suffix, source: sourceURL, importedFrom: document.importedFrom)
            else { throw LocalIssue.overwrite }
            let data = try await output.data(from: view, only: only)
            try Task.checkCancellation()
            guard revision == document.revision else { throw LocalIssue.stale }
            try await LocalFiles.write(data, to: url)
        } catch is CancellationError {} catch { issue = error.localizedDescription }
    }
}
