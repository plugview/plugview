//! The window's text in English and Spanish, worded as the Mac's `es.lproj/Localizable.strings` (and the console
//! checklists from `spec/README.md`, "Español"). Keys are the English text; `{}` marks a value, filled in order.
//!
//! A compiled-in table rather than gettext: about sixty strings in one language do not justify libintl, `.po`/`.mo`
//! tooling and an installed locale directory (in the Flatpak and the tarball alike), and the table cannot go missing at
//! run time. The language follows `LANGUAGE`, `LC_ALL`, `LC_MESSAGES` and `LANG`, in gettext's order; English is the
//! fallback. The command's output never goes through here: it stays the Mac's English, byte for byte.

use std::sync::LazyLock;

/// Brand and product names stay as they are: plugview, PlayStation, Xbox, Nintendo Switch, HDCP, HDMI, VRR, UVC.
pub const SPANISH: &[(&str, &str)] = &[
    // Launcher
    ("WAITING FOR SIGNAL", "ESPERANDO SEÑAL"),
    ("Plug a capture card into a USB port.\nYour console will show up here.", "Conecta una capturadora a un puerto USB.\nTu consola aparecerá aquí."),
    ("Help me connect", "Ayúdame a conectar"),
    ("NO ACCESS TO THE CARD", "SIN ACCESO A LA CAPTURADORA"),
    (
        "Linux lets members of the video group open capture cards.\nRun sudo usermod -aG video $USER, then log out and in.",
        "Linux deja abrir capturadoras a los miembros del grupo video.\nEjecuta sudo usermod -aG video $USER y vuelve a iniciar sesión.",
    ),
    ("COULD NOT START", "NO SE PUDO INICIAR"),
    ("SIGNAL FOUND", "SEÑAL ENCONTRADA"),
    ("Playing the one you used last, or pick another.", "Reproduciendo la última que usaste, o elige otra."),
    ("Pick one. plugview remembers your choice.", "Elige una. plugview recuerda tu elección."),
    ("Play", "Reproducir"),
    ("Play {}", "Reproducir {}"),
    // Controls bar and resolution panel
    ("Mute (M)", "Silenciar (M)"),
    ("Unmute (M)", "Activar sonido (M)"),
    ("Volume", "Volumen"),
    ("Screenshot (S)", "Captura de pantalla (S)"),
    ("Auto", "Auto"),
    ("Resolution and frame rate", "Resolución y cuadros por segundo"),
    ("Capture device", "Dispositivo de captura"),
    ("Full Screen (F)", "Pantalla completa (F)"),
    ("Automatic", "Automático"),
    ("Full-range colors", "Colores de rango completo"),
    ("Turn on if blacks look gray and colors washed out", "Actívalo si los negros se ven grises y los colores deslavados"),
    // Signal watch
    ("NO SIGNAL", "SIN SEÑAL"),
    ("{} stopped sending a picture. Reconnecting…", "{} dejó de enviar imagen. Reconectando…"),
    ("BLACK PICTURE", "IMAGEN NEGRA"),
    (
        "The card sends a black picture. Usually the console's HDCP protection:",
        "La capturadora envía una imagen negra. Casi siempre es la protección HDCP de la consola:",
    ),
    ("NO GAME SOUND", "SIN SONIDO DEL JUEGO"),
    (
        "The card sends silence. The console may be sending surround or Dolby sound:",
        "La capturadora envía silencio. La consola puede estar enviando sonido envolvente o Dolby:",
    ),
    ("No game sound", "Sin sonido del juego"),
    ("Help", "Ayuda"),
    ("Close", "Cerrar"),
    (
        "PlayStation 5: Settings › System › HDMI › turn off Enable HDCP. PlayStation 4: Settings › System › turn off Enable HDCP.",
        "PlayStation 5: Configuración › Sistema › HDMI › desactiva Habilitar HDCP. PlayStation 4: Configuración › Sistema › desactiva Habilitar HDCP.",
    ),
    ("Set the console to 1080p, and turn off 120 Hz and VRR output.", "Pon la consola en 1080p y desactiva la salida de 120 Hz y VRR."),
    (
        "Nintendo Switch: it must sit in its dock. Switch Lite has no video output.",
        "Nintendo Switch: debe estar en su dock. La Switch Lite no tiene salida de video.",
    ),
    ("Unplug the HDMI cable from the card and plug it back in.", "Desconecta el cable HDMI de la capturadora y vuelve a conectarlo."),
    (
        "PlayStation 5: Settings › Sound › Audio Output › Audio Format (Priority) › Linear PCM.",
        "PlayStation 5: Configuración › Sonido › Salida de audio › Formato de audio (prioridad) › Linear PCM.",
    ),
    (
        "Xbox: Settings › General › Volume & audio output › HDMI audio › Stereo uncompressed.",
        "Xbox: Configuración › General › Volumen y salida de audio › Audio HDMI › Estéreo sin comprimir.",
    ),
    ("Nintendo Switch 2: set TV sound to Stereo.", "Nintendo Switch 2: pon el sonido de la TV en Estéreo."),
    (
        "Unplug headphones from the controller or the console: game sound then goes back to HDMI.",
        "Desconecta los audífonos del control o de la consola: el sonido del juego vuelve al HDMI.",
    ),
    // Toasts
    ("Screenshot saved", "Captura de pantalla guardada"),
    ("Show", "Mostrar"),
    ("Could not save the screenshot", "No se pudo guardar la captura de pantalla"),
    ("Check for updates", "Buscar actualizaciones"),
    ("Update to {}…", "Actualizar a {}…"),
    ("Updates", "Actualizaciones"),
    // Tray
    ("Playing {}", "Reproduciendo {}"),
    ("{} is ready", "{} está lista"),
    ("{} cards are ready", "{} capturadoras listas"),
    ("Could not start {}", "No se pudo iniciar {}"),
    ("No access to the card", "Sin acceso a la capturadora"),
    ("Waiting for a capture card", "Esperando una capturadora"),
    ("Open plugview", "Abrir plugview"),
    ("Open when a card is plugged in", "Abrir al conectar una capturadora"),
    ("Stay in the tray when closed", "Seguir en la bandeja al cerrar"),
    ("Launch at login", "Abrir al iniciar sesión"),
    ("Quit plugview", "Salir de plugview"),
    // What the desktop shows for plugview: the idle inhibitor and the background portal's request
    ("Playing a capture card", "Reproduciendo una capturadora"),
    ("Open plugview when a capture card is plugged in", "Abrir plugview al conectar una capturadora"),
];

