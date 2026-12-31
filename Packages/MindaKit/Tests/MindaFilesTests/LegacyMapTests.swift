import CoreGraphics
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import Testing
@testable import MindaFiles

struct LegacyMapTests {
    let base = """
        <mindmap mindmap_root_node="p" mindmap_background_colour="-256"/>
        <branches>
        <branch id="p" parent_id="0" name="Supply chain" branch_end_point_x="5" branch_end_point_y="10"
          branch_width="210" branch_height="90"/>
        <branch id="a" parent_id="p" name="Readiness" font_style="3" branch_end_point_x="380" branch_end_point_y="-20"
          task_start_date="1767225600000" task_end_date="1767229200000" branch_project_managed="false"
          branch_resource_name="Field team" task_priority="8" task_percent_complete="20"/>
        <branch id="b" parent_id="p" name="Launch" branch_end_point_x="-224" branch_end_point_y="118"
          task_start_date="1767232800000" task_end_date="1767232800000" branch_milestone="true"/>
        </branches>
        """
    func decode(_ xml: String, assets: [String: Data] = [:]) throws -> OutlineImport {
        var members = assets
        members["data.xml"] = Data("<export>\(xml)</export>".utf8)
        return try OutlineReader.read(MapArchive.pack(members), pathExtension: "imm")
    }

    @Test func typedPredecessors() throws {
        func edge(_ options: String) -> String {
            "<predecessor parent_id=\"b\" predecessor_id=\"a\" \(options)/>"
        }
        for kind in DependencyKind.allCases {
            let typed = edge("predecessor_type=\"\(kind.rawValue)\" lag_seconds=\"-120\"")
            let copy = try decode(base + typed)
            let expected = TaskDependency(source: copy.file.map.ideas[1].id, kind: kind, lag: -120)
            #expect(copy.file.map.ideas[2].task?.predecessors == [expected])
            let conflict = try decode(base + typed + edge(""))
            #expect(conflict.notices.contains(.incomplete))
            let retained = TaskDependency(source: conflict.file.map.ideas[1].id, kind: kind, lag: -120)
            #expect(conflict.file.map.ideas[2].task?.predecessors == [retained])
        }
        for field in ["lag='1'", "lag_seconds='600d'", "lag_seconds='31557600001'", "predecessor_type='new'"] {
            let copy = try decode(base + edge(field))
            #expect(copy.notices.contains(.incomplete))
            #expect(copy.file.map.ideas[2].task?.predecessors.isEmpty == true)
        }
    }

    @Test func branchGeometryAndSchedule() throws {
        let result = try decode(
            base + """
                <graph_points>
                  <graph_point parent_id="a" graph_point_x="200" graph_point_y="20"/>
                  <graph_point parent_id="a" graph_point_x="240" graph_point_y="-10"/>
                  <graph_point parent_id="line" graph_point_x="0" graph_point_y="210"/>
                </graph_points>
                <relationship_arrow id="line" relationship_arrow_source_id="a" relationship_arrow_target_id="b"
                  relationship_arrow_is_double_ended="1" branch_colour="-65536" name="Check"/>
                <predecessors><predecessor parent_id="b" predecessor_id="a"/></predecessors>
                <attachment_link parent_id="a" attachment_link_location="https://example.org/shipping"/>
                <attachment_link parent_id="b" attachment_link_location="file:///missing"/>
                <highlight_clouds>
                  <highlight_cloud id="region" cloud_background_colour="-65536" cloud_line_colour="-16776961"/>
                  <cloud_member cloud_id="region" mind_map_object_id="a"/>
                  <cloud_member cloud_id="region" mind_map_object_id="b"/>
                </highlight_clouds>
                """)
        let map = result.file.map
        #expect(result.notices.contains(.experimental) && !result.notices.contains(.arranged))
        #expect(result.notices.contains(.unsafeLink))
        #expect(map.theme.paper == "#FFFF00")
        #expect(map.ideas[0].position == CGPoint(x: 110, y: 55))
        #expect(map.ideas[0].size == CGSize(width: 210, height: 90))
        let a = map.ideas[1], b = map.ideas[2]
        #expect(a.position == CGPoint(x: 380, y: -20) && b.position == CGPoint(x: -224, y: 118))
        #expect(a.guides == [CGPoint(x: 200, y: 20), CGPoint(x: 240, y: -10)])
        #expect(a.style.bold && a.style.italic)
        let line = try #require(map.connections.first)
        #expect(line.from == a.id && line.to == b.id && line.points == [CGPoint(x: 0, y: 210)])
        #expect(line.paint.start == .classic && line.ink == "#FF0000")
        #expect(map.boundaries.first?.members == [a.id, b.id])
        #expect(map.boundaries.first?.shape == .cloud && map.boundaries.first?.ink == "#0000FF")
        #expect(a.content.links.first?.externalURL?.host == "example.org")
        #expect(b.content.links.isEmpty)
        let task = try #require(a.task)
        #expect(!task.managed && task.duration == 3600 && task.priority == 8 && task.progress == 20)
        #expect(task.start == ScheduleTime(stamp: "2026-01-01 00:00:00"))
        #expect(task.resources == [ProjectResource("Field team")])
        #expect(b.task?.kind == .milestone && b.task?.predecessors == [TaskDependency(source: a.id)])
        #expect(try NativePackage.decode(NativePackage.encode(result.file)) == result.file)
        let scene = try MapScene(result.file)
        #expect(scene.regions.count == 3 && scene.relationships.count == 1)
    }

