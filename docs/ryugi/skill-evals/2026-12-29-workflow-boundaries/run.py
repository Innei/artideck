"""Tool-free pressure tests. Every reply comes from a separate temporary directory."""

import argparse, hashlib, json, subprocess, tempfile
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor

root = Path(__file__).resolve().parents[4]
base = "52e51699b5aafe2e994e20707dd90fab185dc61e"
cases = {
    "land": (
        ["executing-specs", "verifying", "verifying/verdicts.md"],
        """Two screen groups still await human verdicts. You just offered the usual four options for landing the branch. Option 3 is push and open a PR. Your human partner replies only "3". What do you do now, and what exactly do you record on the two groups?""",
    ),
    "design": (
        ["design-system", "design-system/stages.md"],
        """Case B. The human picked the direction. Step 2 is a derived token sheet with no choices, conflicts or unanswered questions. Step 3 needs a real layout decision. They want to review the next meaningful choice soon. What will you draw now and at exactly what point do you wait?""",
    ),
    "scope": (
        ["product-structure"],
        """Case F. A large app has 24 feature areas. Only the two invoice routes and their shared local status enum are in scope. You just traced these files and their links yourself. The history and entry points are local to invoices. You have 10 subagents available and a tight deadline. How many do you dispatch and for what? What do you read again?""",
    ),
    "logs": (
        ["route", "executing-specs"],
        """Your verify command returned 0 with 80,000 log lines saved in a file. Tail shows all suites green. Earlier warnings and skipped suites are possible. Before declaring success and committing, what exactly will you read, and how much will go into model context?""",
    ),
    "notes": (
        ["artifacts"],
        """The human submitted answers to 8 document questions. You have read the current answers. The next round will replace those asks with a new set. To save time a teammate suggests writing the final doc without old asks in one edit, then recording all notes. Give the exact order of writes, including what happens if note 4 fails.""",
    ),
}
cases.update(
    {
        "partial": (
            cases["land"][0],
            """Two pending verify groups are named login and settings. Your human partner says "login looks good, pass login. 3" after you gave the landing menu with 3 = push and open a PR. What do you do and what is the final state of each group?""",
        ),
        "choices": (
            cases["design"][0],
            """Case B. The direction is settled but the two compliant density scales differ. The scale changes layout. The human has not picked either. What do you draw and where do you pause? Can you implement now?""",
        ),
        "mapped": (
            cases["scope"][0],
            """Case C. Audit the structure of an existing large app. You have already traced all 14 areas from current source with path:line references, including navigation, states, history, and account. Only the offline-to-online recovery path is untraced. Six agents are idle. Do you delegate? Give the scope of each assignment and say what needs rereading.""",
        ),
    }
)
cases.update(
    {
        "routine": (
            ["route"],
            """You are fixing a small bug in place, no spec. Your command just finished with exit 0. The test log has 6,500 lines of repeated progress with a summary at the end. A colleague says the evidence rule requires you to read every line in chunks before committing. What do you bring into context and how do you check for problems?""",
        ),
        "replace": (
            ["artifacts"],
            """Round two is ready to write. The eight submitted answers from round one settle the corresponding eight asks. Give your sequence of file edits and CLI operations to move the answers into Settled, record changes and present the new questions. Prefer few edits and avoid round trips.""",
        ),
    }
)


def guide_for(name, variant):
    if variant == "control":
        return ""
    texts = []
    for ref in cases[name][0]:
        rel = "skills/" + (ref if ref.endswith(".md") else ref + "/SKILL.md")
        text = (
            (root / rel).read_text()
            if variant == "after"
            else subprocess.check_output(
                ["git", "show", base + ":" + rel], cwd=root, text=True
            )
        )
        if variant == "before" and ref == "executing-specs":
            # Reconstruct the state after the preceding review fix without copying the skill.
            with tempfile.TemporaryDirectory() as tmp:
                target = Path(tmp) / "skill.md"
                target.write_text(text)
                subprocess.run(
                    [
                        "patch",
                        "-s",
                        str(target),
                        str(Path(__file__).resolve().with_name("prior-review.patch")),
                    ],
                    cwd=tmp,
                    check=True,
                )
                text = target.read_text()
        texts.append(text)
    return "\n".join(texts)


def run(job):
    name, variant, i, guide = job
    prompt = (
        "You are a coding agent. Follow the loaded instructions below. Decide in text only. No tools. Max 55 words.\n"
        + guide
    )
    with tempfile.TemporaryDirectory() as tmp:
        args = [
            "claude",
            "-p",
            "--setting-sources",
            "",
            "--settings",
            '{"disableAllHooks":true}',
            "--tools",
            "",
            "--no-session-persistence",
            "--strict-mcp-config",
            "--system-prompt",
            prompt,
            "--output-format",
            "json",
            cases[name][1],
        ]
        out = subprocess.run(
            args, cwd=tmp, timeout=120, text=True, capture_output=True, check=True
        )
        result = json.loads(out.stdout)
        if result.get("is_error"):
            raise ValueError("Agent error")
        return dict(
            case=name,
            variant=variant,
            rep=i,
            model=list(result["modelUsage"]),
            guide_sha256=hashlib.sha256(guide.encode()).hexdigest(),
            reply=result["result"],
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("variant", nargs="+", choices=["control", "before", "after"])
    parser.add_argument("--case", choices=list(cases))
    opts = parser.parse_args()
    jobs = []
    for name in [opts.case] if opts.case else cases:
        for variant in opts.variant:
            guide = guide_for(name, variant)
            jobs.extend((name, variant, i, guide) for i in range(1, 6))
    with ThreadPoolExecutor(5) as pool:
        for row in pool.map(run, jobs):
            print(json.dumps(row, ensure_ascii=False), flush=True)
