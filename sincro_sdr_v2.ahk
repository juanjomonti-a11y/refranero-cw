#Requires AutoHotkey v2.0
#SingleInstance Force
SetTitleMatchMode(2)
CoordMode("Mouse", "Screen")
CoordMode("Pixel", "Screen")
SetMouseDelay(0)

global relBoxX := 0
global relBoxY := 0
global ultimoComandoSet := ""

; Vigila cada 100 ms si el frontal envía un cambio [SET:frecuencia:modo]
SetTimer(VigilarCambiosFrontal, 100)

OcultarCursor(ocultar)
{
    static oculto := false
    if (ocultar && !oculto) {
        DllCall("User32.dll\ShowCursor", "Int", 0)
        oculto := true
    } else if (!ocultar && oculto) {
        DllCall("User32.dll\ShowCursor", "Int", 1)
        oculto := false
    }
}

VigilarCambiosFrontal()
{
    global relBoxX, relBoxY, ultimoComandoSet

    hwnd := WinActive("Frontal Real SDR")
    if !hwnd
        return

    try {
        titulo := WinGetTitle(hwnd)
    } catch {
        return
    }

    if RegExMatch(titulo, "\[SET:([0-9.]+):([A-Z]+)\]", &m)
    {
        comandoActual := m[1] . ":" . m[2]
        if (comandoActual = ultimoComandoSet)
            return
        ultimoComandoSet := comandoActual

        if (relBoxX = 0 || relBoxY = 0)
        {
            ToolTip("⚠️ Haz doble clic una vez en la caja de frecuencia del KiwiSDR para calibrar")
            SetTimer(() => ToolTip(), -3000)
            return
        }

        try {
            WinGetPos(&wx, &wy, &ww, &wh, hwnd)
        } catch {
            return
        }

        boxX := wx + relBoxX
        boxY := wy + relBoxY

        MouseGetPos(&origX, &origY)
        OcultarCursor(true)

        Click(boxX, boxY)
        Sleep(35)
        Send("^a")
        Sleep(25)
        SendText(m[1])
        Sleep(25)
        Send("{Enter}")
        Sleep(45)

        botones := Map("AM", -27, "LSB", 114, "USB", 160, "CW", 202, "FM", 252)
        modo := m[2]
        if botones.Has(modo)
        {
            Click(boxX + botones[modo], boxY + 60)
            Sleep(25)
        }

        Click(wx + 30, wy + 220)
        MouseMove(origX, origY, 0)
        OcultarCursor(false)
    }
    else
    {
        ultimoComandoSet := ""
    }
}

#HotIf WinActive("Frontal Real SDR")

~LButton::
{
    global relBoxX, relBoxY

    hwnd := WinActive("Frontal Real SDR")
    if !hwnd
        return

    MouseGetPos(&mx, &my)
    try {
        WinGetPos(&wx, &wy, &ww, &wh, hwnd)
    } catch {
        return
    }

    ; 1. Doble clic en la mitad inferior para calibrar la caja de frecuencia del KiwiSDR
    if (A_PriorHotkey = "~LButton" && A_TimeSincePriorHotkey < 400)
    {
        if (my > wy + (wh * 0.48))
        {
            prevX := relBoxX
            prevY := relBoxY
            relBoxX := mx - wx
            relBoxY := my - wy

            if LeerYSincronizarHaciaFrontal(wx, wy, mx, my, true)
            {
                ToolTip("✅ Caja KiwiSDR calibrada")
                SetTimer(() => ToolTip(), -1500)
            }
            else
            {
                relBoxX := prevX
                relBoxY := prevY
            }
        }
        return
    }

    ; 2. Esperar a soltar el botón izquierdo para no interferir si estás arrastrando la cascada
    KeyWait("LButton")

    if !WinActive("Frontal Real SDR")
        return

    MouseGetPos(&endX, &endY)
    if (Abs(endX - mx) > 5 || Abs(endY - my) > 5)
        return

    ; 3. Clic simple en botones + / -, modos o cascada cuando ya está calibrado
    if (relBoxX > 0 && relBoxY > 0 && my > wy + relBoxY - 25 && my < wy + wh - 15)
    {
        boxX := wx + relBoxX
        boxY := wy + relBoxY

        ; Ignorar clic simple dentro de la propia caja numérica para permitir escribir manual
        if (Abs(mx - boxX) < 55 && Abs(my - boxY) < 15)
            return

        Sleep(220)
        LeerYSincronizarHaciaFrontal(wx, wy, endX, endY, false)
    }
}

LeerYSincronizarHaciaFrontal(wx, wy, returnX, returnY, esDobleClic := false)
{
    global relBoxX, relBoxY
    boxX := wx + relBoxX
    boxY := wy + relBoxY

    A_Clipboard := ""

    OcultarCursor(true)
    if (!esDobleClic)
    {
        Click(boxX, boxY)
        Sleep(40)
    }
    else
    {
        Sleep(50)
    }

    Send("^a")
    Sleep(35)
    Send("^c")
    ClipWait(0.25)
    freqTexto := Trim(A_Clipboard)

    ; Quita el subrayado azul de selección dentro de la caja blanca
    Click(boxX, boxY)
    Sleep(20)

    ; Si lo copiado no es una frecuencia numérica válida, aborta sin descalibrar ni pegar nada
    if !RegExMatch(freqTexto, "^[0-9]+([.,][0-9]+)?$")
    {
        Click(wx + 30, wy + 220)
        MouseMove(returnX, returnY, 0)
        OcultarCursor(false)
        return false
    }

    botones := Map("AM", -27, "LSB", 114, "USB", 160, "CW", 202, "FM", 252)
    modoDetectado := ""
    for nombreModo, dx in botones
    {
        if PixelSearch(&px, &py, boxX + dx - 5, boxY + 55, boxX + dx + 5, boxY + 65, 0x00FF00, 75)
        {
            modoDetectado := nombreModo
            break
        }
    }

    Click(wx + 30, wy + 220)
    MouseMove(returnX, returnY, 0)
    OcultarCursor(false)

    Sleep(30)
    Send("^+v")
    Sleep(35)
    SendText(Trim(freqTexto . " " . modoDetectado))
    Sleep(25)
    Send("{Enter}")
    return true
}

#HotIf

F12::
{
    Suspend(-1)
    ToolTip(A_IsSuspended ? "⏸️ Sincro SDR PAUSADO (F12)" : "▶️ Sincro SDR ACTIVO (F12)")
    SetTimer(() => ToolTip(), -1500)
}
