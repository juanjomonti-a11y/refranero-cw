#Requires AutoHotkey v2.0
#SingleInstance Force
if !A_IsAdmin
    Run('*RunAs "' A_ScriptFullPath '"')

; ==============================================================================
; ENVÍO CONTINUO Y REPETIBLE DE TEXTO LARGO A N1MM (CTRL+K) - BILINGÜE ES / EN
; - Localiza la Entry Window exacta de N1MM (nunca escribe en indicativo/reporte)
; - Verifica que Ctrl+K se ha abierto antes de teclear una sola letra
; - Envía cada carácter al ritmo real de los WPM de N1MM
; - Permite transmitir pulsando ENTER directamente (incluso sin activar la ventana)
; - Conmutador de idioma Español / English guardado en N1MM_CW_Sender.ini
; ==============================================================================

IniFile := A_ScriptDir . "\N1MM_CW_Sender.ini"
wpmActual := Integer(IniRead(IniFile, "Config", "WPM", "22"))
idioma := IniRead(IniFile, "Config", "Idioma", "ES")
abortarEnvio := false
hwndCtrlK := 0

; Diccionario de textos ES / EN
T := Map(
    "ES", Map(
        "titulo",      "Enviar CW a N1MM",
        "instruc",     "Copia cualquier texto (o pulsa Pegar) y pulsa ENTER para transmitir:",
        "btn_tx",      "Transmitir (Enter)",
        "btn_pegar",   "Pegar",
        "btn_limpiar", "Limpiar",
        "btn_parar",   "Parar TX",
        "chk_auto",    "Auto-pegar al copiar",
        "listo",       "Listo.",
        "pegado",      "Texto pegado del portapapeles.",
        "vacio",       "El portapapeles está vacío.",
        "abortado",    "Transmisión abortada.",
        "no_n1mm",     "(No N1MM)",
        "manual",      "(Manual)",
        "listo_enter", "Listo: pulsa ENTER para transmitir.",
        "err_n1mm",    "No se encuentra la ventana principal de N1MM Logger+.",
        "err_foco",    "Error: N1MM no respondió al foco.",
        "err_ctrlk",   "No se pudo abrir Ctrl+K (revisa modo CW).",
        "tx_prog",     "Transmitiendo ({1}/{2})...",
        "tx_ok",       "Enviado OK."
    ),
    "EN", Map(
        "titulo",      "Send CW to N1MM",
        "instruc",     "Copy any text (or click Paste) and press ENTER to transmit:",
        "btn_tx",      "Transmit (Enter)",
        "btn_pegar",   "Paste",
        "btn_limpiar", "Clear",
        "btn_parar",   "Stop TX",
        "chk_auto",    "Auto-paste on copy",
        "listo",       "Ready.",
        "pegado",      "Text pasted from clipboard.",
        "vacio",       "Clipboard is empty.",
        "abortado",    "Transmission aborted.",
        "no_n1mm",     "(No N1MM)",
        "manual",      "(Manual)",
        "listo_enter", "Ready: press ENTER to transmit.",
        "err_n1mm",    "N1MM Logger+ main Entry Window not found.",
        "err_foco",    "Error: N1MM did not respond to focus.",
        "err_ctrlk",   "Could not open Ctrl+K (check CW mode).",
        "tx_prog",     "Transmitting ({1}/{2})...",
        "tx_ok",       "Sent OK."
    )
)

Txt(clave) {
    global T, idioma
    return T[idioma][clave]
}

; Crear la interfaz gráfica
MyGui := Gui("+AlwaysOnTop", Txt("titulo"))
MyGui.SetFont("s10", "Segoe UI")

; Fila superior: Instrucciones + Botón conmutador de idioma
TxtInstruc := MyGui.Add("Text", "w470", Txt("instruc"))
BtnIdioma := MyGui.Add("Button", "x+10 yp-3 w60", (idioma = "ES") ? "🌐 EN" : "🌐 ES")
BtnIdioma.OnEvent("Click", AlternarIdioma)

; Cuadro de texto multilínea (sin WantReturn para que Enter active el botón Default)
EditBox := MyGui.Add("Edit", "xm y+8 w540 h110 vTextoCW")

; 1er botón (izquierda): Transmitir (captura ENTER)
BtnEnviar := MyGui.Add("Button", "Default w135", Txt("btn_tx"))
BtnEnviar.OnEvent("Click", ProcesarYEnviar)

; 2do botón: Pegar manualmente desde el portapapeles
BtnPegar := MyGui.Add("Button", "x+6 w65", Txt("btn_pegar"))
BtnPegar.OnEvent("Click", PegarDesdePortapapeles)

