"""Check a complete set of benchmark logs from the reference Mac."""
import argparse
import math
from pathlib import Path

SIZES = (100, 1_000, 10_000)
MOTION = ("actualPan", "actualZoom", "fitPan", "fitZoom")
EDITS = ("commit", "move", "newDraft", "rename", "style", "undo")
BUDGET = 1000 / 60


def require(value, message):
    if not value:
        raise ValueError(message)


def measurements(log, kind):
    parsed = {}
    for line in log.splitlines():
        if not line.startswith(kind + ",") or line.startswith(kind + ",ideas,"):
            continue
        _, count, key, *cells = line.split(",")
        index = (int(count), key)
        require(index not in parsed, f"Duplicate {kind} for {index}")
        row = list(map(float, cells))
        require(all(math.isfinite(n) and n >= 0 for n in row), f"Bad {kind} for {index}")
        parsed[index] = row
    return parsed


def run_log(log, mode):
    header = "live,ideas," if mode == "live" else f"profile,{mode},"
    require(log.count(header) == 1, f"Expected a single {mode} run")
    require(log.count("Test run with 1 test in 1 suite passed") == 1, f"Incomplete {mode} run")
    require("recorded an issue" not in log, f"Failed tests in {mode}")
    return measurements(log, "live" if mode == "live" else "metric")


def timings(row, samples, budget=math.inf):
    count, median, p95, longest = row
    require(count == samples, f"Expected {samples} observations, found {count}")
    require(0 <= median <= p95 <= longest, f"Inconsistent measurements {row}")
    require(p95 < budget, f"95th percentile {p95} ms reached the {budget:.2f} ms limit")


def frames(row, expected):
    sent, draws, ticks, fps, *times = row
    require(sent == draws, f"Drew {draws} of {sent} requested frames")
    navigation = expected == 180
    if navigation:
        require(abs(ticks - 60) < 1 and abs(fps - 60) < 1, f"Measured {ticks} ticks and {fps} draws/s")
    timings([sent, *times], expected, BUDGET if navigation else 100)


MODELS = ("native", "5.1.0", "6.0.0")


def display_model(log):
    models = {}
    for line in log.splitlines():
        if not line.startswith("model,"):
            continue
        _, size, value = line.split(",")
        require(int(size) not in models, "Duplicate drawing profile")
        require(value in MODELS, f"Unknown drawing profile {value}")
        models[int(size)] = value
    require(set(models) == set(SIZES), "Missing or unexpected drawing profile size")
    require(len(set(models.values())) == 1, "Mixed drawing profiles")
    return models[SIZES[0]]


def verify(folder, expected="native"):
    for mode in ("full", "overview", "retention", "live"):
        file = folder / f"{mode}.log"
        data = file.read_text()
        rows = run_log(data, mode)
        require(display_model(data) == expected, f"Expected drawing profile {expected} in {mode}")
        memory = measurements(data, "memory")
        for size in SIZES:
            def check(key, count, limit=math.inf):
                try:
                    timings(rows[size, key], count, limit)
                except ValueError as error:
                    raise ValueError(f"{size} {key}: {error}") from error

            if mode == "live":
                frames(rows[size, "rename"], 30)
                if size == 1000:
                    for key in (*MOTION, "overviewPan"):
                        try:
                            frames(rows[size, key], 180)
                        except ValueError as error:
                            raise ValueError(f"{key}: {error}") from error
                continue
            for key in ("generate", "validate", "measure", "geometry", "arrange", "displayList"):
                check(key, 1)
            phases = ["before", "released"]
            if mode == "full":
                for key in MOTION:
                    check(key, 60, BUDGET if size == 1000 else math.inf)
                for key in ("hit", "miss", "navigate", "selection"):
                    check(key, 60)
                for key in (*EDITS, "paintAfterEdit"):
                    check(key, 30, 100)
                for key in ("fitCold", "actualCold", "editor"):
                    check(key, 1)
                phases += ["open", "history"]
            elif mode == "overview":
                check("miniBuild", 1)
                check("miniDirect", 60)
                check("miniPage", 60)
            else:
                check("diskRead", 20)
                check("reopen", 20)
                check("writeWithPreview", 1)
                phases += ["closed1", "closed5", "closed10", "closed15", "closed20"]
            for phase in phases:
                footprint, resident, peak = memory[size, phase]
                require(footprint > 0 and 0 < resident <= peak, f"Invalid memory sample for {size}, {phase}")
        print(f"Verified {mode} for all three sizes on {expected}.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("logs", type=Path)
    parser.add_argument("--model", choices=MODELS, default="native")
    args = parser.parse_args()
    try:
        verify(args.logs, args.model)
    except (ValueError, KeyError, OSError) as error:
        raise SystemExit(f"Benchmark check failed: {error}") from error
