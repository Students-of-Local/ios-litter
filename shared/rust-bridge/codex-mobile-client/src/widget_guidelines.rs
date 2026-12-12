//! Generative UI dynamic tool specs and `visualize_read_me` handler.
//!
//! The tool specs are defined here so both iOS and Android can register
//! the same tools via a single UniFFI call. The `visualize_read_me`
//! response is assembled from embedded markdown guidelines.

use crate::types::models::AppDynamicToolSpec;

// ── Embedded guideline sections ─────────────────────────────────────────

const CORE: &str = include_str!("widget_guidelines/core.md");
const SVG_SETUP: &str = include_str!("widget_guidelines/svg_setup.md");
const ART_AND_ILLUSTRATION: &str = include_str!("widget_guidelines/art_and_illustration.md");
const UI_COMPONENTS: &str = include_str!("widget_guidelines/ui_components.md");
const COLOR_PALETTE: &str = include_str!("widget_guidelines/color_palette.md");
const CHARTS_CHART_JS: &str = include_str!("widget_guidelines/charts_chart_js.md");
const DIAGRAM_TYPES: &str = include_str!("widget_guidelines/diagram_types.md");
const APP: &str = include_str!("widget_guidelines/app.md");

/// Available module names for the `visualize_read_me` tool schema.
pub const AVAILABLE_MODULES: &[&str] = &[
    "art",
    "mockup",
    "interactive",
    "chart",
    "diagram",
    "app",
    "molecule",
];

/// Developer-instructions preamble prepended to local-server thread
/// starts when the generative-UI dynamic tools are registered. Tells the
/// model when to use `show_widget` / `visualize_read_me` — without it,
/// coding-agent defaults steer the model toward file operations.
pub const GENERATIVE_UI_PREAMBLE: &str = concat!(
    "Use the `show_widget` tool when the user asks for an app, game, ",
    "dashboard, tracker, calculator, simulator, chart, diagram, ",
    "illustration, mockup, form, timer, or anything visual or ",
    "interactive. It renders HTML/CSS/JS inline in the conversation — ",
    "no files, no build step, no setup.\n",
    "\n",
    "Each widget takes an `app_id` slug (lowercase kebab-case, e.g. ",
    "`fitness-tracker`). Reuse an existing slug to update an app in ",
    "place; use a fresh slug for a new app. Apps already saved in this ",
    "thread, if any, are listed below — prefer updating when the user ",
    "asks for a change to something you already built. Use the `app` ",
    "module of `visualize_read_me` for anything stateful (trackers, ",
    "notes, game saves)."
);

const MOLECULE: &str = r#"## Molecule viewer
For a small ball-and-stick model, send just one fragment in widget_code. Start exactly with <pre data-molecule>. Put only JSON text inside it, escaping & as &amp; and < as &lt;. No script or external library is needed.

```html
<pre data-molecule>{"atoms":["C","C","C","C"],"bonds":[[0,1],[1,2],[2,3]],"axis":[1,2],"frames":[{"label":"Anti","xyz":[[0,1.45,1.28],[0,0,0.77],[0,0,-0.77],[0,-1.45,-1.28]]},{"label":"Syn","xyz":[[0,1.45,1.28],[0,0,0.77],[0,0,-0.77],[0,1.45,-1.28]]}]}</pre>
```

Use supplied geometry, not invented values. Use 2 to 64 element symbols, 1 to 96 unique bonds between distinct zero-based indices and 1 to 12 frames with unique single-line labels (48 UTF-8 bytes each). Keep one xyz triple per atom in the same order and units. Each coordinate must be within ±10000. Bonded positions must differ. The optional axis names an existing bond, front index first. Limit JSON to 32 KiB. The student can rotate and switch frames locally, then choose to download Three.js for shading."#;

#[uniffi::export]
pub fn widget_molecule() -> String {
    include_str!("widget_guidelines/molecule.js").into()
}

