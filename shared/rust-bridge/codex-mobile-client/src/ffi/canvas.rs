#[derive(uniffi::Record)]
pub struct CanvasGalleries {
    pub origin: String,
    pub whiteboard: String,
    pub design: String,
    pub document: String,
    pub slides: String,
}

#[uniffi::export]
pub fn canvas_galleries(address: String) -> Option<CanvasGalleries> {
    let (scheme, authority) = address.trim_matches(' ').split_once("://")?;
    let authority = authority.strip_suffix('/').unwrap_or(authority);
    if !scheme.eq_ignore_ascii_case("https")
        || !authority
            .bytes()
            .all(|c| c.is_ascii_alphanumeric() || b".-:".contains(&c))
        || authority.ends_with(':')
    {
        return None;
    }
    let url = url::Url::parse(&format!("https://{authority}")).ok()?;
    let domain = url.domain()?;
    if url.port() == Some(0)
        || domain.len() > 253
        || domain.split('.').any(|label| {
            label.is_empty() || label.len() > 63 || label.starts_with('-') || label.ends_with('-')
        })
    {
        return None;
    }
    let origin = url.origin().ascii_serialization();
    Some(CanvasGalleries {
        whiteboard: format!("{origin}/?type=whiteboard"),
        design: format!("{origin}/?type=design"),
        slides: format!("{origin}/?type=slides"),
        document: format!("{origin}/?type=doc"),
        origin,
    })
}

#[cfg(test)]
mod tests {
    use super::canvas_galleries;

    #[test]
    fn gallery_links_keep_only_the_selected_origin() {
        let links = canvas_galleries(" HTTPS://Canvi.Team.ts.net:8443/ ".into()).unwrap();
        assert_eq!(links.origin, "https://canvi.team.ts.net:8443");
        assert_eq!(
            links.whiteboard,
            "https://canvi.team.ts.net:8443/?type=whiteboard"
        );
        assert_eq!(links.design, "https://canvi.team.ts.net:8443/?type=design");
        assert_eq!(links.slides, "https://canvi.team.ts.net:8443/?type=slides");
        assert_eq!(links.document, "https://canvi.team.ts.net:8443/?type=doc");
        assert_eq!(
            canvas_galleries("https://example.org:443".into())
                .unwrap()
                .origin,
            "https://example.org"
        );
    }

    #[test]
    fn dns_and_port_boundaries() {
        let label = "a".repeat(63);
        let host = format!("{label}.{label}.{label}.{}", "b".repeat(61));
        assert!(canvas_galleries(format!("https://{host}:65535")).is_some());
        assert!(canvas_galleries(format!("https://{host}b")).is_none());
        assert!(canvas_galleries(format!("https://{label}a.com")).is_none());
        assert!(canvas_galleries("https://a-.example".into()).is_none());
    }

    #[test]
    fn only_ascii_https_server_addresses() {
        for input in [
            "",
            "http://a",
            "file:///a",
            "https://a@b",
            "https://user:pass@a",
            "https://a/b",
            "https://a/..",
            "https://a//",
            "https://a?b",
            "https://a#b",
            "https://a\\b",
            "https://a%2eb",
            "https://a\nb",
            "https://café.example",
            "https://-a.org",
            "https://a..b",
            "https://a:",
            "https://a:65536",
            "https://a:0",
            "https://127.0.0.1",
            "https://[::1]",
        ] {
            assert!(canvas_galleries(input.into()).is_none(), "{input}");
        }
    }
}
