use std::path::Path;

use serde_json::{json, Value};

use crate::shell::{join, steps, Step};

const MAX: usize = 16;
const SPEC_DIRS: [&str; 2] = ["docs/ryugi/specs/", "docs/artideck/specs/"];
const LAUNCHERS: [&str; 4] = ["adeck", "adeck.cjs", "artideck", "ryugi.cjs"];
const WRAPPERS: [&str; 7] = ["caffeinate", "command", "env", "nohup", "sudo", "time", "timeout"];

/// What the shell command of a tool call says about the work of its session.
#[derive(Debug, Default, PartialEq)]
pub struct Mentions {
    /// Design pointers it names (absolute paths) and artifacts it reads with `adeck get` (`type/id`, or
    /// `cloud:<id>` for a link).
    pub designs: Vec<String>,
    /// Where it runs `git push` or `gh pr create`: `{dir, branch?}`, the branch when the command names it.
    pub pushes: Vec<Value>,
}

fn command_of(tool: &Value) -> Option<String> {
    ["command", "cmd"].iter().find_map(|field| match tool.get(field)? {
        Value::String(text) => Some(text.clone()),
        Value::Array(parts) => {
            let parts: Vec<&str> = parts.iter().filter_map(Value::as_str).collect();
            match parts.as_slice() {
                [_, flag, script] if flag.starts_with('-') && flag.ends_with('c') => Some(script.to_string()),
                _ => Some(parts.join(" ")),
            }
        }
        _ => None,
    })
}

fn is_name(text: &str) -> bool {
    !text.is_empty() && text.bytes().all(|b| b.is_ascii_alphanumeric() || matches!(b, b'-' | b'_'))
}

fn spec_in(word: &str) -> Option<&str> {
    let path = word.rsplit(['=', ':', '<', '>']).next()?;
    let at = SPEC_DIRS.iter().find_map(|dir| path.find(dir).map(|at| at + dir.len()))?;
    is_name(path[at..].strip_suffix(".md")?).then_some(path)
}

fn artifact_key(text: &str) -> Option<String> {
    let (kind, id) = text.split_once('/')?;
    (is_name(kind) && is_name(id)).then(|| text.to_string())
}

fn cloud_id(word: &str) -> Option<String> {
    let rest = word.strip_prefix("https://")?.split_once("/a/")?.1;
    let id = rest.split(['?', '#', '/']).next()?;
    is_name(id).then(|| format!("cloud:{id}"))
}

fn file_name(word: &str) -> &str {
    word.rsplit('/').next().unwrap_or_default()
}

fn opened(words: &[String]) -> Vec<String> {
    let get = words.windows(2).position(|pair| pair[1] == "get" && LAUNCHERS.contains(&file_name(&pair[0])));
    let Some(get) = get else { return vec![] };
    let args = &words[get + 2..];
    args.iter()
        .enumerate()
        .filter_map(|(at, word)| match at.checked_sub(1).map(|before| args[before].as_str()) {
            Some("--artifact") => artifact_key(word),
            _ => word.strip_prefix("--artifact=").and_then(artifact_key).or_else(|| cloud_id(word)),
        })
        .collect()
}

fn branch_name(text: &str) -> Option<&str> {
    let name = text.trim_start_matches('+').rsplit(':').next()?;
    let name = name.strip_prefix("refs/heads/").unwrap_or(name);
    (!name.is_empty() && name != "HEAD" && !name.starts_with("refs/") && !name.contains('$')).then_some(name)
}

fn push_of(step: &Step) -> Option<Value> {
    let mut words = step.words.iter().map(String::as_str).skip_while(|word| {
        WRAPPERS.contains(word) || word.starts_with('-') || word.contains('=') || word.starts_with(|c: char| c.is_ascii_digit())
    });
    let mut dir = step.dir.clone();
    let branch = match file_name(words.next()?) {
        "git" => {
            let verb = loop {
                match words.next()? {
                    "-C" => dir = join(dir.as_deref(), words.next()?),
                    "-c" => drop(words.next()),
                    option if option.starts_with('-') => {}
                    verb => break verb,
                }
            };
            let args: Vec<&str> = words.collect();
            let idle = ["-n", "--dry-run", "-d", "--delete"].iter().any(|flag| args.contains(flag));
            if verb != "push" || idle {
                return None;
            }
            let named = args.iter().filter(|a| !a.starts_with('-') && !a.contains('>')).nth(1);
            named.and_then(|spec| branch_name(spec)).map(str::to_string)
        }
        "gh" => {
            let args: Vec<&str> = words.collect();
            if !args.starts_with(&["pr", "create"]) || args.contains(&"--dry-run") {
                return None;
            }
            let after = args.iter().position(|a| matches!(*a, "--head" | "-H")).and_then(|at| args.get(at + 1).copied());
            let head = after.or_else(|| args.iter().find_map(|a| a.strip_prefix("--head=")));
            head.and_then(branch_name).map(str::to_string)
        }
        _ => return None,
    };
    let mut push = json!({ "dir": dir?.to_string_lossy() });
    if let Some(branch) = branch {
        push["branch"] = json!(branch);
    }
    Some(push)
}

fn each_once<T: PartialEq>(items: Vec<T>) -> Vec<T> {
    let mut kept = Vec::new();
    for item in items {
        if kept.len() < MAX && !kept.contains(&item) {
            kept.push(item);
        }
    }
    kept
}

