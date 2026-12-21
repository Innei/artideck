use std::collections::HashMap;
use std::path::{Path, PathBuf};

use crate::event::resolve;

const LEADING: [&str; 10] = ["{", "!", "if", "then", "elif", "else", "while", "until", "do", "export"];
const DEPTH: usize = 3;

/// One simple command of a shell script, with where it runs when that can be told.
#[derive(Debug, PartialEq)]
pub struct Step {
    pub dir: Option<PathBuf>,
    pub words: Vec<String>,
}

fn name_len(text: &[char]) -> usize {
    text.iter().take_while(|c| c.is_ascii_alphanumeric() || **c == '_').count()
}

fn assignment(word: &str) -> Option<(&str, &str)> {
    let (name, value) = word.split_once('=')?;
    let named = !name.is_empty() && !name.starts_with(|c: char| c.is_ascii_digit());
    (named && name.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_')).then_some((name, value))
}

struct Reader {
    dir: Option<PathBuf>,
    depth: usize,
    steps: Vec<Step>,
    vars: HashMap<String, String>,
    word: Option<String>,
    words: Vec<String>,
}

impl Reader {
    fn put(&mut self, text: &str) {
        self.word.get_or_insert_with(String::new).push_str(text);
    }

    fn end_word(&mut self) {
        self.words.extend(self.word.take());
    }

    fn end_step(&mut self) {
        self.end_word();
        let words = std::mem::take(&mut self.words);
        let mut words: Vec<String> = words.into_iter().skip_while(|w| LEADING.contains(&w.as_str())).collect();
        while let Some((name, value)) = words.first().and_then(|w| assignment(w)) {
            self.vars.insert(name.to_string(), value.to_string());
            words.remove(0);
        }
        let Some(program) = words.first() else { return };
        let shell = ["sh", "bash", "zsh"].contains(&program.rsplit('/').next().unwrap_or_default());
        let script = words.iter().position(|w| w.starts_with('-') && !w.starts_with("--") && w.ends_with('c'));
        if program == "cd" {
            self.dir = words.iter().skip(1).find(|w| *w != "--").and_then(|to| join(self.dir.as_deref(), to));
        } else if let (true, Some(at), true) = (shell, script, self.depth < DEPTH) {
            if let Some(inner) = words.get(at + 1) {
                self.steps.extend(read(inner, self.dir.clone(), self.depth + 1));
            }
        } else {
            self.steps.push(Step { dir: self.dir.clone(), words });
        }
    }

    fn variable(&self, name: &str) -> String {
        match (self.vars.get(name), name) {
            (Some(value), _) => value.clone(),
            (None, "HOME") => std::env::var("HOME").unwrap_or_default(),
            _ => format!("${name}"),
        }
    }
}

/// `path` as seen from `dir`; none when a part of it is only known to the shell.
pub fn join(dir: Option<&Path>, path: &str) -> Option<PathBuf> {
    if path == "-" || path.contains(['$', '*', '?', '`']) {
        return None;
    }
    if path == "~" || path.starts_with("~/") {
        return Some(resolve(Path::new(&std::env::var_os("HOME")?), path.trim_start_matches(['~', '/'])));
    }
    match (Path::new(path).is_absolute(), dir) {
        (true, _) => Some(resolve(Path::new("/"), path)),
        (false, dir) => dir.map(|dir| resolve(dir, path)),
    }
}

fn heredoc(text: &[char]) -> Option<(String, usize)> {
    if !text.starts_with(&['<', '<']) || text.get(2) == Some(&'<') {
        return None;
    }
    let mut at = 2 + usize::from(text.get(2) == Some(&'-'));
    at += text[at..].iter().take_while(|c| **c == ' ').count();
    let quoted = text.get(at).filter(|c| matches!(c, '\'' | '"' | '\\')).copied();
    at += usize::from(quoted.is_some());
    let len = name_len(&text[at..]);
    let end: String = text[at..at + len].iter().collect();
    at += len + usize::from(matches!(quoted, Some('\'' | '"')));
    (len > 0).then_some((end, at))
}

fn skip_bodies(text: &[char], mut at: usize, ends: &mut Vec<String>) -> usize {
    for end in ends.drain(..) {
        while at < text.len() {
            let len = text[at..].iter().take_while(|c| **c != '\n').count();
            let line: String = text[at..at + len].iter().collect();
            at = (at + len + 1).min(text.len());
            if line.trim() == end {
                break;
            }
        }
    }
    at
}

fn read(script: &str, dir: Option<PathBuf>, depth: usize) -> Vec<Step> {
    let text: Vec<char> = script.chars().collect();
    let mut reader = Reader { dir, depth, steps: vec![], vars: HashMap::new(), word: None, words: vec![] };
    let mut ends: Vec<String> = Vec::new();
    let mut quote: Option<char> = None;
    let mut at = 0;
    while at < text.len() {
        let c = text[at];
        let next = text.get(at + 1).copied();
        at += 1;
        if quote == Some('\'') {
            match c {
                '\'' => quote = None,
                _ => reader.put(c.encode_utf8(&mut [0; 4])),
            }
            continue;
        }
        if let Some((end, len)) = heredoc(&text[at - 1..]) {
            ends.push(end);
            at += len - 1;
            continue;
        }
        match c {
            '\n' if !ends.is_empty() => {
                at = skip_bodies(&text, at, &mut ends);
                if quote.is_none() {
                    reader.end_step();
                }
            }
            '\\' => {
                at += 1;
                if let Some(c) = next.filter(|c| *c != '\n') {
                    reader.put(c.encode_utf8(&mut [0; 4]));
                }
            }
            '"' => {
                quote = if quote.is_some() { None } else { Some('"') };
                reader.put("");
            }
            '$' if next.is_some_and(|c| c == '{' || c == '_' || c.is_ascii_alphabetic()) => {
                let braced = next == Some('{');
                let from = at + usize::from(braced);
                let len = name_len(&text[from..]);
                let plain = !braced || text.get(from + len) == Some(&'}');
                let name: String = text[from..from + len].iter().collect();
                if plain {
                    let value = reader.variable(&name);
                    reader.put(&value);
                    at = from + len + usize::from(braced);
                } else {
                    reader.put("$");
                }
            }
            _ if quote.is_some() => reader.put(c.encode_utf8(&mut [0; 4])),
            '\'' => {
                quote = Some('\'');
                reader.put("");
            }
            '#' if reader.word.is_none() => {
                at += text[at..].iter().take_while(|c| **c != '\n').count();
            }
            '&' if next == Some('>') || reader.word.as_deref().is_some_and(|w| w.ends_with('>')) => reader.put("&"),
            '\n' | ';' | '&' | '|' | '(' | ')' | '`' => reader.end_step(),
            c if c.is_whitespace() => reader.end_word(),
            c => reader.put(c.encode_utf8(&mut [0; 4])),
        }
    }
    reader.end_step();
    reader.steps
}

pub fn steps(script: &str, cwd: &Path) -> Vec<Step> {
    read(script, Some(cwd.to_path_buf()), 0)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn of(script: &str) -> Vec<(String, String)> {
        steps(script, Path::new("/repo"))
            .into_iter()
            .map(|s| (s.dir.map_or("?".into(), |d| d.to_string_lossy().into_owned()), s.words.join(" ")))
            .collect()
    }

    fn at(dir: &str, words: &str) -> (String, String) {
        (dir.into(), words.into())
    }

    #[test]
    fn steps_run_where_the_last_cd_went() {
        assert_eq!(
            of("a 1 && cd /wt/x; b 2>&1 | c\ncd ../y\nd"),
            [at("/repo", "a 1"), at("/wt/x", "b 2>&1"), at("/wt/x", "c"), at("/wt/y", "d")]
        );
        assert_eq!(of("W=/wt; X=$W/z; cd \"${X}\" && a"), [at("/wt/z", "a")]);
        assert_eq!(of("cd $UNKNOWN_DIR && a; cd /b && c"), [at("?", "a"), at("/b", "c")]);
        assert_eq!(of("(cd sub && bash -lc 'a; cd in && b')"), [at("/repo/sub", "a"), at("/repo/sub/in", "b")]);
    }

    #[test]
    fn quoted_text_and_heredoc_bodies_are_not_commands() {
        assert_eq!(
            of("git commit -m \"$(cat <<'EOF'\nfix: don't cd /x\n\ncd /bad; \"git push\"\nEOF\n)\" && next"),
            [at("/repo", "git commit -m $(cat )"), at("/repo", "next")]
        );
        assert_eq!(of("cat > f <<EOF\ncd /bad\nEOF\nnext # cd /bad"), [at("/repo", "cat > f"), at("/repo", "next")]);
        assert_eq!(of("echo 'a; cd /bad' \"b && c\""), [at("/repo", "echo a; cd /bad b && c")]);
    }
}
