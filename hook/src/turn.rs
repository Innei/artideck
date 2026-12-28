use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use serde_json::{json, Value};

use crate::input::{nonempty, read_stdin_json, truthy};
use crate::native::{self, Kind};

const AFTER_TOOL_WAIT: Duration = Duration::from_millis(7_000);
const TURN_END_WAIT: Duration = Duration::from_millis(16_500);

fn issues_of(entry: &Value) -> String {
    let issues: Vec<&str> = entry["issues"]
        .as_array()
        .into_iter()
        .flatten()
        .filter_map(Value::as_str)
        .collect();
    format!(
        "{}: {}",
        entry["artifact"].as_str().unwrap_or_default(),
        issues.join("; ")
    )
}

fn pending_of(answer: &Value) -> Vec<String> {
    answer["pending"]
        .as_array()
        .into_iter()
        .flatten()
        .map(|p| {
            format!(
                "{} ({})",
                p["artifact"].as_str().unwrap_or_default(),
                p["stage"].as_str().unwrap_or_default()
            )
        })
        .collect()
}

pub fn after_tool_output(answer: &Value) -> Option<Value> {
    let errors: Vec<String> = answer["errors"]
        .as_array()
        .into_iter()
        .flatten()
        .map(issues_of)
        .collect();
    if !errors.is_empty() {
        return Some(json!({
            "decision": "block",
            "reason": format!(
                "Artideck checked the documents you just edited and found errors to fix:\n{}\nRun `check --artifact <type>/<id> --detail` for the full report.",
                errors.join("\n")
            ),
        }));
    }
    let pending = pending_of(answer);
    let clean: Vec<&str> = answer["clean"]
        .as_array()
        .into_iter()
        .flatten()
        .filter_map(Value::as_str)
        .collect();
    let mut lines = Vec::new();
    if !pending.is_empty() {
        lines.push(format!(
            "Artideck could not finish checking {} in time; run `check` on it before relying on it.",
            pending.join(", ")
        ));
    }
    // Named, not silent: without this line an agent cannot tell a clean check from none and runs its own.
    if !clean.is_empty() {
        lines.push(format!(
            "Artideck checked {} after this edit: clean, no `check` needed.",
            clean.join(", ")
        ));
    }
    if lines.is_empty() {
        return None;
    }
    Some(json!({
        "hookSpecificOutput": {
            "hookEventName": "PostToolUse",
            "additionalContext": lines.join("\n"),
        }
    }))
}

pub fn turn_end_output(answer: &Value) -> Option<Value> {
    if answer["block"] != true {
        let errors: Vec<String> = answer["errors"]
            .as_array()
            .into_iter()
            .flatten()
            .map(issues_of)
            .collect();
        let pending = pending_of(answer);
        let mut lines = Vec::new();
        if !errors.is_empty() {
            lines.push(format!(
                "Artideck: documents from this turn still have errors:\n{}",
                errors.join("\n")
            ));
        }
        if !pending.is_empty() {
            lines.push(format!(
                "Artideck: still checking {}; run `check` on it to see the result.",
                pending.join(", ")
            ));
        }
        return (!lines.is_empty()).then(|| json!({ "systemMessage": lines.join("\n") }));
    }
    let reason = answer["reason"]
        .as_str()
        .filter(|r| !r.is_empty())
        .unwrap_or("errors");
    Some(json!({
        "decision": "block",
        "reason": format!("Artideck's check of the documents written this turn found errors to fix before stopping:\n{reason}"),
    }))
}

pub fn ask_hub(project: &Path, pathname: &str, body: &Value, wait: Duration) -> Option<Value> {
    ask_hub_at(
        &crate::paths::server_info(project),
        project,
        pathname,
        body,
        wait,
    )
}