    @Test func separateMediaAndText() throws {
        let clip = AudioCopyTests().sound()
        let png = ArchiveOutlineTests().image
        let result = try decode(
            base + """
                <floating_text id="memo" text="Arrivals" font_name="Avenir" font_size="18" font_style="2"
                  floating_image_bounds_x="18" floating_image_bounds_y="72"
                  floating_image_bounds_width="155" floating_image_bounds_height="51" colour="-16776961"/>
                <floating_image branch_image_filename="art/boat.png" image_rotation="30" back_front_order_index="3"
                  floating_image_bounds_x="32" floating_image_bounds_y="12"
                  floating_image_bounds_width="55" floating_image_bounds_height="55"/>
                <floating_image branch_image_filename="art/boat.png" floating_image_parent_branch_id="b"
                  floating_image_bounds_x="100" floating_image_bounds_y="200"
                  floating_image_bounds_width="82" floating_image_bounds_height="68"/>
                <audio_notes><audio_note audio_note_file_id="spoken.wav" audio_note_parent_id="a"/></audio_notes>
                <floating_image branch_image_filename="/art/boat.png"/>
                <audio_note audio_note_file_id="art/boat.png" audio_note_parent_id="a"/>
                """, assets: ["art/boat.png": png, "spoken.wav": clip])
        let file = result.file
        let map = file.map
        let memo = try #require(map.ideas.last)
        #expect(map.ideas.count == 4 && memo.kind == .floating && memo.title == "Arrivals")
        #expect(memo.position == CGPoint(x: 95.5, y: 97.5) && memo.style.italic)
        #expect(
            map.pictures.count == 2 && map.pictures.first?.frame == CGRect(x: 32, y: 12, width: 55, height: 55))
        #expect(map.pictures.first?.rotation == 30 && map.pictures.first?.owner == nil)
        #expect(map.pictures.last?.owner == map.ideas[2].id)
        #expect(file.resources.count == 2)
        let audio = try #require(map.ideas[1].content.links.first)
        #expect(audio.kind == .audio && file.resources[audio.resourceKey ?? ""] == clip)
        #expect(audio.seconds == 0.25)
        #expect(result.notices.contains(.incomplete))
        #expect(try NativePackage.decode(NativePackage.encode(file)) == file)
        _ = try MapScene(file)
    }

    @Test func invalidAndIncompleteRecords() throws {
        let missing = try decode(
            base.replacingOccurrences(of: "-224", with: "nan") + """
                <predecessor parent_id="a" predecessor_id="missing"/>
                <floating_text text="Outside" floating_image_bounds_width="-23"/>
                <graph_point parent_id="a" graph_point_x="1e20" graph_point_y="-10"/>
                """)
        #expect(missing.notices.contains(.incomplete) && missing.notices.contains(.arranged))
        #expect(
            missing.file.map.ideas[1].guides.isEmpty
                && missing.file.map.ideas[1].task?.predecessors.isEmpty == true)
        #expect(throws: ScheduleError.cycle) {
            try decode(
                base + """
                    <predecessor parent_id="a" predecessor_id="b"/>
                    <predecessor parent_id="b" predecessor_id="a"/>
                    """)
        }
        #expect(throws: MapError.invalidGraph) {
            try decode(base + "<branch id=\"a\" name=\"Again\"/>")
        }
    }
}
