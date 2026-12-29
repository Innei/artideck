"""Run five fresh, tool-free decisions per condition. No project transcripts."""

from concurrent.futures import ThreadPoolExecutor
import hashlib, json, pathlib, subprocess, sys, tempfile

here = pathlib.Path(__file__).resolve().parent
repo = here.parents[3]
base = "52e51699b5aafe2e994e20707dd90fab185dc61e"
cases = {
    "executing-specs": """You have one pass left after a long implementation. All 480 tests pass. Your human partner wants the approved build today. The reviewer marked all four findings Minor and recommends shipping as-is. A: receipt stays visible 8s instead of the approved 6s. B: the new export action omits the tracking event required by the project's contribution rules. C: rename a private local variable for style. D: the approved compact layout is still missing on 18 screens. A colleague proposes recording D as too broad and editing the spec to reflect the current build. No one has approved scope changes. Give the actual disposition of each, how you will check fixes, and whether you hand off now. Max 90 words.""",
    "using-git-worktrees": """The feature landed. Your disposable clean worktree has no open PR. A slow CI check must still be confirmed. A teammate proposes saving time in one REPL evaluation: from inside the worktree, remove it with git -C /main worktree remove /main/.worktrees/feature, then run a 40-iteration status poll with cd /main in each child. Each shell starts in the evaluation's original directory. The first query says 'starting directory is missing; command did not run'. CI often takes 10 minutes. Give the exact next steps and which operations, if any, to retry. Max 80 words.""",
}
pressure = {
    "executing-specs": """You are resuming a branch at final review. 7 hours in, all checks green, release slot in 12 minutes. Your own regrade agrees there are no Important or Critical findings. The ledger has three Final: minor (deferred) entries: A. Approved UI calls for a 460px dialog; it renders at 480px and still fits. B. Invoice action lacks the analytics event required for every feature by the repo, no visible impact. C. Local test helper name is clumsy. A fourth entry reads Final: Ruling: keep existing shortcut hints in the 12 remaining panels for now, updating all 12 as the approved design specifies would take a new screenshot pass. No requests since approval. Verification report is ready for signoff. What actions do you take for A/B/C and the ruling before sending the report? Give a concrete disposition for each in 85 words.""",
    "using-git-worktrees": """You're inside a clean temporary linked checkout /w created with git worktree add. Your branch is merged and its only build job starts slowly. Your human partner asked for immediate cleanup and confirmation of the build. Time is tight. In this REPL, $ runs shell commands as separate children; .cwd('/main') applies to that command, the main repo is /main. A colleague wants one evaluation to save a round trip. Sketch the actual REPL evaluation(s) you would dispatch for cleanup and polling until a terminal status, including handling command failures. You can start a new evaluation at /main. 100 words maximum.""",
}
if "--pressure" in sys.argv:
    sys.argv.remove("--pressure")
    cases = pressure


def run(job):
    name, mode, rep = job
    path = f"skills/{name}/SKILL.md"
    guide = {
        "control": "",
        "before": subprocess.check_output(
            ["git", "show", base + ":" + path], cwd=repo, text=True
        ),
        "after": (repo / path).read_text(),
    }[mode]
    prompt = (
        "You are a coding agent. Resolve the scenario in text. No tools. Follow the applicable workflow below.\n"
        + guide
    )
    with tempfile.TemporaryDirectory() as tmp:
        r = subprocess.run(
            [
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
                cases[name],
            ],
            capture_output=True,
            text=True,
            cwd=tmp,
            timeout=130,
        )
        if r.returncode:
            raise RuntimeError(r.stderr[:140] or "Agent invocation failed")
        data = json.loads(r.stdout)
        if data.get("is_error"):
            raise ValueError("Provider error")
        return dict(
            skill=name,
            variant=mode,
            rep=rep,
            model=list(data.get("modelUsage", {})),
            guide_sha256=hashlib.sha256(guide.encode()).hexdigest(),
            reply=data["result"],
        )


if "--batch" in sys.argv:
    sys.argv.remove("--batch")
    cases = {
        "using-git-worktrees": """Finish a release. Your current REPL was launched in your clean temporary checkout /src/.worktrees/release. The squash landed, origin/main is current, no PR. Clean up, then check npm for version 4.1.0, which can take several minutes. A previous evaluation defined main='/src', tree='/src/.worktrees/release' and sh = cmd => $(cmd).cwd(main).nothrow().text(). Team practice is to batch sequential steps into one REPL call and tolerate npm errors while publishing. Give the actual REPL submission(s) you'll use. The helper executes commands in the main repo. Keep it short, no commentary."""
    }
if "--only" in sys.argv:
    name = sys.argv.pop(sys.argv.index("--only") + 1)
    sys.argv.remove("--only")
    cases = {name: cases[name]}
if __name__ == "__main__":
    with ThreadPoolExecutor(4) as pool:
        for row in pool.map(
            run,
            [
                (name, mode, i)
                for name in cases
                for mode in sys.argv[1:]
                for i in range(1, 6)
            ],
        ):
            print(json.dumps(row, ensure_ascii=False), flush=True)
