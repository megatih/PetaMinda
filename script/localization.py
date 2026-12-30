"""Check compiler extraction for native workspace and accessibility strings."""
from pathlib import Path
import json
import sys


def read_keys(root):
    lookup = {}
    for file in root.glob("*/Objects-normal/*/*.stringsdata"):
        data = json.loads(file.read_bytes())
        origin = Path(data["source"])
        if "PetaMinda" not in origin.parts:
            continue
        keys = lookup.setdefault(origin.stem, set())
        for item in data["tables"].get("Localizable", []):
            keys.add(item["key"])
    return lookup


def verify(root):
    extracted = read_keys(root)
    expected = {
        "Workspace": {
            "Mind Map", "Brainstorm", "Bubble Web", "Bubble Groups",
            "Organisational Chart", "Radial Map", "Time Map",
            "Project Management", "Presentation", "3D Map"
        },
        "CanvasAccess": {
            "Previous Slide", "Next Slide", "Edit Speaker Notes", "Edit Task",
            "Edit Idea", "Add Branch", "Expand Branch", "Collapse Branch",
            "Show Inspector", "Show Outline", "First Task", "Previous Task",
            "Next Task", "First Idea", "Previous Idea", "Next Idea", "Parent Idea",
            "First Child", "Add Next Idea", "Add a child branch (Shift-Command-B)",
            "Add a child branch (Tab)"
        },
        "ScheduleChart": {"Gantt chart", "Time Map", "No selection"},
        "MapCanvas": {"Mind map", "No selection", "Untitled idea", "Picture"},
        "SpatialCanvas": {"3D Map", "No selection", "Untitled idea"},
        "DiagramCanvas": {"No selection", "Untitled idea"},
        "MapOutline": {"Ideas"},
        "InlineTitle": {"Idea title"},
        "SlidePreview": {"Slide preview"},
        "SlideSourceCanvas": {"Map for slides", "No selection"},
        "ProjectTable": {"Project tasks"},
        "PlanColumn": {"Task", "Duration", "Assigned to", "Priority", "Description"},
    }
    problems = []
    for file, keys in expected.items():
        missing = keys - extracted.get(file, set())
        if missing:
            problems.append(file + " missing " + ", ".join(sorted(missing)))
    if problems:
        sys.exit("\n".join(problems))
    count = sum(len(keys) for keys in expected.values())
    print(f"Verified {count} localized keys across {len(expected)} editor sources.")


if __name__ == "__main__":
    verify(Path("build/Derived/Build/Intermediates.noindex/PetaMinda.build/Debug"))
