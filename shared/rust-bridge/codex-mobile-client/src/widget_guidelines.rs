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
    let modules = &schema["properties"]["modules"]["items"]["enum"];
    assert!(modules.as_array().unwrap().contains(&"molecule".into()));
    let guide =
        handle_visualize_read_me(&serde_json::json!({"modules":["molecule","molecule"]})).unwrap();
    assert_eq!(guide.matches("## Molecule viewer").count(), 1);
    assert!(!get_guidelines(&["interactive".into()]).contains("## Molecule viewer"));
    assert!(guide.contains(MOLECULE));
    assert!(widget_molecule().len() < 14 * 1024);
}

#[test]
#[ignore = "requires Node, playwright-core, Chromium and THREE_JS pointing to the pinned build"]
fn molecule_widget_lifecycle() {
    let args = [widget_morphdom(), widget_molecule(), MOLECULE.into()];
    let check = r#"
const fs = require('node:fs'), assert = require('node:assert/strict');
const [morph, viewer, guide] = JSON.parse(process.argv[1]);
const sample = guide.split("\n").find(s => s.startsWith("<pre data-molecule>"));
const three = fs.readFileSync(process.env.THREE_JS, 'utf8');
assert(viewer.includes('sha384-' + require('node:crypto').createHash('sha384').update(three).digest('base64')));
(async () => {
  const browser = await require('playwright-core').chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});
  try {
    for (const file of ['ios/Sources/Litter/Views/WidgetWebView.swift',
                         'android/app/src/main/java/com/litter/android/ui/conversation/ConversationTimeline.kt']) {
      const source = fs.readFileSync('../../../apps/' + file,'utf8');
      const shell = source.match(/window\._setContent = function[\s\S]+?(?=window\._runScripts =)/)[0];
      const page = await browser.newPage();
      await page.setContent('<div id="root"></div>');
      for (const content of [morph, three, shell]) await page.addScriptTag({content});
      const result = await page.evaluate(async ({viewer, sample}) => {
        window._morphReady = true;
        window._attachHeightObserver = window._reportHeight = () => {};
        const root = document.getElementById('root'), find = s => root.querySelector(s);
        let requests = 0, pending, disposed = 0;
        document.head.append = node => { requests++; pending = node; };
        for (const key of ['WebGLRenderer','MeshStandardMaterial','SphereGeometry','CylinderGeometry','InstancedMesh']) {
          const Original = THREE[key];
          THREE[key] = function(...args) {
            const item = new Original(...args), dispose = item.dispose.bind(item);
            item.dispose = () => { disposed++; dispose(); };
            return item;
          };
        }
        function show(value = sample) { _setContent(value); (0,eval)(viewer); return !!find('canvas'); }
        const labels = [48,49].map(n => show(sample.replace('Anti','a'.repeat(n))));
        const invalid = !show('<pre data-molecule>{</pre>') && !!find('pre');
        const next = '<section><canvas></canvas><div><select></select><button></button><button></button></div></section>';
        show(sample.replace('"axis":[1,2],','')); _setContent(next); find('button:last-child').click();
        const stale = requests;
        function load() { show(); find('button:last-child').click(); return pending; }
        const late = load(); _setContent(next); late.onload?.();
        const cancelled = !late.onload;
        load().onload();
        _setContent('<section><canvas></canvas></section>');
        const fresh = find('canvas'); fresh.onclick = () => fresh.dataset.clicked = 'yes';
        await Promise.resolve(); find('canvas').click();
        const intact = find('canvas') === fresh && fresh.dataset.clicked === 'yes';
        const replaced = disposed;
        load().onload(); _setContent(sample); await Promise.resolve();
        const stream = !!find('pre') && !find('canvas') && show();
        load().onload(); find('canvas').dispatchEvent(new Event('webglcontextlost'));
        const fallback = !!find('canvas').getContext('2d');
        THREE.CylinderGeometry = class { constructor() { throw Error('allocation'); } };
        load().onload();
        return {labels, invalid, stale, cancelled, intact, replaced, stream, fallback, disposed};
      }, {viewer, sample});
      assert.deepEqual(result, {labels:[true,false], invalid:true, stale:0, cancelled:true, intact:true, replaced:6, stream:true, fallback:true, disposed:22});
      await page.close();
    }
  } finally { await browser.close(); }
})().catch(e => {console.error(e);process.exitCode=1});
"#;
    let mut node = std::process::Command::new("node");
    node.args(["-e", check, &serde_json::to_string(&args).unwrap()]);
    assert!(node.status().unwrap().success());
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