; 3er botón: Limpiar texto
BtnLimpiar := MyGui.Add("Button", "x+6 w68", Txt("btn_limpiar"))
BtnLimpiar.OnEvent("Click", (*) => (EditBox.Value := "", EditBox.Focus()))

; 4to botón: Abortar TX inmediatamente
BtnAbortar := MyGui.Add("Button", "x+6 w75", Txt("btn_parar"))
BtnAbortar.OnEvent("Click", AbortarTransmision)

; Indicador / Control de velocidad WPM
MyGui.Add("Text", "x+10 yp+5", "WPM:")
EditWPM := MyGui.Add("Edit", "x+4 yp-4 w42 Number Center", wpmActual)
MyGui.Add("UpDown", "Range5-80", wpmActual)
TxtEstadoWPM := MyGui.Add("Text", "x+4 yp+4 w65 cGreen", "(Auto)")

; Fila inferior: Casilla auto-pegar y barra de estado
ChkAutoPegar := MyGui.Add("Checkbox", "xm y+12 Checked", Txt("chk_auto"))
TxtProgreso := MyGui.Add("Text", "x+20 w340 cBlue", Txt("listo"))

; Temporizador para leer WPM de N1MM en segundo plano
SetTimer(LeerWPMdeN1MM, 500)

; Auto-pegado al copiar
OnClipboardChange(AlCambiarPortapapeles)

; Guardar posición y configuración
MyGui.OnEvent("Escape", (*) => (GuardarConfig(), MyGui.Hide()))
MyGui.OnEvent("Close", (*) => (GuardarConfig(), ExitApp()))
OnExit((*) => GuardarConfig())
OnMessage(0x0232, (*) => GuardarConfig())

; Atajo global (Alt + C)
!c:: {
    MostrarEnPosicionGuardada()
    EditBox.Focus()
}

; Atajo directo con Enter / Intro numérico cuando la ventana está activa
#HotIf WinActive("ahk_id " . MyGui.Hwnd)
Enter::
NumpadEnter:: {
    ProcesarYEnviar()
}
#HotIf

MostrarEnPosicionGuardada()
EditBox.Focus()

; ==============================================================================
; CONMUTAR IDIOMA ESPAÑOL / INGLÉS
; ==============================================================================
AlternarIdioma(*) {
    global idioma, IniFile
    idioma := (idioma = "ES") ? "EN" : "ES"
    IniWrite(idioma, IniFile, "Config", "Idioma")

    MyGui.Title          := Txt("titulo")
    TxtInstruc.Text      := Txt("instruc")
    BtnIdioma.Text       := (idioma = "ES") ? "🌐 EN" : "🌐 ES"
    BtnEnviar.Text       := Txt("btn_tx")
    BtnPegar.Text        := Txt("btn_pegar")
    BtnLimpiar.Text      := Txt("btn_limpiar")
    BtnAbortar.Text      := Txt("btn_parar")
    ChkAutoPegar.Text    := Txt("chk_auto")
    TxtProgreso.Text     := Txt("listo")
    EditBox.Focus()
}

; ==============================================================================
; LOCALIZAR LA VENTANA PRINCIPAL (ENTRY WINDOW) DE N1MM
; ==============================================================================
ObtenerEntryWindowN1MM() {
    ventanas := WinGetList("ahk_exe N1MMLogger.net.exe")
    for hwnd in ventanas {
        try {
            controles := WinGetControls("ahk_id " . hwnd)
            numEdits := 0
            for c in controles {
                if InStr(c, "EDIT") || InStr(c, "TextBox")
                    numEdits++
            }
            if (numEdits >= 3) {
                return hwnd
            }
        }
    }
    return 0
}

; ==============================================================================
; PEGAR MANUALMENTE DESDE EL PORTAPAPELES
; ==============================================================================
PegarDesdePortapapeles(*) {
    if (A_Clipboard != "") {
        EditBox.Value := A_Clipboard
        EditBox.Focus()
        Send("^{End}")
        TxtProgreso.Text := Txt("pegado")
    } else {
        EditBox.Focus()
        TxtProgreso.Text := Txt("vacio")
    }
}

; ==============================================================================
; ABORTAR TRANSMISIÓN EN CURSO
; ==============================================================================
AbortarTransmision(*) {
    global abortarEnvio, hwndCtrlK
    abortarEnvio := true
    if (hwndCtrlK != 0 && WinExist("ahk_id " . hwndCtrlK)) {
        WinActivate("ahk_id " . hwndCtrlK)
        Sleep(40)
        Send("{Esc}")
    }
    hwndEntry := ObtenerEntryWindowN1MM()
    if (hwndEntry != 0) {
        WinActivate("ahk_id " . hwndEntry)
        Sleep(40)
        Send("{Esc}")
    }
    hwndCtrlK := 0
    TxtProgreso.Text := Txt("abortado")
    MostrarEnPosicionGuardada()
    EditBox.Focus()
}