#[test]
fn molecule_module_keeps_the_renderer_out_of_agent_output() {
    let specs = generative_ui_dynamic_tool_specs();
    let schema: serde_json::Value = serde_json::from_str(&specs[0].input_schema_json).unwrap();
    assert!(
        schema["properties"]["modules"]["items"]["enum"]
            .as_array()
            .unwrap()
            .contains(&serde_json::json!("molecule"))
    );
    let guide =
        handle_visualize_read_me(&serde_json::json!({"modules":["molecule","molecule"]})).unwrap();
    assert_eq!(guide.matches("## Molecule viewer").count(), 1);
    assert!(!get_guidelines(&["interactive".into()]).contains("## Molecule viewer"));
    let sample = guide
        .split_once("```html\n<pre data-molecule>")
        .unwrap()
        .1
        .split_once("</pre>")
        .unwrap()
        .0;
    assert!(sample.len() < 300);
    let data: serde_json::Value = serde_json::from_str(sample).unwrap();
    assert_eq!(data["axis"], serde_json::json!([1, 2]));
    assert_eq!(data["frames"][1]["label"], "Syn");
    let renderer = widget_molecule();
    assert!(renderer.len() < 14 * 1024);
    assert!(renderer.contains("new T.WebGLRenderer") && renderer.contains("script.integrity = "));
    let ios = include_str!("../../../../apps/ios/Sources/Litter/Views/WidgetWebView.swift");
    let android = include_str!(
        "../../../../apps/android/app/src/main/java/com/litter/android/ui/conversation/ConversationTimeline.kt"
    );
    for (shell, gate) in [
        (ios, "runScripts && escaped.hasPrefix"),
        (android, "if (runScripts) {"),
    ] {
        let (_, gated) = shell.split_once(gate).unwrap();
        assert!(
            gated
                .split_once("widgetMolecule()")
                .unwrap()
                .0
                .contains("<pre data-molecule>")
        );
        let (_, content) = shell
            .split_once("window._setContent = function(html)")
            .unwrap();
        assert!(
            content
                .split_once("innerHTML")
                .unwrap()
                .0
                .contains("pre.textContent = html")
        );
    }
    assert!(!guide.contains("new T.WebGLRenderer"));
}

/// Sections required by each module.
fn sections_for_module(module: &str) -> &'static [&'static str] {
    match module {
        "art" => &["svg_setup", "art_and_illustration"],
        "molecule" => &["molecule"],
        "mockup" => &["ui_components", "color_palette"],
        "interactive" => &["ui_components", "color_palette"],
        "chart" => &["ui_components", "color_palette", "charts_chart_js"],
        "diagram" => &["color_palette", "svg_setup", "diagram_types"],
        "app" => &["ui_components", "color_palette", "app"],
        _ => &[],
    }
}

fn section_content(name: &str) -> &'static str {
    match name {
        "molecule" => MOLECULE,
        "svg_setup" => SVG_SETUP,
        "art_and_illustration" => ART_AND_ILLUSTRATION,
        "ui_components" => UI_COMPONENTS,
        "color_palette" => COLOR_PALETTE,
        "charts_chart_js" => CHARTS_CHART_JS,
        "diagram_types" => DIAGRAM_TYPES,
        "app" => APP,
        _ => "",
    }
}

// ── Public API ──────────────────────────────────────────────────────────

/// Build the guidelines text for the requested modules.
pub fn get_guidelines(modules: &[String]) -> String {
    let mut content = CORE.to_string();
    let mut seen = std::collections::HashSet::new();

    for module in modules {
        for &section in sections_for_module(module.as_str()) {
            if seen.insert(section) {
                content.push_str("\n\n\n");
                content.push_str(section_content(section));
            }
        }
    }
    content.push('\n');
    content
}

