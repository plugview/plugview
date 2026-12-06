using System.Globalization;
using Windows.Win32;

namespace Plugview.Windows.Ui;

/// <summary>
/// The window's text in English and Spanish, worded as the Mac's <c>es.lproj/Localizable.strings</c> (the console
/// checklists from <c>spec/README.md</c>, "Español"). Keys are the English text; <c>{0}</c> marks a value.
/// </summary>
/// <remarks>
/// A compiled-in table rather than .resx or .resw: the window is plain Win32 with no XAML for <c>x:Uid</c>, and the
/// executables are NativeAOT with <c>InvariantGlobalization</c>, so satellite assemblies and
/// <c>CultureInfo.CurrentUICulture</c> are not available. The language is the Windows display language
/// (<c>GetUserDefaultUILanguage</c>); English is the fallback. The command's console output never goes through here.
/// </remarks>
internal static class Strings
{
    private const int LangSpanish = 0x0A;

    /// <summary>Brand and product names stay as they are: plugview, PlayStation, Xbox, Nintendo Switch, HDCP, HDMI, VRR.</summary>
    internal static readonly IReadOnlyDictionary<string, string> Spanish = new Dictionary<string, string>
    {
        // Launcher
        ["WAITING FOR PERMISSION"] = "ESPERANDO PERMISO",
        ["Allow camera access in the Windows prompt."] = "Permite el acceso a la cámara en el aviso de Windows.",
        ["Allow microphone access in the Windows prompt."] = "Permite el acceso al micrófono en el aviso de Windows.",
        ["WAITING FOR SIGNAL"] = "ESPERANDO SEÑAL",
        ["Plug a capture card into a USB port.\nYour console will show up here."] = "Conecta una capturadora a un puerto USB.\nTu consola aparecerá aquí.",
        ["Help me connect"] = "Ayúdame a conectar",
        ["SIGNAL FOUND"] = "SEÑAL ENCONTRADA",
        ["Playing the one you used last, or pick another."] = "Reproduciendo la última que usaste, o elige otra.",
        ["Pick one. plugview remembers your choice."] = "Elige una. plugview recuerda tu elección.",
        ["Play"] = "Reproducir",
        ["Play {0}"] = "Reproducir {0}",
        ["COULD NOT START"] = "NO SE PUDO INICIAR",
        ["TWO PERMISSIONS"] = "DOS PERMISOS",
        ["Windows asks for each one when you continue."] = "Windows te pedirá cada uno al continuar.",
        ["Camera"] = "Cámara",
        ["Microphone"] = "Micrófono",
        ["Shows the picture from your capture card. plugview never turns on your PC's camera."] = "Muestra la imagen de tu capturadora. plugview nunca enciende la cámara de tu PC.",
        ["Plays the sound from your console. plugview never listens to your PC's microphone."] = "Reproduce el sonido de tu consola. plugview nunca escucha el micrófono de tu PC.",
        ["Continue"] = "Continuar",
        ["CAMERA ACCESS IS OFF"] = "SIN ACCESO A LA CÁMARA",
        ["MICROPHONE ACCESS IS OFF"] = "SIN ACCESO AL MICRÓFONO",
        ["Turn on Camera access and \"Let desktop apps access your camera\" in Settings › Privacy & security › Camera, then reopen plugview."] =
            "Activa Acceso a la cámara y \"Permitir que las aplicaciones de escritorio accedan a la cámara\" en Configuración › Privacidad y seguridad › Cámara y vuelve a abrir plugview.",
        ["Turn on Microphone access and \"Let desktop apps access your microphone\" in Settings › Privacy & security › Microphone, then reopen plugview."] =
            "Activa Acceso al micrófono y \"Permitir que las aplicaciones de escritorio accedan al micrófono\" en Configuración › Privacidad y seguridad › Micrófono y vuelve a abrir plugview.",
        ["Open Settings"] = "Abrir Configuración",
        // Capture failures shown in the window (the command prints them in English)
        ["{0} is open in another app (OBS, Discord, Camera). Close it and start plugview again."] = "Otra aplicación está usando {0} (OBS, Discord, Cámara). Ciérrala y vuelve a abrir plugview.",
        ["{0} was disconnected."] = "Se desconectó {0}.",
        ["Windows blocks camera access. Turn on Settings › Privacy & security › Camera › Let desktop apps access your camera."] =
            "Windows bloquea el acceso a la cámara. Activa Configuración › Privacidad y seguridad › Cámara › Permitir que las aplicaciones de escritorio accedan a la cámara.",
        // Window buttons
        ["Minimize"] = "Minimizar",
        ["Maximize"] = "Maximizar",
        ["Restore"] = "Restaurar",
        ["Close"] = "Cerrar",
        // Controls bar and resolution menu
        ["Controls"] = "Controles",
        ["Mute (M)"] = "Silenciar (M)",
        ["Unmute (M)"] = "Activar sonido (M)",
        ["Volume"] = "Volumen",
        ["Screenshot (S)"] = "Captura de pantalla (S)",
        ["Resolution and frame rate: {0}"] = "Resolución y cuadros por segundo: {0}",
        ["Auto"] = "Auto",
        ["Capture device"] = "Dispositivo de captura",
        ["Full Screen (F)"] = "Pantalla completa (F)",
        ["Exit Full Screen (F)"] = "Salir de pantalla completa (F)",
        ["Automatic"] = "Automático",
        ["Full-range colors (blacks look gray)"] = "Colores de rango completo (si los negros se ven grises)",
        // Signal watch
        ["The card"] = "La capturadora",
        ["NO SIGNAL"] = "SIN SEÑAL",
        ["{0} stopped sending a picture. Reconnecting…"] = "{0} dejó de enviar imagen. Reconectando…",
        ["BLACK PICTURE"] = "IMAGEN NEGRA",
        ["The card sends a black picture. Usually the console's HDCP protection:"] = "La capturadora envía una imagen negra. Casi siempre es la protección HDCP de la consola:",
        ["NO GAME SOUND"] = "SIN SONIDO DEL JUEGO",
        ["The card sends silence. The console may be sending surround or Dolby sound:"] = "La capturadora envía silencio. La consola puede estar enviando sonido envolvente o Dolby:",
        ["No game sound"] = "Sin sonido del juego",
        ["Help"] = "Ayuda",
        ["PlayStation 5: Settings › System › HDMI › turn off Enable HDCP. PlayStation 4: Settings › System › turn off Enable HDCP."] =
            "PlayStation 5: Configuración › Sistema › HDMI › desactiva Habilitar HDCP. PlayStation 4: Configuración › Sistema › desactiva Habilitar HDCP.",
        ["Set the console to 1080p, and turn off 120 Hz and VRR output."] = "Pon la consola en 1080p y desactiva la salida de 120 Hz y VRR.",
        ["Nintendo Switch: it must sit in its dock. Switch Lite has no video output."] = "Nintendo Switch: debe estar en su dock. La Switch Lite no tiene salida de video.",
        ["Unplug the HDMI cable from the card and plug it back in."] = "Desconecta el cable HDMI de la capturadora y vuelve a conectarlo.",
        ["PlayStation 5: Settings › Sound › Audio Output › Audio Format (Priority) › Linear PCM."] =
            "PlayStation 5: Configuración › Sonido › Salida de audio › Formato de audio (prioridad) › Linear PCM.",
        ["Xbox: Settings › General › Volume & audio output › HDMI audio › Stereo uncompressed."] =
            "Xbox: Configuración › General › Volumen y salida de audio › Audio HDMI › Estéreo sin comprimir.",
        ["Nintendo Switch 2: set TV sound to Stereo."] = "Nintendo Switch 2: pon el sonido de la TV en Estéreo.",
        ["Unplug headphones from the controller or the console: game sound then goes back to HDMI."] =
            "Desconecta los audífonos del control o de la consola: el sonido del juego vuelve al HDMI.",
        // Toasts
        ["Screenshot saved"] = "Captura de pantalla guardada",
        ["Show"] = "Mostrar",
        ["Could not save the screenshot"] = "No se pudo guardar la captura de pantalla",
        ["Kept on top"] = "Siempre al frente",
        ["No longer on top"] = "Ya no está al frente",
        ["Sound is off: turn on Microphone access in Settings"] = "Sin sonido: activa el acceso al micrófono en Configuración",
        ["Open"] = "Abrir",
        ["Turn plugview on in Settings › Apps › Startup"] = "Activa plugview en Configuración › Aplicaciones › Inicio",
        // Tray
        ["plugview · could not start the card"] = "plugview · no se pudo iniciar la capturadora",
        ["plugview · waiting for a card"] = "plugview · esperando una capturadora",
        ["Playing {0}"] = "Reproduciendo {0}",
        ["Signal from {0}"] = "Señal de {0}",
        ["Waiting for a capture card"] = "Esperando una capturadora",
        ["Open plugview"] = "Abrir plugview",
        ["Open when a card is plugged in"] = "Abrir al conectar una capturadora",
        ["Stay in the tray when closed"] = "Seguir en la bandeja al cerrar",
        ["Launch at login"] = "Abrir al iniciar sesión",
        ["Quit plugview"] = "Salir de plugview",
    };

    private static readonly Lazy<bool> IsSpanish = new(() => OperatingSystem.IsWindows() && (PInvoke.GetUserDefaultUILanguage() & 0x3FF) == LangSpanish);

    /// <summary><paramref name="english"/> in the Windows display language.</summary>
    public static string Text(string english) => IsSpanish.Value && Spanish.TryGetValue(english, out var spanish) ? spanish : english;

    /// <summary><paramref name="english"/> in the Windows display language, with <c>{0}</c>, <c>{1}</c>… filled in.</summary>
    public static string Format(string english, params object[] values) => string.Format(CultureInfo.InvariantCulture, Text(english), values);
}