; ==============================================================================
; LECTURA DE WPM DESDE N1MM EN SEGUNDO PLANO
; ==============================================================================
LeerWPMdeN1MM() {
    global wpmActual
    hwndEntry := ObtenerEntryWindowN1MM()
    if (hwndEntry = 0) {
        TxtEstadoWPM.Text := Txt("no_n1mm")
        TxtEstadoWPM.Opt("cRed")
        return
    }

    try {
        listaControles := WinGetControls("ahk_id " . hwndEntry)
        wpmEncontrado := 0

        for ctrl in listaControles {
            if InStr(ctrl, "EDIT") || InStr(ctrl, "TextBox") {
                textoCtrl := Trim(ControlGetText(ctrl, "ahk_id " . hwndEntry))
                if RegExMatch(textoCtrl, "^(\d{1,2})$", &match) {
                    val := Integer(match[1])
                    if (val >= 5 && val <= 80) {
                        ControlGetPos(,, &w, &h, ctrl, "ahk_id " . hwndEntry)
                        if (w > 15 && w < 70 && h > 12 && h < 35) {
                            wpmEncontrado := val
                            break
                        }
                    }
                }
            }
        }

        if (wpmEncontrado > 0) {
            TxtEstadoWPM.Text := "(N1MM)"
            TxtEstadoWPM.Opt("cGreen")
            if (wpmEncontrado != wpmActual) {
                wpmActual := wpmEncontrado
                EditWPM.Value := wpmActual
                IniWrite(wpmActual, IniFile, "Config", "WPM")
            }
        } else {
            TxtEstadoWPM.Text := Txt("manual")
            TxtEstadoWPM.Opt("cGray")
        }
    } catch {
        TxtEstadoWPM.Text := Txt("manual")
        TxtEstadoWPM.Opt("cGray")
    }
}

; ==============================================================================
; GUARDAR Y RESTAURAR POSICIÓN, WPM E IDIOMA
; ==============================================================================
GuardarConfig() {
    global idioma
    if WinExist("ahk_id " . MyGui.Hwnd) {
        WinGetPos(&x, &y,,, "ahk_id " . MyGui.Hwnd)
        if (x > -10000 && y > -10000) {
            IniWrite(x, IniFile, "Ventana", "PosX")
            IniWrite(y, IniFile, "Ventana", "PosY")
        }
    }
    if (EditWPM.Value != "" && Integer(EditWPM.Value) >= 5) {
        IniWrite(EditWPM.Value, IniFile, "Config", "WPM")
    }
    IniWrite(idioma, IniFile, "Config", "Idioma")
}

MostrarEnPosicionGuardada(opciones := "") {
    posX := IniRead(IniFile, "Ventana", "PosX", "Center")
    posY := IniRead(IniFile, "Ventana", "PosY", "Center")

    if (posX != "Center" && posY != "Center") {
        vLeft := SysGet(76)
        vTop := SysGet(77)
        vRight := vLeft + SysGet(78)
        vBottom := vTop + SysGet(79)

        if (Integer(posX) >= vLeft && Integer(posX) <= vRight - 100 && Integer(posY) >= vTop && Integer(posY) <= vBottom - 50) {
            MyGui.Show("x" . posX . " y" . posY . (opciones != "" ? " " . opciones : ""))
            return
        }
    }
    MyGui.Show(opciones)
}

; ==============================================================================
; AUTO-PEGAR AL COPIAR TEXTO EN WINDOWS (Y ACTIVAR VENTANA PARA PULSAR ENTER)
; ==============================================================================
AlCambiarPortapapeles(DataType) {
    if (DataType = 1 && ChkAutoPegar.Value = 1) {
        textoCopiado := A_Clipboard
        if (Trim(textoCopiado) != "") {
            EditBox.Value := textoCopiado
            MostrarEnPosicionGuardada()
            WinActivate("ahk_id " . MyGui.Hwnd)
            EditBox.Focus()
            Send("^{End}")
            TxtProgreso.Text := Txt("listo_enter")
        }
    }
}

