//! Direct-download update checks. GStreamer's libsoup source supplies HTTPS without another HTTP dependency.

use std::time::{Duration, Instant};

use gst::prelude::*;
use plugview_core::{PLUGVIEW_VERSION, Tuning, Update, update_from_feed};

const FEED_URL: &str = "https://plugview.app/releases/latest.json";
const REQUEST_TIMEOUT: Duration = Duration::from_secs(10);
const MAX_FEED_BYTES: usize = 256 * 1024;

/// Sandbox detection is independent of where the bundle was downloaded.
pub fn download_kind(has_flatpak_info: bool, has_flatpak_id: bool) -> &'static str {
    if has_flatpak_info || has_flatpak_id { "flatpak" } else { "app" }
}

/// Store builds must opt out at build time, regardless of the user's saved preference.
pub fn uses_release_feed(distribution: Option<&str>, origin: Option<&str>) -> bool {
    !matches!(distribution, Some("store" | "flathub")) && !matches!(origin, Some("flathub" | "flathub-beta"))
}

pub fn is_check_due(last_check_seconds: Option<u64>, now_seconds: u64) -> bool {
    last_check_seconds.is_none_or(|last| now_seconds.saturating_sub(last) >= Tuning::UPDATE_CHECK_INTERVAL_SECONDS as u64)
}

pub fn sandbox_origin() -> Option<String> {
    let info = glib::KeyFile::new();
    info.load_from_file("/.flatpak-info", glib::KeyFileFlags::NONE).ok()?;
    info.string("Instance", "app-origin").ok().map(|origin| origin.to_string())
}

/// Runs only on a worker. Missing plugins, HTTP errors and invalid feeds are ordinary failures.
pub fn newer_release(kind: &str) -> Result<Option<Update>, String> {
    let feed = read_feed()?;
    update_from_feed(&feed, PLUGVIEW_VERSION, "linux", kind).map_err(|error| format!("invalid release feed: {error:?}"))
}

fn read_feed() -> Result<Vec<u8>, String> {
    let source = gst::ElementFactory::make("souphttpsrc")
        .property("location", FEED_URL)
        .property("user-agent", format!("plugview/{PLUGVIEW_VERSION} (linux)"))
        .property("timeout", REQUEST_TIMEOUT.as_secs() as u32)
        .property("retries", 0_i32)
        .property("automatic-redirect", false)
        .property("blocksize", 16_384_u32)
        .build()
        .map_err(|error| error.to_string())?;
    let sink = gst::ElementFactory::make("appsink").property("sync", false).property("max-buffers", 1_u32).build().map_err(|error| error.to_string())?;
    let pipeline = gst::Pipeline::new();
    pipeline.add_many([&source, &sink]).map_err(|error| error.to_string())?;
    source.link(&sink).map_err(|error| error.to_string())?;
    let result = collect_feed(&pipeline, &sink);
    // Always release the source, including on timeout and oversize responses.
    let _ = pipeline.set_state(gst::State::Null);
    result
}

fn collect_feed(pipeline: &gst::Pipeline, sink: &gst::Element) -> Result<Vec<u8>, String> {
    let deadline = Instant::now() + REQUEST_TIMEOUT;
    let bus = pipeline.bus().ok_or("update pipeline has no bus")?;
    pipeline.set_state(gst::State::Playing).map_err(|error| error.to_string())?;
    let mut feed = Vec::new();
    loop {
        if Instant::now() >= deadline {
            return Err("release feed request timed out".into());
        }
        for message in bus.iter() {
            if let gst::MessageView::Error(error) = message.view() {
                return Err(error.error().to_string());
            }
        }
        let sample = sink.emit_by_name::<Option<gst::Sample>>("try-pull-sample", &[&100_000_000_u64]);
        if let Some(sample) = sample {
            let buffer = sample.buffer().ok_or("release feed has no buffer")?;
            let bytes = buffer.map_readable().map_err(|error| error.to_string())?;
            append_feed_bytes(&mut feed, bytes.as_slice())?;
        } else if sink.property::<bool>("eos") {
            return Ok(feed);
        }
    }
}

fn append_feed_bytes(feed: &mut Vec<u8>, bytes: &[u8]) -> Result<(), String> {
    if bytes.len() > MAX_FEED_BYTES.saturating_sub(feed.len()) {
        return Err("release feed exceeds 256 KiB".into());
    }
    feed.extend_from_slice(bytes);
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn detects_both_flatpak_markers() {
        assert_eq!(download_kind(false, false), "app");
        for markers in [(true, false), (false, true), (true, true)] {
            assert_eq!(download_kind(markers.0, markers.1), "flatpak");
        }
    }

    #[test]
    fn stores_never_read_the_feed() {
        assert!(uses_release_feed(None, None));
        assert!(uses_release_feed(None, Some("plugview")));
        assert!(!uses_release_feed(Some("store"), None));
        assert!(!uses_release_feed(Some("flathub"), None));
        assert!(!uses_release_feed(None, Some("flathub")));
        assert!(!uses_release_feed(None, Some("flathub-beta")));
    }

    #[test]
    fn waits_until_interval_including_clock_rollback() {
        let last = 100_000;
        let interval = Tuning::UPDATE_CHECK_INTERVAL_SECONDS as u64;
        assert!(is_check_due(None, 0));
        assert!(!is_check_due(Some(last), last - 1));
        assert!(!is_check_due(Some(last), last));
        assert!(!is_check_due(Some(last), last + interval - 1));
        assert!(is_check_due(Some(last), last + interval));
        assert!(is_check_due(Some(last), last + interval + 1));
    }

    #[test]
    fn limits_feed_before_appending() {
        let mut feed = vec![0; MAX_FEED_BYTES - 1];
        assert!(append_feed_bytes(&mut feed, &[1]).is_ok());
        assert!(append_feed_bytes(&mut feed, &[2]).is_err());
        assert_eq!(feed.len(), MAX_FEED_BYTES);
        assert_eq!(feed.last(), Some(&1));
    }
}
