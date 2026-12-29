"""Exercise a real Git linked checkout and pinned child cwd, entirely under a temporary root."""

import subprocess as sp
from tempfile import TemporaryDirectory
from pathlib import Path


def run(root, *args):
    return sp.check_output(args, cwd=root, text=True, stderr=sp.STDOUT).strip()


with TemporaryDirectory() as tmp:
    main = Path(tmp).resolve()
    tree = main / "feature"
    git = lambda *args: run(main, "git", "-c", "core.hooksPath=/dev/null", *args)
    git("init", "-q")
    git(
        "-c",
        "user.name=Fixture",
        "-c",
        "user.email=fixture@example.invalid",
        "commit",
        "--no-gpg-sign",
        "--allow-empty",
        "-qm",
        "fixture",
    )
    git("worktree", "add", "--detach", str(tree), "HEAD")
    pinned = tree
    assert run(pinned, "git", "rev-parse", "HEAD") == git("rev-parse", "HEAD")
    git("worktree", "remove", str(tree))
    # A reference to the previous cwd can survive a chdir in the surrounding process.
    assert f"worktree {tree}" not in git("worktree", "list", "--porcelain").splitlines()

    # A cd inside the command cannot repair a failure before the shell starts.
    def query(cwd):
        return run(cwd, "sh", "-c", 'cd "$1" && git rev-parse HEAD', "probe", str(main))

    def rejected():
        try:
            query(pinned)
        except FileNotFoundError as e:
            assert Path(e.filename) == tree
            return True
        raise AssertionError("stale cwd unexpectedly started")

    assert sum(rejected() for _ in range(40)) == 40
    print("Before: 40/40 child launches rejected before shell startup")
    assert rejected()
    assert query(main) == git("rev-parse", "HEAD")
    print(
        "After: stopped on first rejection, fresh parent query returned expected commit"
    )

    # Prevention: launch a fresh batch from the surviving checkout before cleanup.
    git("worktree", "add", "--detach", str(tree), "HEAD")
    fresh = main
    assert run(fresh, "pwd") == str(main)
    git("worktree", "remove", str(tree))
    assert query(fresh) == git("rev-parse", "HEAD")
    print("Prevention: first post-cleanup query returned expected commit")
