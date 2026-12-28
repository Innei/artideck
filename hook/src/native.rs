//! A check answer (in Claude Code's hook format, see turn.rs) said the way each harness's hook or
//! extension reads it. Claude Code gets it unchanged; the rest put the errors to fix where the model
//! reads them next, because only Claude Code shows a PostToolUse block's reason to the model.

use serde_json::{json, Value};

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Kind {
    AfterTool,
    TurnEnd,
}

fn block_reason(answer: &Value) -> Option<&str> {
    (answer["decision"] == "block")
        .then(|| answer["reason"].as_str())
        .flatten()
}

fn context(answer: &Value) -> Option<&str> {
    answer["hookSpecificOutput"]["additionalContext"].as_str()
}

/// For the model's next step: the errors to fix, or the pending and clean lines.
fn for_model(answer: &Value) -> Option<&str> {
    block_reason(answer).or_else(|| context(answer))
}

/// What the answer asks for, without any harness's field names: `block` keeps the agent working with
/// that reason, `context` is for the model's next step, `message` is for the person.
pub fn neutral(answer: &Value) -> Value {
    if let Some(reason) = block_reason(answer) {
        return json!({ "block": reason });
    }
    if let Some(text) = context(answer) {
        return json!({ "context": text });
    }
    if let Some(message) = answer["systemMessage"].as_str() {
        return json!({ "message": message });
    }
    json!({})
}

/// `None` prints nothing; Antigravity always needs a JSON object, so it gets `{}` instead.
pub fn render(host: &str, kind: Kind, answer: Option<Value>) -> Option<Value> {
    let rendered = answer.as_ref().and_then(|a| render_answer(host, kind, a));
    match host {
        "antigravity" => Some(rendered.unwrap_or_else(|| json!({}))),
        _ => rendered,
    }
}

fn render_answer(host: &str, kind: Kind, answer: &Value) -> Option<Value> {
    match (host, kind) {
        ("claude", _) => Some(answer.clone()),
        // Artideck's own extensions and plugins, which read the neutral answer.
        ("pi" | "omp" | "hermes", _) => Some(neutral(answer)).filter(|v| v != &json!({})),
        // Codex, ZCode and Muse read Claude Code's fields, but a PostToolUse block would replace the
        // tool's result (Codex) or never reach the model (ZCode), so errors go in as context.
        ("codex" | "zcode" | "muse", Kind::AfterTool) => for_model(answer).map(|text| {
            json!({ "hookSpecificOutput": { "hookEventName": "PostToolUse", "additionalContext": text } })
        }),
        ("codex", Kind::TurnEnd) => Some(answer.clone()),
        ("zcode" | "muse", Kind::TurnEnd) => block_reason(answer)
            .map(|reason| json!({ "decision": "block", "reason": reason })),
        ("cursor", Kind::AfterTool) => {
            for_model(answer).map(|text| json!({ "additional_context": text }))
        }
        ("cursor", Kind::TurnEnd) => {
            block_reason(answer).map(|reason| json!({ "followup_message": reason }))
        }
        ("antigravity", Kind::AfterTool) => for_model(answer).map(|text| {
            json!({ "injectSteps": [{ "systemMessage": { "systemMessage": text } }], "terminationBehavior": "" })
        }),
        ("antigravity", Kind::TurnEnd) => {
            block_reason(answer).map(|reason| json!({ "decision": "continue", "reason": reason }))
        }
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn blocked() -> Value {
        json!({ "decision": "block", "reason": "document/a: bad block" })
    }

    fn clean() -> Value {
        json!({ "hookSpecificOutput": { "hookEventName": "PostToolUse", "additionalContext": "document/a: clean" } })
    }

    #[test]
    fn claude_code_gets_the_answer_unchanged() {
        assert_eq!(
            render("claude", Kind::AfterTool, Some(blocked())),
            Some(blocked())
        );
        assert_eq!(render("claude", Kind::AfterTool, None), None);
    }

    #[test]
    fn extensions_get_the_neutral_answer() {
        assert_eq!(
            render("pi", Kind::AfterTool, Some(blocked())),
            Some(json!({ "block": "document/a: bad block" }))
        );
        assert_eq!(
            render(
                "omp",
                Kind::TurnEnd,
                Some(json!({ "systemMessage": "still checking" }))
            ),
            Some(json!({ "message": "still checking" }))
        );
        assert_eq!(
            render("hermes", Kind::AfterTool, Some(blocked())),
            Some(json!({ "block": "document/a: bad block" }))
        );
        assert_eq!(render("pi", Kind::AfterTool, Some(json!({}))), None);
    }

    #[test]
    fn claude_shaped_harnesses_read_errors_after_a_tool_as_context() {
        for host in ["codex", "zcode", "muse"] {
            let out = render(host, Kind::AfterTool, Some(blocked())).unwrap();
            assert!(out.get("decision").is_none(), "{host}");
            assert_eq!(
                out["hookSpecificOutput"]["additionalContext"],
                "document/a: bad block"
            );
        }
        assert_eq!(
            render("codex", Kind::AfterTool, Some(clean())).unwrap()["hookSpecificOutput"]
                ["additionalContext"],
            "document/a: clean"
        );
    }

    #[test]
    fn a_turn_end_block_keeps_each_harness_going_in_its_own_words() {
        assert_eq!(
            render("codex", Kind::TurnEnd, Some(blocked())),
            Some(blocked())
        );
        assert_eq!(
            render("zcode", Kind::TurnEnd, Some(blocked())),
            Some(blocked())
        );
        assert_eq!(
            render("cursor", Kind::TurnEnd, Some(blocked())),
            Some(json!({ "followup_message": "document/a: bad block" }))
        );
        assert_eq!(
            render("antigravity", Kind::TurnEnd, Some(blocked())),
            Some(json!({ "decision": "continue", "reason": "document/a: bad block" }))
        );
    }

    #[test]
    fn a_message_for_the_person_goes_only_where_the_harness_shows_one() {
        let message = json!({ "systemMessage": "still checking document/b (merging)" });
        assert_eq!(
            render("codex", Kind::TurnEnd, Some(message.clone())),
            Some(message.clone())
        );
        assert_eq!(render("zcode", Kind::TurnEnd, Some(message.clone())), None);
        assert_eq!(render("cursor", Kind::TurnEnd, Some(message.clone())), None);
    }

    #[test]
    fn cursor_and_antigravity_read_after_tool_context_in_their_own_fields() {
        assert_eq!(
            render("cursor", Kind::AfterTool, Some(clean())),
            Some(json!({ "additional_context": "document/a: clean" }))
        );
        let agy = render("antigravity", Kind::AfterTool, Some(blocked())).unwrap();
        assert_eq!(
            agy["injectSteps"][0]["systemMessage"]["systemMessage"],
            "document/a: bad block"
        );
    }

    #[test]
    fn antigravity_always_gets_a_json_object() {
        assert_eq!(
            render("antigravity", Kind::AfterTool, None),
            Some(json!({}))
        );
        assert_eq!(
            render("antigravity", Kind::TurnEnd, Some(clean())),
            Some(json!({}))
        );
    }
}
