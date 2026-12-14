"""Time the core benchmarks of two commits on one machine, the runs of each taken in turn.

python3 tools/bench_ab.py <base> <head> [runs]

Each commit is checked out under build/bench-ab and runs its own tools/bench.gd,
bench_round.gd and bench_mind.gd. The table shows the median of the runs, in ms or us
as the script prints them, and head over base.
"""

import os
import re
import statistics
import subprocess
import sys
from pathlib import Path

SCRIPTS = ["tools/bench.gd", "tools/bench_round.gd", "tools/bench_mind.gd"]
TIMED = re.compile(r"(\d+(?:\.\d+)?)(\s*(?:ms|us)\b)")


def run(cmd: list[str], cwd: Path, env: dict[str, str] | None = None) -> str:
    out = subprocess.run(cmd, cwd=cwd, env=env, check=True, capture_output=True, text=True)
    return out.stdout


def checkout(root: Path, ref: str, name: str) -> tuple[Path, dict[str, str]]:
    tree = root / "build" / "bench-ab" / name
    if tree.exists():
        run(["git", "worktree", "remove", "--force", str(tree)], root)
    run(["git", "worktree", "add", "--detach", str(tree), ref], root)
    env = dict(os.environ, MIHO_CARGO_TARGET=str(tree / "rust" / "target"))
    run(["just", "rust"], tree, env)
    run(["just", "import"], tree, env)
    return tree, env


def times(tree: Path, env: dict[str, str]) -> dict[str, float]:
    godot = env.get("GODOT", "godot")
    found: dict[str, float] = {}
    for script in SCRIPTS:
        for line in run([godot, "--headless", "--path", ".", "-s", script], tree, env).splitlines():
            hits = list(TIMED.finditer(line))
            if not hits:
                continue
            last = hits[-1]
            key = " ".join((line[: last.start()] + "#" + line[last.end(1) :]).split())
            found[key] = float(last.group(1))
    return found


def main() -> None:
    base, head = sys.argv[1], sys.argv[2]
    runs = int(sys.argv[3]) if len(sys.argv) > 3 else 5
    root = Path(run(["git", "rev-parse", "--show-toplevel"], Path.cwd()).strip())
    trees = {"base": checkout(root, base, "base"), "head": checkout(root, head, "head")}
    seen: dict[str, dict[str, list[float]]] = {"base": {}, "head": {}}
    for i in range(runs):
        for name in ("base", "head") if i % 2 == 0 else ("head", "base"):
            for key, value in times(*trees[name]).items():
                seen[name].setdefault(key, []).append(value)
    shas = {n: run(["git", "rev-parse", "--short", "HEAD"], t[0]).strip() for n, t in trees.items()}
    rows = [
        f"Median of {runs} runs. base {base} ({shas['base']}), head {head} ({shas['head']}).",
        "",
        "| What | base | head | head / base |",
        "| --- | ---: | ---: | ---: |",
    ]
    for key in seen["head"]:
        h = statistics.median(seen["head"][key])
        if key not in seen["base"]:
            rows.append(f"| {key} | | {h:g} | |")
            continue
        b = statistics.median(seen["base"][key])
        ratio = f"{h / b:.2f}x ({(h - b) / b:+.0%})" if b else ""
        rows.append(f"| {key} | {b:g} | {h:g} | {ratio} |")
    for key in seen["base"]:
        if key not in seen["head"]:
            rows.append(f"| {key} | {statistics.median(seen['base'][key]):g} | | |")
    table = "\n".join(rows) + "\n"
    print(table)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a") as f:
            f.write(table)


if __name__ == "__main__":
    main()
