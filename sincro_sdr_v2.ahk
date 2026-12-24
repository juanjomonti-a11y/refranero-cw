#Requires AutoHotkey v2.0
#SingleInstance Force
SetTitleMatchMode(2)
CoordMode("Mouse", "Screen")
CoordMode("Pixel", "Screen")
SetMouseDelay(0)

global relBoxX := 0
global relBoxY := 0
global ultimoComandoSet := ""
global leyendoAhora := false
global pendingX := 0
global pendingY := 0

SetTimer(VigilarCambiosFrontal, 100)

ObtenerVentanaFrontal()
{
    for pat in ["Frontal Real SDR", "IC-7300", "Elecraft K4", "TS-890S", "FTX-1", "FLEX-8400M"]
    {
        hwnd := WinActive(pat)
        if hwnd
            return hwnd
    }
    return 0
}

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
    global relBoxX, relBoxY, ultimoComandoSet, leyendoAhora

    if (leyendoAhora)
        return

    hwnd := ObtenerVentanaFrontal()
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
            ToolTip("⚠️ Haz doble clic una vez en la caja blanca de frecuencia del KiwiSDR para calibrar")
            SetTimer(() => ToolTip(), -3000)
            return
        }

        try {
            WinGetPos(&wx, &wy, &ww, &wh, hwnd)
        } catch {
            return
        }

        leyendoAhora := true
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
        leyendoAhora := false
    }
    else
    {
        ultimoComandoSet := ""
    }
}

#HotIf ObtenerVentanaFrontal()

~LButton::
{
    global relBoxX, relBoxY, leyendoAhora, pendingX, pendingY

    if (leyendoAhora)
        return

    hwnd := ObtenerVentanaFrontal()
    if !hwnd
        return

    MouseGetPos(&mx, &my)
    try {
        WinGetPos(&wx, &wy, &ww, &wh, hwnd)
    } catch {
        return
    }

    ; 1. Doble clic: SOLO calibra si aún NO está calibrado (relBoxX = 0).
    if (A_PriorHotkey = "~LButton" && A_TimeSincePriorHotkey < 400)
    {
        if (relBoxX = 0 && relBoxY = 0 && my > wy + (wh * 0.48))
        {
            SetTimer(DispararLecturaRetardada, 0)
            relBoxX := mx - wx
            relBoxY := my - wy

            if LeerYSincronizarHaciaFrontal(wx, wy, mx, my, true)
            {
                ToolTip("✅ Caja KiwiSDR calibrada")
                SetTimer(() => ToolTip(), -1500)
            }
            else
            {
                relBoxX := 0
                relBoxY := 0
            }
        }
        return
    }

    ; 2. Esperar a soltar el botón izquierdo para no interferir al arrastrar
    KeyWait("LButton")

    if (leyendoAhora || !ObtenerVentanaFrontal())
        return

    MouseGetPos(&endX, &endY)
    if (Abs(endX - mx) > 5 || Abs(endY - my) > 5)
        return

    ; 3. Clic simple en los botones + / -, modos o cascada cuando ya está calibrado
    if (relBoxX > 0 && relBoxY > 0 && my > wy + relBoxY - 25 && my < wy + wh - 15)
    {
        boxX := wx + relBoxX
        boxY := wy + relBoxY

        ; Ignorar clic simple dentro de la propia caja numérica para permitir escribir manual
        if (Abs(mx - boxX) < 55 && Abs(my - boxY) < 15)
            return

        pendingX := endX
        pendingY := endY
        SetTimer(DispararLecturaRetardada, -280)
    }
}

DispararLecturaRetardada()
{
    global leyendoAhora, pendingX, pendingY
    if (leyendoAhora)
        return
    hwnd := ObtenerVentanaFrontal()
    if !hwnd
        return
    try {
        WinGetPos(&wx, &wy, &ww, &wh, hwnd)
    } catch {
        return
    }
    LeerYSincronizarHaciaFrontal(wx, wy, pendingX, pendingY, false)
}

LeerYSincronizarHaciaFrontal(wx, wy, returnX, returnY, esDobleClic := false)
{
    global relBoxX, relBoxY, leyendoAhora
    if (leyendoAhora)
        return false

    leyendoAhora := true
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

    ; Primero comprueba que sea texto numérico puro antes de convertir a Number()
    if !RegExMatch(freqTexto, "^[0-9]+([.,][0-9]+)?$")
    {
        Click(wx + 30, wy + 220)
        MouseMove(returnX, returnY, 0)
        OcultarCursor(false)
        leyendoAhora := false
        return false
    }

    freqNum := Number(StrReplace(freqTexto, ",", "."))
    if (freqNum < 10 || freqNum > 30000)
    {
        Click(wx + 30, wy + 220)
        MouseMove(returnX, returnY, 0)
        OcultarCursor(false)
        leyendoAhora := false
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

    Sleep(60)
    leyendoAhora := false
    return true
}

#HotIf

F12::
{
    Suspend(-1)
    ToolTip(A_IsSuspended ? "⏸️ Sincro SDR PAUSADO (F12)" : "▶️ Sincro SDR ACTIVO (F12)")
    SetTimer(() => ToolTip(), -1500)
}

F10::
{
    global relBoxX, relBoxY, ultimoComandoSet, leyendoAhora
    SetTimer(DispararLecturaRetardada, 0)
    relBoxX := 0
    relBoxY := 0
    ultimoComandoSet := ""
    leyendoAhora := false
    ToolTip("🔄 Calibración reiniciada (F10): haz doble clic en la caja blanca del KiwiSDR")
    SetTimer(() => ToolTip(), -2500)
}