fn ask_hub_at(
    info_file: &Path,
    project: &Path,
    pathname: &str,
    body: &Value,
    wait: Duration,
) -> Option<Value> {
    let deadline = Instant::now() + wait;
    let info = std::fs::read_to_string(info_file).ok()?;
    let info: Value = serde_json::from_str(&info).ok()?;
    let url = crate::http::parse_url(info.get("url")?.as_str()?)?;
    let key = crate::http::query_param(&url.query, "key").unwrap_or_default();
    let host = if url.host == "localhost" {
        "127.0.0.1"
    } else {
        url.host.as_str()
    };
    let target = format!("{pathname}?key={}", crate::http::encode_component(&key));
    let headers = vec![
        (
            "X-Ryugi-Project",
            crate::http::encode_component(&project.to_string_lossy()),
        ),
        ("Content-Type", "application/json".to_string()),
    ];
    let payload = body.to_string().into_bytes();
    let response = crate::http::request(
        host,
        url.port,
        "POST",
        &target,
        &headers,
        Some(&payload),
        deadline,
    )?;
    (response.status == 200)
        .then(|| serde_json::from_slice(&response.body).ok())
        .flatten()
}

fn project_of(input: &Value, fallback: Option<PathBuf>) -> Option<PathBuf> {
    let cwd = nonempty(input, "cwd")
        .or_else(|| input.get("workspace_roots")?.get(0)?.as_str())
        .or_else(|| input.get("workspacePaths")?.get(0)?.as_str());
    let project = cwd
        .and_then(|c| crate::paths::project_root(Path::new(c)))
        .or(fallback)?;
    let project = crate::paths::hub_project_of(&project);
    crate::paths::has_hub(&project).then_some(project)
}

// Cursor names its session conversation_id, Antigravity conversationId.
fn session_of(input: &Value) -> Option<&str> {
    nonempty(input, "session_id")
        .or_else(|| nonempty(input, "conversation_id"))
        .or_else(|| nonempty(input, "conversationId"))
}

// A turn the person stopped or that failed is not held back to fix documents.
fn turn_finished(input: &Value) -> bool {
    let reason = nonempty(input, "terminationReason");
    let status = nonempty(input, "status");
    reason.is_none_or(|r| r == "NO_TOOL_CALL") && status.is_none_or(|s| s == "completed")
}

fn emit(output: Option<Value>) {
    if let Some(output) = output {
        println!("{output}");
    }
}

fn after_tool_body(host: &str, session: &str) -> Value {
    json!({ "host": host, "session": session })
}

fn after_tool_answer(input: &Value, host: &str, fallback: Option<PathBuf>) -> Option<Value> {
    // Antigravity asks before each model call; the first of a turn follows no tool.
    if input["invocationNum"].as_f64() == Some(0.0) {
        return None;
    }
    let session = session_of(input)?;
    let project = project_of(input, fallback)?;
    let body = after_tool_body(host, session);
    ask_hub(&project, "/api/agent/after-tool", &body, AFTER_TOOL_WAIT)
        .as_ref()
        .and_then(after_tool_output)
}

fn turn_end_answer(input: &Value, host: &str, fallback: Option<PathBuf>) -> Option<Value> {
    if !turn_finished(input) {
        return None;
    }
    let session = session_of(input)?;
    let project = project_of(input, fallback)?;
    let body = turn_end_body(input, host, session);
    ask_hub(&project, "/api/agent/turn-end", &body, TURN_END_WAIT)
        .as_ref()
        .and_then(turn_end_output)
}

fn project_arg(args: &[String], at: usize) -> Option<PathBuf> {
    args.get(at).filter(|p| !p.is_empty()).map(PathBuf::from)
}

fn host_arg(args: &[String], at: usize) -> &str {
    args.get(at)
        .map(String::as_str)
        .filter(|h| !h.is_empty())
        .unwrap_or("claude")
}

/// `after-tool [project] [host]`: the PostToolUse hook, answered in the host's own format.
pub fn after_tool(args: &[String]) {
    let host = host_arg(args, 1);
    let answer = read_stdin_json(Duration::from_secs(1))
        .and_then(|input| after_tool_answer(&input, host, project_arg(args, 0)));
    emit(native::render(host, Kind::AfterTool, answer));
}

