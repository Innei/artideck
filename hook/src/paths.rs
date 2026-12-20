use std::path::{Path, PathBuf};

pub fn home() -> Option<PathBuf> {
    std::env::var_os("HOME")
        .filter(|h| !h.is_empty())
        .map(PathBuf::from)
}

pub fn project_root_in(cwd: &Path, home: Option<&Path>) -> Option<PathBuf> {
    let dir = std::fs::canonicalize(cwd).ok()?;
    let home = home.and_then(|h| std::fs::canonicalize(h).ok());
    let mut chain = Vec::new();
    let mut current = dir.as_path();
    loop {
        chain.push(current);
        if current.join(".git").exists() && (Some(current) != home.as_deref() || dir == current) {
            let found = chain.iter().find(|c| has_store(c));
            return Some(main_checkout_of(found.copied().unwrap_or(current)));
        }
        match current.parent() {
            Some(parent) => current = parent,
            None => return Some(dir.clone()),
        }
    }
}

fn linked_common_dir(worktree: &Path) -> Option<PathBuf> {
    let pointer = std::fs::read_to_string(worktree.join(".git")).ok()?;
    let gitdir = pointer
        .lines()
        .find_map(|line| line.strip_prefix("gitdir:"))?
        .trim();
    let own = worktree.join(gitdir);
    let common = std::fs::read_to_string(own.join("commondir")).ok()?;
    std::fs::canonicalize(own.join(common.trim())).ok()
}

// A linked worktree's .git file names a gitdir holding commondir; a submodule's does not.
pub fn main_checkout_of(dir: &Path) -> PathBuf {
    for current in dir.ancestors() {
        let Ok(meta) = std::fs::metadata(current.join(".git")) else {
            continue;
        };
        if !meta.is_file() {
            break;
        }
        let Some(common) = linked_common_dir(current) else {
            break;
        };
        let main = match common.file_name().is_some_and(|name| name == ".git") {
            true => common.parent().map(Path::to_path_buf).unwrap_or(common),
            false => common,
        };
        let rest = dir.strip_prefix(current).unwrap_or(Path::new(""));
        return match rest.as_os_str().is_empty() {
            true => main,
            false => main.join(rest),
        };
    }
    dir.to_path_buf()
}

pub fn project_root(cwd: &Path) -> Option<PathBuf> {
    project_root_in(cwd, home().as_deref())
}

fn git_root(dir: &Path) -> Option<&Path> {
    dir.ancestors().find(|d| d.join(".git").exists())
}

fn resolve(base: &Path, rel: &str) -> PathBuf {
    let mut out = PathBuf::new();
    for part in base.join(rel).components() {
        match part {
            std::path::Component::ParentDir => {
                out.pop();
            }
            std::path::Component::CurDir => {}
            other => out.push(other),
        }
    }
    out
}

pub fn checkouts(project: &Path) -> Vec<PathBuf> {
    let mut roots = vec![project.to_path_buf()];
    let _ = (|| -> Option<()> {
        let root = git_root(project)?;
        let mut common = root.join(".git");
        if common.metadata().ok()?.is_file() {
            let text = std::fs::read_to_string(&common).ok()?;
            let gitdir = resolve(
                root,
                text.trim_start()
                    .strip_prefix("gitdir:")
                    .unwrap_or(&text)
                    .trim(),
            );
            let rel = std::fs::read_to_string(gitdir.join("commondir")).ok()?;
            common = resolve(&gitdir, rel.trim());
            roots.push(common.parent()?.to_path_buf());
        }
        for entry in std::fs::read_dir(common.join("worktrees")).ok()?.flatten() {
            let entry = entry.path();
            let Ok(link) = std::fs::read_to_string(entry.join("gitdir")) else {
                continue;
            };
            let target = resolve(&entry, link.trim());
            if let Some(real) = target.parent().and_then(|p| std::fs::canonicalize(p).ok()) {
                roots.push(real);
            }
        }
        Some(())
    })();
    let mut seen = std::collections::HashSet::new();
    roots.retain(|r| seen.insert(r.clone()));
    roots
}

pub const STORE_DIR: &str = ".artideck";
pub const LEGACY_STORE_DIR: &str = ".ryugi";