static IS_SPANISH: LazyLock<bool> = LazyLock::new(|| {
    let variable = |name: &str| std::env::var(name).ok();
    is_spanish(variable("LANGUAGE").as_deref(), variable("LC_ALL").as_deref(), variable("LC_MESSAGES").as_deref(), variable("LANG").as_deref())
});

/// `english` in the user's language.
#[must_use]
pub fn tr(english: &'static str) -> &'static str {
    if *IS_SPANISH { spanish(english).unwrap_or(english) } else { english }
}

/// `english` in the user's language, with each `{}` replaced by the next value.
#[must_use]
pub fn trf(english: &'static str, values: &[&str]) -> String {
    fill(tr(english), values)
}

fn spanish(english: &str) -> Option<&'static str> {
    SPANISH.iter().find(|(key, _)| *key == english).map(|(_, value)| *value)
}

fn fill(template: &str, values: &[&str]) -> String {
    let mut pieces = template.split("{}");
    let mut text = pieces.next().unwrap_or_default().to_owned();
    for (piece, value) in pieces.zip(values.iter().chain(std::iter::repeat(&""))) {
        text.push_str(value);
        text.push_str(piece);
    }
    text
}

/// gettext's rule: the message locale is `LC_ALL`, else `LC_MESSAGES`, else `LANG`; when it is not C or POSIX,
/// `LANGUAGE` (a colon-separated priority list) overrides it. Spanish is any `es` locale (`es_MX.UTF-8`, `es`).
fn is_spanish(language: Option<&str>, lc_all: Option<&str>, lc_messages: Option<&str>, lang: Option<&str>) -> bool {
    let locale = [lc_all, lc_messages, lang].into_iter().flatten().find(|value| !value.is_empty()).unwrap_or("C");
    let is_c = matches!(locale.split(['.', '@']).next(), Some("C" | "POSIX"));
    let preferred = match language.and_then(|list| list.split(':').find(|entry| !entry.is_empty())) {
        Some(first) if !is_c => first,
        _ => locale,
    };
    preferred.split(['_', '.', '@', '-']).next() == Some("es")
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Every literal the window passes to `tr` or `trf`, read from the sources.
    fn english_keys() -> Vec<String> {
        let source = concat!(env!("CARGO_MANIFEST_DIR"), "/src");
        let mut keys = Vec::new();
        let mut folders = vec![std::path::PathBuf::from(source)];
        while let Some(folder) = folders.pop() {
            for entry in std::fs::read_dir(folder).into_iter().flatten().flatten() {
                let path = entry.path();
                if path.is_dir() {
                    folders.push(path);
                } else if path.extension().is_some_and(|extension| extension == "rs") && !path.ends_with("strings.rs") {
                    let text = std::fs::read_to_string(&path).unwrap_or_default();
                    for call in ["tr(", "trf("] {
                        for (start, _) in text.match_indices(call) {
                            if text[..start].ends_with(|character: char| character.is_alphanumeric() || character == '_') {
                                continue;
                            }
                            let Some(rest) = text[start + call.len()..].trim_start().strip_prefix('"') else { continue };
                            let end = rest.find('"').unwrap_or(0);
                            keys.push(rest[..end].replace("\\n", "\n"));
                        }
                    }
                }
            }
        }
        // The checklists go through `tr` line by line.
        keys.extend(crate::ui::notice::PICTURE_HELP.iter().chain(&crate::ui::notice::SOUND_HELP).map(|line| (*line).to_owned()));
        keys
    }

    #[test]
    fn spanish_covers_every_english_key() {
        let keys = english_keys();
        assert!(keys.len() >= 40, "found only {} keys; did the call syntax change?", keys.len());
        let missing: Vec<_> = keys.iter().filter(|key| spanish(key).is_none()).collect();
        assert!(missing.is_empty(), "no Spanish for {missing:?}");
        let unused: Vec<_> = SPANISH.iter().map(|(key, _)| *key).filter(|key| !keys.iter().any(|used| used == key)).collect();
        assert!(unused.is_empty(), "Spanish for text the window no longer shows: {unused:?}");
    }

    #[test]
    fn spanish_keeps_placeholders_and_names() {
        for (english, spanish) in SPANISH {
            assert_eq!(english.matches("{}").count(), spanish.matches("{}").count(), "{english}");
            assert_eq!(english.matches('\n').count(), spanish.matches('\n').count(), "{english}");
            for name in ["plugview", "PlayStation", "Xbox", "Nintendo Switch", "HDCP", "HDMI", "VRR", "Dolby", "$USER"] {
                assert_eq!(english.matches(name).count(), spanish.matches(name).count(), "{name} in {english}");
            }
            assert!(!spanish.contains("PlugView"), "{spanish}");
        }
        let keys: std::collections::HashSet<_> = SPANISH.iter().map(|(key, _)| key).collect();
        assert_eq!(keys.len(), SPANISH.len(), "duplicate keys");
    }

    #[test]
    fn values_fill_in_order() {
        assert_eq!(fill("{} dejó de enviar imagen. Reconectando…", &["Cam Link 4K"]), "Cam Link 4K dejó de enviar imagen. Reconectando…");
        assert_eq!(fill("Play", &[]), "Play");
        assert_eq!(fill("{} and {}", &["a"]), "a and ");
    }

    #[test]
    fn language_follows_gettext_order() {
        assert!(is_spanish(None, None, None, Some("es_MX.UTF-8")));
        assert!(is_spanish(None, None, Some("es_ES.UTF-8"), Some("en_US.UTF-8")));
        assert!(!is_spanish(None, Some("en_US.UTF-8"), Some("es_ES.UTF-8"), Some("es_MX.UTF-8")));
        assert!(is_spanish(Some("es:en"), None, None, Some("en_US.UTF-8")));
        assert!(!is_spanish(Some("es"), None, None, Some("C.UTF-8")), "LANGUAGE is ignored in the C locale");
        assert!(!is_spanish(None, None, None, None));
        assert!(!is_spanish(None, Some(""), None, Some("en_GB.UTF-8")));
        assert!(!is_spanish(None, None, None, Some("et_EE.UTF-8")));
    }
}