/// `check after-tool|turn-end <host> [project]`: the same checks for an extension or a harness whose
/// turn end already reports to the hub elsewhere (Pi, OMP, Codex); never flushes.
pub fn check(args: &[String]) {
    let (Some(kind), Some(host)) = (args.first(), args.get(1)) else {
        return;
    };
    let kind = match kind.as_str() {
        "after-tool" => Kind::AfterTool,
        "turn-end" => Kind::TurnEnd,
        _ => return,
    };
    let fallback = project_arg(args, 2);
    let answer = read_stdin_json(Duration::from_secs(1)).and_then(|input| match kind {
        Kind::AfterTool => after_tool_answer(&input, host, fallback),
        Kind::TurnEnd => turn_end_answer(&input, host, fallback),
    });
    emit(native::render(host, kind, answer));
}

// The hub resolves a worktree to its main checkout; cwd tells it which checkout's branch the turn was on.
fn turn_end_body(input: &Value, host: &str, session: &str) -> Value {
    let mut body = json!({
        "host": host,
        "session": session,
        // Codex, ZCode and OMP say stop_hook_active, Antigravity continuationActive, Cursor loop_count.
        "stopHookActive": truthy(input.get("stop_hook_active"))
            || truthy(input.get("continuationActive"))
            || input["loop_count"].as_u64().is_some_and(|n| n > 0),
    });
    if let Some(cwd) = nonempty(input, "cwd") {
        body["cwd"] = json!(cwd);
    }
    body
}

