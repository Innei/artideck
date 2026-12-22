use std::path::{Path, PathBuf};

use serde_json::Value;

use crate::paths::{store, LEGACY_STORE_DIR, STORE_DIR};

const FILE: &str = "dirs.json";
const APP: &str = "artideck";

#[derive(Debug, Clone, PartialEq)]
pub struct UserDirs {
    pub data: PathBuf,
    pub state: PathBuf,
}

impl UserDirs {
    pub fn server_home(&self) -> PathBuf {
        self.state.join("server")
    }
}

type Env<'a> = &'a dyn Fn(&str) -> Option<String>;

fn absolute(value: Option<String>) -> Option<PathBuf> {
    value.map(PathBuf::from).filter(|path| path.is_absolute())
}

fn read(file: &Path, home: &Path) -> Option<(UserDirs, Value)> {
    let value: Value = serde_json::from_str(&std::fs::read_to_string(file).ok()?).ok()?;
    if value["home"].as_str().map(Path::new) != Some(home) {
        return None;
    }
    let path = |name: &str| absolute(value[name].as_str().map(str::to_string));
    let dirs = UserDirs { data: path("data")?, state: path("state")? };
    Some((dirs, value))
}

fn recorded(env: Env, home: &Path) -> Option<UserDirs> {
    let config = env("XDG_CONFIG_HOME").filter(|dir| !dir.is_empty()).map(PathBuf::from);
    let file = config.unwrap_or_else(|| home.join(".config")).join("ryugi").join(FILE);
    // Settings copied from another machine name directories that are not here.
    read(&file, home).map(|(dirs, _)| dirs).filter(|dirs| dirs.data.is_dir())
}

fn from_hub(env: Env, home: &Path) -> Option<UserDirs> {
    let runtime = crate::channel::runtime_dir(env);
    if !std::fs::symlink_metadata(&runtime).ok()?.is_dir() || !crate::channel::own_dir(&runtime) {
        return None;
    }
    let (dirs, said) = read(&runtime.join(FILE), home)?;
    said["pid"].as_i64().is_some_and(crate::sys::alive).then_some(dirs)
}

fn in_use(home: &Path) -> bool {
    [STORE_DIR, LEGACY_STORE_DIR]
        .iter()
        .any(|store| ["server", "projects"].iter().any(|name| home.join(store).join(name).is_dir()))
}

fn look(env: Env, home: &Path) -> UserDirs {
    let plain = UserDirs { data: store(home), state: store(home) };
    let variable = |name: &str| absolute(env(name)).map(|dir| dir.join(APP));
    let (data, state) = (variable("XDG_DATA_HOME"), variable("XDG_STATE_HOME"));
    match from_hub(env, home).or_else(|| recorded(env, home)) {
        Some(dirs) => dirs,
        None if in_use(home) => plain,
        None => UserDirs { data: data.unwrap_or(plain.data), state: state.unwrap_or(plain.state) },
    }
}

/// Mirrors userDirsOf in the CLI's src/core/server/user-dirs.ts; tests/user-dirs-cases.json holds
/// both to it.
pub fn user_dirs_in(home: &Path) -> UserDirs {
    look(&|name| std::env::var(name).ok(), home)
}

pub fn user_dirs() -> UserDirs {
    user_dirs_in(&crate::paths::home().unwrap_or_default())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::testdir::TestDir;
    use serde_json::json;
    use std::os::unix::fs::PermissionsExt;

    #[test]
    fn finds_the_directories_the_cli_finds() {
        let cases: Vec<Value> = serde_json::from_str(include_str!("../../tests/user-dirs-cases.json")).unwrap();
        for case in &cases {
            let t = TestDir::new("user-dirs");
            let (home, run) = (t.mkdir("home"), t.mkdir("run"));
            let at = |value: &str| {
                let value = value.replace("$T", &t.path().to_string_lossy());
                PathBuf::from(match value.strip_prefix('~') {
                    Some(rest) => format!("{}{rest}", home.display()),
                    None => value,
                })
            };
            let path = |value: &Value| at(value.as_str().unwrap());
            for dir in case["dirs"].as_array().into_iter().flatten() {
                std::fs::create_dir_all(path(dir)).unwrap();
            }
            let env = |name: &str| match name {
                "RYUGI_RUNTIME_DIR" => Some(run.to_string_lossy().into_owned()),
                name => Some(at(case["env"][name].as_str()?).to_string_lossy().into_owned()),
            };
            let said = &case["recorded"];
            if said.is_object() {
                if said["missing"] != true {
                    std::fs::create_dir_all(path(&said["data"])).unwrap();
                }
                let config = env("XDG_CONFIG_HOME").map_or_else(|| home.join(".config"), PathBuf::from).join("ryugi");
                std::fs::create_dir_all(&config).unwrap();
                let record = json!({
                    "version": 1, "data": path(&said["data"]), "state": path(&said["state"]), "home": path(&said["home"]),
                });
                std::fs::write(config.join(FILE), record.to_string()).unwrap();
            }
            let hub = &case["hub"];
            if hub.is_object() {
                let pid = if hub["pid"] == "alive" { std::process::id() } else { 1 << 30 };
                let record = json!({
                    "version": 1, "data": path(&hub["data"]), "state": path(&hub["state"]),
                    "home": path(&hub["home"]), "pid": pid,
                });
                std::fs::write(run.join(FILE), record.to_string()).unwrap();
            }
            let mode = case["runtimeMode"].as_str().unwrap_or("700");
            let mode = u32::from_str_radix(mode, 8).unwrap();
            std::fs::set_permissions(&run, std::fs::Permissions::from_mode(mode)).unwrap();
            let want = UserDirs { data: path(&case["want"]["data"]), state: path(&case["want"]["state"]) };
            assert_eq!(look(&env, &home), want, "{}", case["name"]);
        }
    }
}
