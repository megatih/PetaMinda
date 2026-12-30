import Foundation
import MindaCore
import Testing
@testable import MindaFiles

struct PlanImportTests {
    func property(_ more: String = "", end: String = "2028-06-04 11:58:23") -> String {
        """
        <property key="com.thinkbuzan.gaia.cell.task"><com.thinkbuzan.gaia.entities.Task>
        <StartDate>2028-06-04 10:58:23</StartDate><DueDate>\(end)</DueDate><Priority>4</Priority><Completion>47.5</Completion>
        <IsProjectManaged>true</IsProjectManaged><TaskTo>Design</TaskTo><TaskNote>A &amp; B</TaskNote><TaskBody>Workshop</TaskBody>
        <ResourceMap ResourceName="Paper" ResourceCost="3.02"/>\(more)
        </com.thinkbuzan.gaia.entities.Task></property>
        """
    }
    func read(_ body: String) throws -> MapFile {
        let xml = graph.replacingOccurrences(of: "<propertylist", with: body + "<propertylist")
            .replacingOccurrences(
                of: "学び</property>", with: "学び</property>" + property(end: "2028-06-04 10:58:23")
            )
            .replacingOccurrences(
                of: "Share</property>",
                with: "Share</property>"
                    + property(#"<Predecessor PredecessorStructureId="incoming" PredecessorType="START_TO_END"/>"#)
            )
        return try IMXReader.read(
            MapArchive.pack(
                fixture(
                    xml,
                    metadata: meta.replacingOccurrences(of: "<MapMeta ", with: "<MapMeta tasksVisible=\"true\" ")))
        )
    }
    @Test func archiveAndNative() throws {
        let file = try read(property(#"<Predecessor PredecessorStructureId="a" PredecessorType="END_TO_START"/>"#))
        let map = file.map
        let b = try #require(map.idea("b")?.task)
        #expect(map.idea("a")?.task?.kind == .milestone)
        #expect(b.duration == 3600 && b.priority == 4 && b.progress == 47.5 && b.managed)
        #expect(b.notes == "A & B" && b.assignee == "Design" && b.summary == "Workshop")
        #expect(b.predecessors == [TaskDependency(source: "a")])
        #expect(b.resources == [ProjectResource("Paper", cost: "3.02")])
        #expect(map.idea("c")?.task?.predecessors == [TaskDependency(source: "b", kind: .startFinish)])
        #expect(!map.hiddenDetails.contains(.tasks))
        #expect(try NativePackage.decode(NativePackage.encode(file)) == file)
        #expect(try ScheduleNetwork(map).conflicts.isEmpty)
    }
    @Test func boxedTasksAndAliases() throws {
        let xml = graph.replacingOccurrences(
            of: "style=\"strokeColor=#02845f\">",
            with: "style=\"strokeColor=#02845f\"><properties>" + property() + "</properties>")
        let withEdgeOnly = try IMXReader.read(MapArchive.pack(fixture(xml)))
        #expect(withEdgeOnly.map.idea("c")?.task?.summary == "Workshop")
        let both = xml.replacingOccurrences(
            of: "Share</property>",
            with: "Share</property>" + property().replacingOccurrences(of: "Workshop", with: "Room"))
        let imported = try IMXReader.read(MapArchive.pack(fixture(both)))
        #expect(imported.map.idea("c")?.task?.summary == "Room")
        #expect(imported.resources["data.xml"] == Data(both.utf8))
    }
    @Test func rejectMalformedTaskData() throws {
        for bad in [
            property(end: "2027-11-07 18:55:11"), property(end: "not a date"),
            property(#"<Predecessor PredecessorStructureId="a" PredecessorType="missing"/>"#),
            property(#"<Predecessor PredecessorStructureId="c" PredecessorType="END_TO_END"/>"#),
            property(#"<Predecessor PredecessorStructureId="no" PredecessorType="END_TO_START"/>"#),
            property().replacingOccurrences(of: "47.5", with: "NaN"),
            property().replacingOccurrences(of: "4</Priority>", with: "-22</Priority>"),
            property().replacingOccurrences(of: "4</Priority>", with: "q</Priority>"),
        ] {
            #expect(throws: (any Error).self) { try read(bad) }
        }
    }
}