/// `stop [project] [host]`: the Stop hook, answered in the host's own format, then the flush every
/// Stop hook runs.
pub fn stop(args: &[String]) {
    let host = host_arg(args, 1);
    let input = read_stdin_json(Duration::from_secs(1));
    let answer = input
        .as_ref()
        .and_then(|input| turn_end_answer(input, host, project_arg(args, 0)));
    let printed = native::render(host, Kind::TurnEnd, answer);
    let quiet = printed.is_some();
    emit(printed);
    crate::flush::run_with(&args[..args.len().min(1)], input, quiet);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn errors_after_a_tool_block_with_every_document_named() {
        let out = after_tool_output(&json!({
            "errors": [{ "artifact": "document/a", "issues": ["bad block"] }, { "artifact": "document/b", "issues": ["x", "y"] }],
            "pending": [],
        }))
        .unwrap();
        assert_eq!(out["decision"], "block");
        let reason = out["reason"].as_str().unwrap();
        assert!(reason.contains("document/a") && reason.contains("document/b"));
    }

    #[test]
    fn pending_after_a_tool_adds_context_without_blocking() {
        let out = after_tool_output(&json!({
            "errors": [],
            "pending": [{ "artifact": "document/a", "stage": "validating" }],
        }))
        .unwrap();
        assert!(out.get("decision").is_none());
        assert_eq!(out["hookSpecificOutput"]["hookEventName"], "PostToolUse");
        assert!(out["hookSpecificOutput"]["additionalContext"]
            .as_str()
            .unwrap()
            .contains("document/a"));
    }

    #[test]
    fn a_clean_check_names_the_documents_so_the_agent_can_skip_its_own() {
        let out = after_tool_output(&json!({
            "errors": [],
            "pending": [],
            "clean": ["document/a", "document/b"],
        }))
        .unwrap();
        assert!(out.get("decision").is_none());
        assert_eq!(out["hookSpecificOutput"]["hookEventName"], "PostToolUse");
        let context = out["hookSpecificOutput"]["additionalContext"]
            .as_str()
            .unwrap();
        assert!(context.contains("document/a") && context.contains("document/b"));
    }

    #[test]
    fn an_answer_without_findings_prints_nothing() {
        // A hub from before clean lists answers like this for a clean edit, and for no edit at all.
        assert!(after_tool_output(&json!({ "errors": [], "pending": [] })).is_none());
        assert!(after_tool_output(&json!({ "errors": [], "pending": [], "clean": [] })).is_none());
        assert!(turn_end_output(&json!({ "block": false, "errors": [], "pending": [] })).is_none());
    }

    #[test]
    fn each_harness_names_its_session_and_whether_the_turn_was_already_continued() {
        let cursor = json!({ "conversation_id": "c1", "loop_count": 1, "status": "completed" });
        assert_eq!(session_of(&cursor), Some("c1"));
        assert_eq!(
            turn_end_body(&cursor, "cursor", "c1")["stopHookActive"],
            true
        );
        let agy = json!({ "conversationId": "g1", "continuationActive": false, "terminationReason": "NO_TOOL_CALL" });
        assert_eq!(session_of(&agy), Some("g1"));
        assert_eq!(
            turn_end_body(&agy, "antigravity", "g1")["stopHookActive"],
            false
        );
    }

    #[test]
    fn a_turn_the_person_stopped_is_not_held_back() {
        assert!(turn_finished(&json!({ "session_id": "s" })));
        assert!(!turn_finished(
            &json!({ "terminationReason": "USER_CANCELED" })
        ));
        assert!(!turn_finished(&json!({ "status": "aborted" })));
        assert!(turn_end_answer(
            &json!({ "status": "aborted", "session_id": "s" }),
            "cursor",
            None
        )
        .is_none());
    }

    #[test]
    fn a_check_names_the_host_that_asked() {
        let input = json!({ "session_id": "s", "cwd": "/repo", "stop_hook_active": true });
        assert_eq!(turn_end_body(&input, "pi", "s")["host"], "pi");
        assert_eq!(
            after_tool_body("omp", "s"),
            json!({ "host": "omp", "session": "s" })
        );
    }

    #[test]
    fn a_turn_end_names_the_checkout_it_ran_in() {
        let input =
            json!({ "session_id": "s", "cwd": "/repo/wt/feature", "stop_hook_active": true });
        let body = turn_end_body(&input, "claude", "s");
        assert_eq!(body["cwd"], "/repo/wt/feature");
        assert_eq!(body["stopHookActive"], true);
        assert!(turn_end_body(&json!({ "session_id": "s" }), "claude", "s")
            .get("cwd")
            .is_none());
    }

    #[test]
    fn a_turn_end_block_stops_the_turn_with_the_hub_reason() {
        let out = turn_end_output(&json!({ "block": true, "reason": "document/a: bad" })).unwrap();
        assert_eq!(out["decision"], "block");
        assert!(out["reason"].as_str().unwrap().contains("document/a: bad"));
    }

    #[test]
    fn a_turn_end_that_cannot_block_still_tells_the_person_what_is_left() {
        let released = turn_end_output(&json!({
            "block": false,
            "errors": [{ "artifact": "document/a", "issues": ["bad block"] }],
            "pending": [],
        }))
        .unwrap();
        assert!(released.get("decision").is_none());
        assert!(released["systemMessage"]
            .as_str()
            .unwrap()
            .contains("document/a: bad block"));
        let waiting = turn_end_output(&json!({
            "block": false,
            "errors": [],
            "pending": [{ "artifact": "document/b", "stage": "merging" }],
        }))
        .unwrap();
        assert!(waiting["systemMessage"]
            .as_str()
            .unwrap()
            .contains("document/b (merging)"));
    }

    #[test]
    fn a_hub_answer_is_read_from_the_registered_server() {
        let t = crate::testdir::TestDir::new("turn-ask");
        let (port, rx) = crate::http::tests::serve_once(
            b"HTTP/1.1 200 OK\r\nContent-Length: 14\r\n\r\n{\"block\":true}",
        );
        let info = t.write(
            "server-info",
            &format!("{{\"url\":\"http://127.0.0.1:{port}/?key=k\"}}"),
        );
        let answer = ask_hub_at(
            &info,
            t.path(),
            "/api/agent/turn-end",
            &json!({"host":"claude"}),
            Duration::from_secs(3),
        );
        assert_eq!(answer, Some(json!({ "block": true })));
        let got = String::from_utf8(rx.recv_timeout(Duration::from_secs(3)).unwrap()).unwrap();
        assert!(
            got.starts_with("POST /api/agent/turn-end?key=k HTTP/1.1\r\n"),
            "{got}"
        );
    }
}
