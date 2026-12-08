#Requires AutoHotkey v2.0
#SingleInstance Force
#Requires AutoHotkey v2.0
#SingleInstance Force
if !A_IsAdmin
    Run('*RunAs "' A_ScriptFullPath '"')

; ==============================================================================
; ENVÍO CONTINUO Y REPETIBLE DE TEXTO LARGO A N1MM (CTRL+K)
; - Localiza la Entry Window exacta de N1MM (nunca escribe en indicativo/reporte)
; - Verifica que Ctrl+K se ha abierto antes de teclear una sola letra
; - Envía cada carácter al ritmo real de los WPM de N1MM
; ==============================================================================

IniFile := A_ScriptDir . "\N1MM_CW_Sender.ini"
wpmActual := Integer(IniRead(IniFile, "Config", "WPM", "22"))
abortarEnvio := false
hwndCtrlK := 0

; Crear la interfaz gráfica
MyGui := Gui("+AlwaysOnTop", "Enviar CW a N1MM")
MyGui.SetFont("s10", "Segoe UI")
MyGui.Add("Text",, "Copia cualquier texto (o pulsa Pegar) y pulsa ENTER para transmitir:")

; Cuadro de texto multilínea
EditBox := MyGui.Add("Edit", "w540 h110 vTextoCW WantReturn")

; 1er botón (izquierda): Transmitir (captura ENTER)
BtnEnviar := MyGui.Add("Button", "Default w135", "Transmitir (Enter)")
BtnEnviar.OnEvent("Click", ProcesarYEnviar)

; 2do botón: Pegar manualmente desde el portapapeles
BtnPegar := MyGui.Add("Button", "x+6 w65", "Pegar")
BtnPegar.OnEvent("Click", PegarDesdePortapapeles)

; 3er botón: Limpiar texto
BtnLimpiar := MyGui.Add("Button", "x+6 w68", "Limpiar")
BtnLimpiar.OnEvent("Click", (*) => (EditBox.Value := "", EditBox.Focus()))

; 4to botón: Abortar TX inmediatamente
BtnAbortar := MyGui.Add("Button", "x+6 w75", "Parar TX")
BtnAbortar.OnEvent("Click", AbortarTransmision)

; Indicador / Control de velocidad WPM
MyGui.Add("Text", "x+10 yp+5", "WPM:")
EditWPM := MyGui.Add("Edit", "x+4 yp-4 w42 Number Center", wpmActual)
MyGui.Add("UpDown", "Range5-80", wpmActual)
TxtEstadoWPM := MyGui.Add("Text", "x+4 yp+4 w55 cGreen", "(Auto)")

; Fila inferior: Casilla auto-pegar y barra de estado
ChkAutoPegar := MyGui.Add("Checkbox", "xm y+12 Checked", "Auto-pegar al copiar")
TxtProgreso := MyGui.Add("Text", "x+20 w340 cBlue", "Listo.")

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

MostrarEnPosicionGuardada()
EditBox.Focus()

; ==============================================================================
; LOCALIZAR LA VENTANA PRINCIPAL (ENTRY WINDOW) DE N1MM
; ==============================================================================
ObtenerEntryWindowN1MM() {
    ventanas := WinGetList("ahk_exe N1MMLogger.net.exe")
    for hwnd in ventanas {
        try {
            ; La Entry Window siempre tiene botones de macros (F1, F2...) o múltiples cuadros Edit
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
        TxtProgreso.Text := "Texto pegado del portapapeles."
    } else {
        EditBox.Focus()
        TxtProgreso.Text := "El portapapeles está vacío."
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
    TxtProgreso.Text := "Transmisión abortada."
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
        TxtEstadoWPM.Text := "(No N1MM)"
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
            TxtEstadoWPM.Text := "(Manual)"
            TxtEstadoWPM.Opt("cGray")
        }
    } catch {
        TxtEstadoWPM.Text := "(Manual)"
        TxtEstadoWPM.Opt("cGray")
    }
}

; ==============================================================================
; GUARDAR Y RESTAURAR POSICIÓN Y WPM
; ==============================================================================
GuardarConfig() {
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
; AUTO-PEGAR AL COPIAR TEXTO EN WINDOWS
; ==============================================================================
AlCambiarPortapapeles(DataType) {
    if (DataType = 1 && ChkAutoPegar.Value = 1) {
        textoCopiado := A_Clipboard
        if (Trim(textoCopiado) != "") {
            EditBox.Value := textoCopiado
            MostrarEnPosicionGuardada("NoActivate")
            EditBox.Focus()
            Send("^{End}")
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
        MsgBox("No se encuentra la ventana principal de N1MM Logger+.", "Error", "Icon!")
        MostrarEnPosicionGuardada()
        EditBox.Focus()
        return
    }

    ; 3. Comprobar si ya existe una ventana modal de Ctrl+K abierta en N1MM
    ventanaAbierta := false
    for hwnd in WinGetList("ahk_exe N1MMLogger.net.exe") {
        if (hwnd != hwndEntry) {
            ; Detectar la ventana pequeña de teclado manual CW Send (tiene solo 1 Edit y altura < 160 px)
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
            TxtProgreso.Text := "Error: N1MM no respondió al foco."
            return
        }
        Sleep(120)

        ; Enviar Ctrl+K explícito (Ctrl abajo + k + Ctrl arriba)
        Send("{LCtrl down}k{LCtrl up}")
        Sleep(250)

        hwndActivo := WinGetID("A")
        if (hwndActivo = hwndEntry) {
            ; Reintento único por si N1MM estaba ocupado
            Send("{LCtrl down}k{LCtrl up}")
            Sleep(250)
            hwndActivo := WinGetID("A")
        }

        ; Seguridad: si sigue en la Entry Window, abortar antes de escribir en la casilla de indicativo
        if (hwndActivo = hwndEntry) {
            TxtProgreso.Text := "No se pudo abrir Ctrl+K (revisa modo CW)."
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

        TxtProgreso.Text := "Transmitiendo (" . A_Index . "/" . totalChars . ")..."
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
    TxtProgreso.Text := "Enviado OK."
    MostrarEnPosicionGuardada()
    WinActivate("Enviar CW a N1MM")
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
