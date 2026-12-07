//! What plugview remembers between runs (the Mac keeps the same in its user defaults): the card the user picked, the
//! mode and color range picked per card, and the window size. JSON in `$XDG_CONFIG_HOME/plugview/settings.json`.

use std::collections::BTreeMap;
use std::path::PathBuf;

use serde::{Deserialize, Serialize};

#[allow(clippy::struct_excessive_bools, reason = "independent user preferences, not mutually exclusive states")]
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct Settings {
    pub preferred_device_id: Option<String>,
    /// `ModeChoice` keys such as `1920x1080@60`, by device unique ID.
    pub mode_choices: BTreeMap<String, String>,
    /// Full-range colors, by device unique ID.
    pub expands_limited_range: BTreeMap<String, bool>,
    pub window_size: Option<(i32, i32)>,
    /// App launch: a card plugged in while the window is closed opens it and plays.
    pub opens_on_plug_in: bool,
    /// App launch: closing the window keeps plugview in the tray (when the desktop shows tray icons).
    pub keeps_running_in_tray: bool,
    pub launches_at_login: bool,
    pub checks_for_updates: bool,
    /// Unix seconds of the last attempt, including failures, to bound requests across restarts.
    pub last_update_check_seconds: Option<u64>,
}

impl Default for Settings {
    fn default() -> Self {
        Self {
            preferred_device_id: None,
            mode_choices: BTreeMap::new(),
            expands_limited_range: BTreeMap::new(),
            window_size: None,
            opens_on_plug_in: true,
            keeps_running_in_tray: true,
            launches_at_login: false,
            checks_for_updates: true,
            last_update_check_seconds: None,
        }
    }
}

impl Settings {
    fn path() -> PathBuf {
        glib::user_config_dir().join("plugview").join("settings.json")
    }

    /// The saved settings, or the defaults when there are none or they cannot be read.
    #[must_use]
    pub fn load() -> Self {
        std::fs::read_to_string(Self::path()).ok().and_then(|text| serde_json::from_str(&text).ok()).unwrap_or_default()
    }

    /// Saves the settings; a failure only costs remembering them.
    pub fn save(&self) {
        if let Err(error) = self.try_save() {
            log_save_error(&error);
        }
    }

    /// Persist settings before a network attempt; a failed save must not bypass the request interval.
    pub fn try_save(&self) -> Result<(), std::io::Error> {
        let path = Self::path();
        let text = serde_json::to_string_pretty(self)?;
        if let Some(directory) = path.parent() {
            std::fs::create_dir_all(directory)?;
        }
        std::fs::write(path, text)
    }
}

fn log_save_error(error: &std::io::Error) {
    glib::g_warning!("plugview", "Could not save settings: {error}");
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn existing_settings_enable_updates_without_a_previous_check() {
        let settings: Settings = serde_json::from_str(r#"{"launchesAtLogin":true}"#).unwrap_or_default();
        assert!(settings.checks_for_updates);
        assert_eq!(settings.last_update_check_seconds, None);
        assert!(settings.launches_at_login);
    }

    #[test]
    fn update_preferences_survive_serialization() -> Result<(), serde_json::Error> {
        let settings = Settings { checks_for_updates: false, last_update_check_seconds: Some(123_456), ..Settings::default() };
        let saved: Settings = serde_json::from_str(&serde_json::to_string(&settings)?)?;
        assert!(!saved.checks_for_updates);
        assert_eq!(saved.last_update_check_seconds, Some(123_456));
        Ok(())
    }
}