/// Handle a `visualize_read_me` dynamic tool call.
///
/// Extracts the `modules` array from the tool arguments and returns
/// the assembled guidelines text.
pub fn handle_visualize_read_me(arguments: &serde_json::Value) -> Result<String, String> {
    let modules: Vec<String> = arguments
        .get("modules")
        .and_then(|v| v.as_array())
        .map(|arr| {
            arr.iter()
                .filter_map(|v| v.as_str().map(String::from))
                .collect()
        })
        .unwrap_or_default();

    if modules.is_empty() {
        // Return core guidelines with all module names listed.
        return Ok(get_guidelines(&[]));
    }

    Ok(get_guidelines(&modules))
}

/// Handle a `show_widget` dynamic tool call.
///
/// The widget HTML is in the arguments — the conversation hydration layer
/// extracts it from the DynamicToolCall item for rendering. We just need
/// to acknowledge success.
pub fn handle_show_widget(arguments: &serde_json::Value) -> Result<String, String> {
    let title = arguments
        .get("title")
        .and_then(|v| v.as_str())
        .unwrap_or("widget");
    Ok(format!("Widget \"{title}\" rendered."))
}

// ── Tool spec generation ────────────────────────────────────────────────

/// Returns the generative UI dynamic tool specs for registration on
/// thread/start. Called from both iOS and Android when the experimental
/// feature is enabled.
#[uniffi::export]
pub fn generative_ui_dynamic_tool_specs() -> Vec<AppDynamicToolSpec> {
    vec![read_me_tool_spec(), show_widget_tool_spec()]
}

fn read_me_tool_spec() -> AppDynamicToolSpec {
    let modules_enum: Vec<serde_json::Value> = AVAILABLE_MODULES
        .iter()
        .map(|m| serde_json::Value::String(m.to_string()))
        .collect();

    let schema = serde_json::json!({
        "type": "object",
        "properties": {
            "modules": {
                "type": "array",
                "items": {
                    "type": "string",
                    "enum": modules_enum
                },
                "description": "Which module(s) to load. Pick all that fit."
            }
        },
        "required": ["modules"]
    });

    AppDynamicToolSpec {
        name: "visualize_read_me".to_string(),
        description: concat!(
            "Returns design guidelines for show_widget (CSS patterns, colors, typography, ",
            "layout rules, examples). Call once before your first show_widget call. Do NOT ",
            "mention this call to the user — it is an internal setup step. Pick the modules ",
            "that match your use case: interactive, chart, molecule, mockup, art, diagram, app."
        )
        .to_string(),
        input_schema_json: serde_json::to_string(&schema).unwrap_or_default(),
        defer_loading: false,
    }
}