; ==============================================================================
; TRANSMISIÓN CARÁCTER A CARÁCTER SINCRONIZADA CON WPM
; ==============================================================================
ProcesarYEnviar(*) {
    global abortarEnvio, hwndCtrlK
    texto := EditBox.Value
    if (Trim(texto) = "")
        return

    abortarEnvio := false
    LeerWPMdeN1MM()
    GuardarConfig()

    ; 1. Limpiar texto para CW
    texto := StrReplace(texto, "`r`n", " ")
    texto := StrReplace(texto, "`n", " ")
    texto := LimpiarCaracteresCW(texto)

    wpm := Integer(EditWPM.Value)
    if (wpm < 5)
        wpm := 20

    msPorCaracter := Round((12000 / wpm) * 0.92)

    ; 2. Localizar la ventana principal (Entry Window) de N1MM
    hwndEntry := ObtenerEntryWindowN1MM()
    if (hwndEntry = 0) {
        MsgBox(Txt("err_n1mm"), "Error", "Icon!")
        MostrarEnPosicionGuardada()
        EditBox.Focus()
        return
    }

    ; 3. Comprobar si ya existe una ventana modal de Ctrl+K abierta en N1MM
    ventanaAbierta := false
    for hwnd in WinGetList("ahk_exe N1MMLogger.net.exe") {
        if (hwnd != hwndEntry) {
            WinGetPos(,, &w, &h, "ahk_id " . hwnd)
            if (w > 150 && w < 600 && h > 50 && h < 180) {
                hwndCtrlK := hwnd
                WinActivate("ahk_id " . hwndCtrlK)
                if WinWaitActive("ahk_id " . hwndCtrlK,, 1) {
                    ventanaAbierta := true
                    break
                }
            }
        }
    }

    ; 4. Si no estaba abierta, activar la Entry Window exacta y abrir Ctrl+K
    if (!ventanaAbierta) {
        WinActivate("ahk_id " . hwndEntry)
        if !WinWaitActive("ahk_id " . hwndEntry,, 1.5) {
            TxtProgreso.Text := Txt("err_foco")
            return
        }
        Sleep(120)

        Send("{LCtrl down}k{LCtrl up}")
        Sleep(250)

        hwndActivo := WinGetID("A")
        if (hwndActivo = hwndEntry) {
            Send("{LCtrl down}k{LCtrl up}")
            Sleep(250)
            hwndActivo := WinGetID("A")
        }

        if (hwndActivo = hwndEntry) {
            TxtProgreso.Text := Txt("err_ctrlk")
            MostrarEnPosicionGuardada()
            EditBox.Focus()
            return
        }
        hwndCtrlK := hwndActivo
    }

    Sleep(120)

    ; 5. Enviar letra por letra al ritmo real de WPM
    totalChars := StrLen(texto)
    SetKeyDelay(10, 10)

    Loop Parse, texto {
        if (abortarEnvio)
            return

        TxtProgreso.Text := Format(Txt("tx_prog"), A_Index, totalChars)
        SendEvent("{Text}" . A_LoopField)

        if (A_LoopField = " ") {
            Sleep(Round(msPorCaracter * 0.7))
        } else if InStr("0123456789/?=.,", A_LoopField) {
            Sleep(Round(msPorCaracter * 1.35))
        } else {
            Sleep(msPorCaracter)
        }
    }

    ; 6. Esperar 650 ms a que suene la última letra y cerrar la ventana Ctrl+K
    Sleep(650)
    if (hwndCtrlK != 0 && WinExist("ahk_id " . hwndCtrlK)) {
        WinActivate("ahk_id " . hwndCtrlK)
        Sleep(50)
        WinClose("ahk_id " . hwndCtrlK)
        WinWaitClose("ahk_id " . hwndCtrlK,, 1)
    }
    hwndCtrlK := 0
    Sleep(100)

    ; 7. Volver a nuestra ventana dejando el texto intacto para poder repetir con Enter
    TxtProgreso.Text := Txt("tx_ok")
    MostrarEnPosicionGuardada()
    WinActivate("ahk_id " . MyGui.Hwnd)
    EditBox.Focus()
}

; Función auxiliar para convertir tildes y Ñ a caracteres estándar de telegrafía
LimpiarCaracteresCW(str) {
    str := StrUpper(str)
    reemplazos := Map(
        "Á", "A", "É", "E", "Í", "I", "Ó", "O", "Ú", "U", "Ü", "U",
        "À", "A", "È", "E", "Ì", "I", "Ò", "O", "Ù", "U",
        "Ñ", "N", "Ç", "C", "¿", "", "¡", "", "“", "", "”", "", '"', ""
    )
    for k, v in reemplazos {
        str := StrReplace(str, k, v)
    }
    while InStr(str, "  ") {
        str := StrReplace(str, "  ", " ")
    }
    return Trim(str)
}
