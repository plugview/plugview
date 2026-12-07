//! Schedules bounded update requests and presents their download action without installing anything.

use std::rc::Rc;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use adw::prelude::*;

use super::App;
use crate::strings::trf;
use crate::update;

#[derive(Default)]
pub(super) struct UpdateState {
    pub available: Option<plugview_core::Update>,
    pub is_running: bool,
}

impl App {
    pub(super) fn start_update_checks(self: &Rc<Self>) {
        if !self.is_app_launch() || !update::uses_release_feed(option_env!("PLUGVIEW_DISTRIBUTION"), update::sandbox_origin().as_deref()) {
            return;
        }
        self.widgets.update_menu.set_visible(true);
        let weak = Rc::downgrade(self);
        self.widgets.update_toggle.connect_toggled(move |toggle| {
            if let Some(app) = weak.upgrade() {
                app.set_checks_for_updates(toggle.is_active());
            }
        });
        let weak = Rc::downgrade(self);
        self.widgets.update_download.connect_clicked(move |_| {
            if let Some(app) = weak.upgrade() {
                app.open_update_download();
            }
        });
        self.check_for_updates_if_due();
        let weak = Rc::downgrade(self);
        glib::timeout_add_local(Duration::from_secs(60), move || {
            let Some(app) = weak.upgrade() else { return glib::ControlFlow::Break };
            app.check_for_updates_if_due();
            glib::ControlFlow::Continue
        });
    }

    pub(super) fn is_update_menu_open(&self) -> bool {
        self.widgets.update_menu.popover().is_some_and(|popover| popover.is_visible())
    }

    pub(super) fn set_checks_for_updates(self: &Rc<Self>, is_on: bool) {
        self.change_settings(|settings| settings.checks_for_updates = is_on);
        self.widgets.update_toggle.set_active(is_on);
        self.check_for_updates_if_due();
    }

    fn check_for_updates_if_due(self: &Rc<Self>) {
        if !self.is_app_launch() || !update::uses_release_feed(option_env!("PLUGVIEW_DISTRIBUTION"), update::sandbox_origin().as_deref()) {
            return;
        }
        let Ok(now) = SystemTime::now().duration_since(UNIX_EPOCH) else { return };
        {
            let mut state = self.state.borrow_mut();
            if !state.settings.checks_for_updates || state.updates.is_running || !update::is_check_due(state.settings.last_update_check_seconds, now.as_secs())
            {
                return;
            }
            state.settings.last_update_check_seconds = Some(now.as_secs());
            // Do not request if we cannot persist the throttle across restarts.
            if let Err(error) = state.settings.try_save() {
                glib::g_warning!("plugview", "Could not save update check time: {error}");
                return;
            }
            state.updates.is_running = true;
        }
        let kind = update::download_kind(std::path::Path::new("/.flatpak-info").exists(), std::env::var_os("FLATPAK_ID").is_some());
        let weak = Rc::downgrade(self);
        glib::MainContext::default().spawn_local(async move {
            let result = gio::spawn_blocking(move || update::newer_release(kind)).await;
            let Some(app) = weak.upgrade() else { return };
            app.state.borrow_mut().updates.is_running = false;
            match result {
                Ok(Ok(release)) => {
                    if app.state.borrow().settings.checks_for_updates {
                        app.state.borrow_mut().updates.available = release;
                        app.show_available_update();
                    }
                }
                Ok(Err(reason)) => glib::g_debug!("plugview", "Update check failed: {reason}"),
                Err(_) => glib::g_warning!("plugview", "Update check worker failed"),
            }
        });
    }

    fn show_available_update(&self) {
        let state = self.state.borrow();
        if let Some(update) = &state.updates.available {
            self.widgets.update_download.set_label(&trf("Update to {}…", &[&update.version]));
        }
        self.widgets.update_download.set_visible(state.updates.available.is_some());
        drop(state);
        self.update_tray();
    }

    pub(super) fn open_update_download(&self) {
        let url = self.state.borrow().updates.available.as_ref().map(|update| update.download_url.clone());
        if let Some(url) = url {
            gio::AppInfo::launch_default_for_uri_async(&url, gio::AppLaunchContext::NONE, gio::Cancellable::NONE, |result| {
                if let Err(error) = result {
                    glib::g_warning!("plugview", "Could not open update download: {error}");
                }
            });
        }
    }
}