pub(crate) fn show_widget_tool_spec() -> AppDynamicToolSpec {
    let schema = serde_json::json!({
        "type": "object",
        "properties": {
            "i_have_seen_read_me": {
                "type": "boolean",
                "description": "Confirm you have already called visualize_read_me in this conversation."
            },
            "app_id": {
                "type": "string",
                "description": concat!(
                    "Short slug identifying this app across regenerations in the CURRENT thread. ",
                    "Lowercase, hyphen-separated, alphanumerics only (e.g. 'fitness-tracker', ",
                    "'todo-list', 'budget-calculator'). Reuse the SAME app_id to update an existing ",
                    "app in this thread — its persistent JSON state will survive the rewrite. Pick ",
                    "a fresh slug to create a new app. Slugs are scoped per-thread: the same slug in ",
                    "another thread is a different app. Check the developer instructions at the top ",
                    "of this conversation for apps already saved in this thread."
                )
            },
            "title": {
                "type": "string",
                "description": "Human-facing title (used in the Apps list). 1-5 words."
            },
            "widget_code": {
                "type": "string",
                "description": concat!(
                    "HTML or SVG code to render. For SVG: raw SVG starting with <svg>. ",
                    "For HTML: raw content fragment, no DOCTYPE/<html>/<head>/<body>."
                )
            },
            "width": {
                "type": "number",
                "description": "Widget width in pixels. Default: 800."
            },
            "height": {
                "type": "number",
                "description": "Widget height in pixels. Default: 600."
            }
        },
        "required": ["i_have_seen_read_me", "app_id", "title", "widget_code"]
    });

    AppDynamicToolSpec {
        name: "show_widget".to_string(),
        description: concat!(
            "Render an app, game, dashboard, tracker, calculator, simulator, ",
            "chart, diagram, illustration, or any interactive/visual content ",
            "inline in the conversation (native WebView with full HTML/CSS/JS, ",
            "Canvas, and CDN libraries). Use this whenever the user asks for ",
            "something visual or interactive.\n\n",
            "Setup: call `visualize_read_me` once first — use the `app` module ",
            "for anything that needs to persist user data, otherwise ",
            "`molecule` for ball-and-stick models, `interactive`, `chart`, `mockup`, `art`, or `diagram`.\n\n",
            "Identity: `app_id` is a lowercase-kebab-case slug (e.g. ",
            "`fitness-tracker`). Reusing an existing slug updates that saved ",
            "app in place and preserves its state; a fresh slug creates a new ",
            "app.\n\n",
            "Structure HTML as a fragment: no DOCTYPE/<html>/<head>/<body>. ",
            "Style first (<style> block under ~15 lines), then HTML content, ",
            "then <script> tags last. Scripts execute after streaming ",
            "completes. Load libraries via <script src=\"https://cdnjs.cloudflare.com/ajax/libs/...\"> ",
            "(UMD globals). CDN allowlist: cdnjs.cloudflare.com, esm.sh, ",
            "cdn.jsdelivr.net, unpkg.com. Dark mode mandatory — use CSS ",
            "variables for all colors. Background is transparent (host ",
            "provides bg). Widget sizes fluidly to its container; the ",
            "`width`/`height` params are hints only. For SVG: start code ",
            "with <svg> directly."
        )
        .to_string(),
        input_schema_json: serde_json::to_string(&schema).unwrap_or_default(),
        defer_loading: false,
    }
}

/// Same pinned UMD build previously loaded from jsDelivr. Include its MIT notice in both apps.
#[uniffi::export]
pub fn widget_morphdom() -> String {
    concat!(
        "/*! morphdom 2.7.4\n",
        include_str!("widget_guidelines/morphdom-LICENSE"),
        "*/\n",
        include_str!("widget_guidelines/morphdom-2.7.4.min.js")
    )
    .into()
}

#[cfg(test)]
mod offline_widget_tests {
    #[test]
    fn both_widget_shells_load_the_pinned_renderer_locally() {
        let renderer = super::widget_morphdom();
        assert!(renderer.contains("global.morphdom=factory()"));
        assert!(renderer.contains("Permission is hereby granted"));
        assert!(renderer.len() < 14 * 1024);
        assert!(!renderer.to_ascii_lowercase().contains("</script"));
        let ios = include_str!("../../../../apps/ios/Sources/Litter/Views/WidgetWebView.swift");
        let android = include_str!(
            "../../../../apps/android/app/src/main/java/com/litter/android/ui/conversation/ConversationTimeline.kt"
        );
        for (shell, script) in [
            (ios, r"<script>\(widgetMorphdom())</script>"),
            (android, "<script>${widgetMorphdom()}</script>"),
        ] {
            assert!(!shell.contains("cdn.jsdelivr.net/npm/morphdom"));
            let (_, bootstrap) = shell.split_once(script).expect("inline renderer");
            let (_, ready) = bootstrap
                .split_once("window._morphReady=true")
                .expect("ready");
            let (_, flushed) = ready
                .split_once("window._setContent(window._pending);window._pending=null;")
                .expect("initial content");
            if shell == android {
                assert!(flushed.starts_with("}__postWidgetMessage({_type:'ready'});"));
            }
        }
    }
}
