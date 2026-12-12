use crate::hydration::AppMessageRenderBlock;
use crate::hydration::AppMessageSegment;
use crate::parser::{AppCodeReviewPayload, AppToolCallCard};

#[derive(uniffi::Object)]
pub struct MessageParser;

#[uniffi::export]
impl MessageParser {
    #[uniffi::constructor]
    pub fn new() -> Self {
        Self
    }

    pub fn parse_tool_calls_typed(&self, text: String) -> Vec<AppToolCallCard> {
        crate::parser::parse_tool_call_message(&text)
            .iter()
            .map(AppToolCallCard::from)
            .collect()
    }

    pub fn parse_code_review_typed(&self, text: String) -> Option<AppCodeReviewPayload> {
        crate::parser::parse_code_review_message(&text)
            .as_ref()
            .map(AppCodeReviewPayload::from)
    }

    pub fn extract_segments_typed(&self, text: String) -> Vec<AppMessageSegment> {
        crate::hydration::extract_message_segments(&text)
            .into_iter()
            .map(AppMessageSegment::from)
            .collect()
    }

    pub fn extract_render_blocks_typed(&self, text: String) -> Vec<AppMessageRenderBlock> {
        crate::hydration::extract_message_render_blocks(&text)
            .into_iter()
            .map(AppMessageRenderBlock::from)
            .collect()
    }

    pub fn preview_document(&self, source: String, svg: bool) -> String {
        preview_document(&source, svg)
    }
}

fn preview_document(source: &str, svg: bool) -> String {
    let sizing = if svg {
        "body&gt;svg:only-child{display:block;width:100%;height:100vh}"
    } else {
        ""
    };
    let escaped = source
        .replace('&', "&amp;")
        .replace('"', "&quot;")
        .replace('<', "&lt;")
        .replace('>', "&gt;");
    format!(
        r#"<!doctype html><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="x-dns-prefetch-control" content="off">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src data:; base-uri 'none'; form-action 'none'">
<style>body{{margin:0}}iframe{{display:block;width:100%;height:100vh;border:0;pointer-events:none}}</style>
<iframe title="Preview" sandbox inert referrerpolicy="no-referrer" srcdoc="&lt;!doctype html&gt;&lt;meta charset=utf-8&gt;&lt;style&gt;body{{margin:0}}{sizing}&lt;/style&gt;{escaped}"></iframe>"#
    )
}

#[cfg(test)]
mod tests {
    use super::preview_document;

    #[test]
    fn keeps_markup_inside_the_sandbox() {
        let html = preview_document(r#"" title="outside"></iframe><div>&quot; ☕</div>"#, false);
        assert_eq!(html.matches("</iframe>").count(), 1);
        assert!(!html.contains(r#"title="outside""#));
        assert!(html.contains("&amp;quot; ☕&lt;/div&gt;"));
        assert!(html.contains("sandbox inert"));
        assert!(html.contains("default-src 'none'; style-src 'unsafe-inline'; img-src data:; base-uri 'none'; form-action 'none'"));
    }

    #[test]
    fn keeps_html_dimensions_and_embedded_assets() {
        let source = r#"<style>@keyframes move {to{left:1px}}</style><svg width="24"/><img src="data:image/png;base64,AAAA">"#;
        let html = preview_document(source, false);
        assert!(!html.contains("svg:only-child"));
        assert!(html.contains("width=&quot;24&quot;"));
        assert!(html.contains("@keyframes move"));
        assert!(html.contains("data:image/png;base64,AAAA"));
    }

    #[test]
    fn preserves_inline_animation() {
        let html = preview_document(r#"<svg><animate dur="2s"/></svg>"#, true);
        assert!(html.contains("svg:only-child"));
        assert!(html.contains("&lt;animate dur=&quot;2s&quot;/&gt;"));
    }
}