fn readable(base: &Path) -> PathBuf {
    let legacy = base.join(LEGACY_STORE_DIR);
    match !base.join(STORE_DIR).is_dir() && legacy.is_dir() {
        true => legacy,
        false => base.join(STORE_DIR),
    }
}

pub fn has_store(dir: &Path) -> bool {
    dir.join(STORE_DIR).join("artifacts").is_dir()
        || dir.join(LEGACY_STORE_DIR).join("artifacts").is_dir()
}

pub fn is_hook_home(dir: &Path, home: &Path) -> bool {
    [STORE_DIR, LEGACY_STORE_DIR]
        .iter()
        .any(|name| dir == home.join(name).join("hook"))
}

pub fn store(project: &Path) -> PathBuf {
    readable(project)
}

pub fn artifacts_root(project: &Path) -> PathBuf {
    store(project).join("artifacts")
}

pub fn user_store_in(home: &Path) -> PathBuf {
    readable(home)
}

pub fn user_store() -> PathBuf {
    user_store_in(&home().unwrap_or_default())
}

pub fn server_info(project: &Path) -> PathBuf {
    artifacts_root(project).join(".state/server-info")
}

pub fn has_hub(project: &Path) -> bool {
    server_info(project).exists()
}

pub fn hub_project_of(project: &Path) -> PathBuf {
    if has_hub(project) {
        return project.to_path_buf();
    }
    checkouts(project)
        .into_iter()
        .find(|p| has_hub(p))
        .unwrap_or_else(|| project.to_path_buf())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::testdir::TestDir;

    #[test]
    fn a_directory_without_git_is_its_own_root() {
        let t = TestDir::new("root-none");
        let dir = t.mkdir("a/b");
        assert_eq!(project_root_in(&dir, None), Some(dir));
    }

    #[test]
    fn a_subdirectory_resolves_to_the_repository() {
        let t = TestDir::new("root-repo");
        t.mkdir(".git");
        let dir = t.mkdir("packages/app");
        assert_eq!(project_root_in(&dir, None), Some(t.path().to_path_buf()));
    }

    #[test]
    fn the_nearest_artifacts_directory_below_the_repository_wins() {
        let t = TestDir::new("root-nested");
        t.mkdir(".git");
        t.mkdir(".ryugi/artifacts");
        t.mkdir("packages/app/.ryugi/artifacts");
        let dir = t.mkdir("packages/app/src");
        assert_eq!(
            project_root_in(&dir, None),
            Some(t.path().join("packages/app"))
        );
    }

    #[test]
    fn a_project_that_moved_to_the_new_store_still_claims_its_subdirectories() {
        let t = TestDir::new("root-new-store");
        t.mkdir(".git");
        t.mkdir("packages/app/.artideck/artifacts");
        let dir = t.mkdir("packages/app/src");
        assert_eq!(
            project_root_in(&dir, None),
            Some(t.path().join("packages/app"))
        );
    }

    #[test]
    fn a_project_is_read_from_the_new_store_or_from_the_old_one_until_it_moves() {
        let t = TestDir::new("store-read");
        let none = t.mkdir("none");
        assert_eq!(artifacts_root(&none), none.join(".artideck/artifacts"));
        let old = t.mkdir("old");
        t.mkdir("old/.ryugi/artifacts");
        assert_eq!(artifacts_root(&old), old.join(".ryugi/artifacts"));
        let both = t.mkdir("both");
        t.mkdir("both/.ryugi/artifacts");
        t.mkdir("both/.artideck/artifacts");
        assert_eq!(artifacts_root(&both), both.join(".artideck/artifacts"));
    }

    #[test]
    fn the_user_store_is_the_old_home_only_until_it_moves() {
        let t = TestDir::new("user-store");
        assert_eq!(user_store_in(t.path()), t.path().join(".artideck"));
        t.mkdir(".ryugi");
        assert_eq!(user_store_in(t.path()), t.path().join(".ryugi"));
        t.mkdir(".artideck");
        assert_eq!(user_store_in(t.path()), t.path().join(".artideck"));
    }

    #[test]
    fn a_linked_worktree_resolves_to_its_main_checkout() {
        let t = TestDir::new("root-linked");
        let git = |cwd: &Path, args: &[&str]| {
            let ok = std::process::Command::new("git")
                .args(["-c", "user.email=t@t", "-c", "user.name=t"])
                .args(args)
                .current_dir(cwd)
                .output()
                .unwrap()
                .status
                .success();
            assert!(ok, "git {args:?}");
        };
        let main = t.mkdir("repo");
        git(&main, &["init", "-q"]);
        std::fs::write(main.join("README"), "r").unwrap();
        git(&main, &["add", "README"]);
        git(&main, &["commit", "-qm", "init"]);
        let worktree = t.path().join("wt");
        git(
            &main,
            &[
                "worktree",
                "add",
                "-q",
                "-b",
                "f",
                worktree.to_str().unwrap(),
            ],
        );
        let src = t.mkdir("wt/src");
        let main = std::fs::canonicalize(&main).unwrap();
        assert_eq!(project_root_in(&src, None), Some(main));
    }

    #[test]
    fn a_linked_worktree_root_maps_to_its_main_checkout_with_no_trailing_separator() {
        let t = TestDir::new("main-of-root");
        let main = t.mkdir("main");
        t.mkdir("main/.git");
        let wt = worktree(&t, "main", "feature", "wt/feature");
        assert_eq!(main_checkout_of(&wt).as_os_str(), main.as_os_str());
        assert_eq!(
            main_checkout_of(&wt.join("src")).as_os_str(),
            main.join("src").as_os_str()
        );
    }

    #[test]
    fn a_git_home_directory_does_not_claim_its_subdirectories() {
        let t = TestDir::new("root-home");
        t.mkdir(".git");
        let dir = t.mkdir("scratch");
        assert_eq!(project_root_in(&dir, Some(t.path())), Some(dir));
        assert_eq!(
            project_root_in(t.path(), Some(t.path())),
            Some(t.path().to_path_buf())
        );
    }

    #[test]
    fn a_missing_directory_has_no_root() {
        let t = TestDir::new("root-missing");
        assert_eq!(project_root_in(&t.path().join("gone"), None), None);
    }

    fn worktree(t: &TestDir, main: &str, name: &str, at: &str) -> PathBuf {
        let wt = t.mkdir(at);
        let gitdir = t.mkdir(&format!("{main}/.git/worktrees/{name}"));
        std::fs::write(gitdir.join("commondir"), "../..\n").unwrap();
        std::fs::write(
            gitdir.join("gitdir"),
            format!("{}\n", wt.join(".git").display()),
        )
        .unwrap();
        std::fs::write(wt.join(".git"), format!("gitdir: {}\n", gitdir.display())).unwrap();
        wt
    }

    #[test]
    fn checkouts_of_the_main_repository_list_its_worktrees() {
        let t = TestDir::new("checkouts-main");
        let main = t.mkdir("main");
        t.mkdir("main/.git");
        let wt = worktree(&t, "main", "feature", "wt/feature");
        assert_eq!(checkouts(&main), vec![main.clone(), wt]);
    }

    #[test]
    fn checkouts_of_a_linked_worktree_list_the_main_repository_and_siblings() {
        let t = TestDir::new("checkouts-linked");
        let main = t.mkdir("main");
        t.mkdir("main/.git");
        let a = worktree(&t, "main", "a", "wt/a");
        let b = worktree(&t, "main", "b", "wt/b");
        let mut got = checkouts(&a);
        got[2..].sort();
        assert_eq!(got, vec![a, main, b]);
    }

    #[test]
    fn the_hub_project_of_a_worktree_is_the_checkout_running_a_hub() {
        let t = TestDir::new("hub-project");
        let main = t.mkdir("main");
        t.mkdir("main/.git");
        let wt = worktree(&t, "main", "feature", "wt/feature");
        assert_eq!(hub_project_of(&wt), wt);
        t.write("main/.ryugi/artifacts/.state/server-info", "{}");
        assert_eq!(hub_project_of(&wt), main);
        t.write("wt/feature/.ryugi/artifacts/.state/server-info", "{}");
        assert_eq!(hub_project_of(&wt), wt);
    }
}