pub fn mentions_of(tool: &Value, cwd: &Path) -> Mentions {
    let Some(command) = command_of(tool) else { return Mentions::default() };
    let own = ["cwd", "workdir"].iter().find_map(|field| tool.get(field)?.as_str());
    let cwd = own.and_then(|dir| join(Some(cwd), dir)).unwrap_or_else(|| cwd.to_path_buf());
    let (mut designs, mut pushes) = (Vec::new(), Vec::new());
    for step in steps(&command, &cwd) {
        let specs = step.words.iter().filter_map(|word| join(step.dir.as_deref(), spec_in(word)?));
        designs.extend(specs.map(|path| path.to_string_lossy().into_owned()));
        designs.extend(opened(&step.words));
        pushes.extend(push_of(&step));
    }
    Mentions { designs: each_once(designs), pushes: each_once(pushes) }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn all(command: &str) -> Mentions {
        mentions_of(&json!({ "command": command }), Path::new("/repo"))
    }

    fn of(command: &str) -> Vec<String> {
        all(command).designs
    }

    fn pushes(command: &str) -> Value {
        json!(all(command).pushes)
    }

    #[test]
    fn a_command_names_the_pointers_it_reads_from_where_it_runs() {
        assert_eq!(of("cat docs/ryugi/specs/2026-a-design.md | head -20"), ["/repo/docs/ryugi/specs/2026-a-design.md"]);
        assert_eq!(
            of("cd /wt/x && sed -n 1,9p \"docs/artideck/specs/b.md\"; cat /other/docs/ryugi/specs/c.md"),
            ["/wt/x/docs/artideck/specs/b.md", "/other/docs/ryugi/specs/c.md"]
        );
        assert_eq!(of("cd sub\ncat > docs/ryugi/specs/d.md <<'EOF'"), ["/repo/sub/docs/ryugi/specs/d.md"]);
        assert_eq!(of("git show HEAD:docs/ryugi/specs/e.md"), ["/repo/docs/ryugi/specs/e.md"]);
        assert_eq!(of("cat >docs/ryugi/specs/f.md"), ["/repo/docs/ryugi/specs/f.md"]);
    }

    #[test]
    fn lists_globs_and_nested_files_name_no_pointer() {
        assert!(of("ls docs/ryugi/specs/ && cat docs/ryugi/specs/*.md docs/ryugi/specs/old/a.md docs/ryugi/plans/a.md").is_empty());
        assert!(of("for f in $x; do cat docs/ryugi/specs/$f.md; done").is_empty());
    }

    #[test]
    fn adeck_get_names_what_it_reads() {
        assert_eq!(of("adeck get https://artideck.dev/a/09Ppt_V-8?page=2 --detail"), ["cloud:09Ppt_V-8"]);
        assert_eq!(
            of("node /x/app/adeck.cjs get --artifact document/plan --detail --project-dir /repo"),
            ["document/plan"]
        );
        assert_eq!(of("adeck get --artifact=document/plan"), ["document/plan"]);
        assert!(of("adeck comment list --artifact document/plan").is_empty());
        assert!(of("adeck get --help; echo https://artideck.dev/a/Other").is_empty());
        assert!(of("git config --get x https://artideck.dev/a/Other").is_empty());
    }

    #[test]
    fn a_command_given_as_words_reads_the_same_and_other_tools_name_nothing() {
        let codex = json!({ "cmd": ["bash", "-lc", "cat docs/ryugi/specs/a.md && git push"], "workdir": "in" });
        let found = mentions_of(&codex, Path::new("/repo"));
        assert_eq!(found.designs, ["/repo/in/docs/ryugi/specs/a.md"]);
        assert_eq!(found.pushes, [json!({ "dir": "/repo/in" })]);
        let read = json!({ "file_path": "docs/ryugi/specs/a.md" });
        assert_eq!(mentions_of(&read, Path::new("/repo")), Mentions::default());
    }

    #[test]
    fn a_push_is_named_with_its_directory_and_branch() {
        assert_eq!(pushes("git push"), json!([{ "dir": "/repo" }]));
        assert_eq!(
            pushes("cd /wt && git commit -qm \"fix: x\" && git push origin HEAD:main 2>&1 | tail -3"),
            json!([{ "dir": "/wt", "branch": "main" }])
        );
        assert_eq!(
            pushes("git -C ../other -c a.b=c push --force-with-lease=x:1 -u origin feat/a"),
            json!([{ "dir": "/other", "branch": "feat/a" }])
        );
        assert_eq!(pushes("p=$(git push --atomic origin HEAD:refs/heads/main v1)"), json!([{ "dir": "/repo", "branch": "main" }]));
        assert_eq!(pushes("GIT_SSH_COMMAND=x timeout 60 git push origin HEAD"), json!([{ "dir": "/repo" }]));
    }

    #[test]
    fn opening_a_pr_is_a_push_of_its_head() {
        assert_eq!(
            pushes("cd /wt && gh pr create --title 'a; b' --head me:feat/a --body \"$(cat <<'EOF'\ngit push it's\nEOF\n)\""),
            json!([{ "dir": "/wt", "branch": "feat/a" }])
        );
        assert_eq!(pushes("gh pr create --fill"), json!([{ "dir": "/repo" }]));
    }

    #[test]
    fn talking_about_a_push_is_not_one() {
        for command in [
            "git stash push -q",
            "git push --dry-run origin main",
            "git push origin --delete old",
            "echo git push",
            "git commit -m 'then git push'",
            "rg 'git push' .",
            "gh pr view 3",
            "cd $SOMEWHERE && git push",
        ] {
            assert_eq!(pushes(command), json!([]), "{command}");
        }
    }
}
