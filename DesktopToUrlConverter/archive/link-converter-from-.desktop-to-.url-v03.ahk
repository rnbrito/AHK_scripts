#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon   ; no tray icon: the script only works through its main window
;@Ahk2Exe-SetMainIcon link-converter-from-.desktop-to-.url.ico

; Variável global para reter a última pasta navegada
;~ global ultimaPasta := "shell:::{088E3905-0323-4B02-9826-5D99428E115F}"
global ultimaPasta := "shell:::{374DE290-123F-4565-9164-39C4925E467B}"
if (InStr(ultimaPasta, "::") == 1 OR InStr(ultimaPasta, "shell:::") == 1 ) {
    ultimaPasta := ResolveParsingName(ultimaPasta)
    ;~ MsgBox(ultimaPasta)
}

; ==============================================================================
; ROTEAMENTO: CLI / Parâmetro vs Interface Gráfica
; ==============================================================================
if (A_Args.Length > 0) {
    TratarArquivoCLI(A_Args[1])
} else {
    CriarInterfaceGUI()
}

ResolveParsingName(parsingName) {
    static IID_IShellItem := "{43826d1e-e718-42ee-bc55-a1e261c37bfe}"
    static SIGDN_FILESYSPATH := 0x80058000

    pIID := Buffer(16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", IID_IShellItem, "Ptr", pIID.Ptr, "Int")

    pItem := 0
    hr := DllCall("shell32\SHCreateItemFromParsingName",
        "WStr", parsingName,
        "Ptr", 0,
        "Ptr", pIID.Ptr,
        "Ptr*", &pItem,
        "Int"
    )

    if (hr != 0 || !pItem)
        return ""

    ; IShellItem::GetDisplayName (vtable slot 5)
    pDisplayName := 0
    hrName := ComCall(5, pItem, "UInt", SIGDN_FILESYSPATH, "Ptr*", &pDisplayName)

    caminho := ""
    if (hrName == 0 && pDisplayName != 0) {
        caminho := StrGet(pDisplayName, "UTF-16")
        DllCall("ole32\CoTaskMemFree", "Ptr", pDisplayName)
    }

    ; Libera a interface IShellItem (IUnknown::Release = vtable slot 2)
    ObjRelease(pItem)
    return caminho
}

; ==============================================================================
; MODO LINHA DE COMANDO / ARRASTAR E SOLTAR
; ==============================================================================
TratarArquivoCLI(caminhoArquivo) {
    if !FileExist(caminhoArquivo) {
        MsgBox("O arquivo especificado não foi encontrado:`n" caminhoArquivo, "Erro", "Iconx")
        ExitApp()
    }

    url := ExtrairUrlDesktop(caminhoArquivo)
    if (url == "") {
        MsgBox("O arquivo selecionado não é um atalho .desktop do tipo URL válido.", "Aviso", "Icon!")
        ExitApp()
    }

    ; Abre no navegador padrão
    Run(url)

    ; Pergunta sobre a conversão
    resposta := MsgBox(
        "A URL foi aberta no navegador padrão:`n" . url . "`n`n" .
        "Deseja converter este arquivo .desktop para um atalho nativo do Windows (.url), preservando a data de modificação original?",
        "Converter Atalho",
        "YesNo Icon?"
    )

    if (resposta = "Yes") {
        if ConverterDesktopParaUrl(caminhoArquivo, url, &novoCaminho) {
            MsgBox("Arquivo convertido com sucesso para:`n" novoCaminho, "Sucesso", "Iconi")
        } else {
            MsgBox("Falha ao converter o arquivo.", "Erro", "Iconx")
        }
    }
    ExitApp()
}

; ==============================================================================
; MODO INTERFACE GRÁFICA (GUI)
; ==============================================================================
CriarInterfaceGUI() {
    global ultimaPasta
    global MainGui := Gui("+Resize", "Conversor de Atalhos .desktop para .url")
    MainGui.SetFont("s9", "Segoe UI")

    ; Controles de seleção de diretório (inicia vazio, sem forçar Documents)
    MainGui.Add("Text", "x15 y15 w80", "Diretório:")
    global EdtPasta := MainGui.Add("Edit", "x95 y12 w550 r1 ReadOnly", "")
    if (ultimaPasta != "")
        EdtPasta.Value := ultimaPasta
    BtnSelecionar := MainGui.Add("Button", "x655 y11 w110 h25", "Selecionar Pasta...")

    global ChkSubpastas := MainGui.Add("Checkbox", "x95 y42 w200", "Incluir subpastas na busca")
    BtnBuscar := MainGui.Add("Button", "x655 y40 w110 h25", "Buscar Arquivos")

    ; ListView com checkboxes
    global LV := MainGui.Add("ListView", "x15 y75 w750 h380 +Checked Grid", ["Arquivo", "URL Alvo", "Modificado em", "Caminho Completo"])
    LV.ModifyCol(1, 180)
    LV.ModifyCol(2, 220)
    LV.ModifyCol(3, 130)
    LV.ModifyCol(4, 200)

    ; Rodapé / Ações
    global TxtStatus := MainGui.Add("Text", "x15 y465 w450", "Clique em 'Selecionar Pasta...' para escolher um diretório.")
    BtnMarcarTodos := MainGui.Add("Button", "x470 y462 w90 h28", "Marcar Todos")
    BtnDesmarcar := MainGui.Add("Button", "x565 y462 w90 h28", "Desmarcar")
    BtnConverter := MainGui.Add("Button", "x660 y462 w105 h28 Default", "Converter")

    ; Eventos
    BtnSelecionar.OnEvent("Click", (*) => SelecionarPasta())
    BtnBuscar.OnEvent("Click", (*) => ListarArquivos())
    BtnMarcarTodos.OnEvent("Click", (*) => AlternarMarcacao(true))
    BtnDesmarcar.OnEvent("Click", (*) => AlternarMarcacao(false))
    BtnConverter.OnEvent("Click", (*) => ExecutarConversaoLote())
    MainGui.OnEvent("Close", (*) => ExitApp())

    MainGui.Show("w780 h505")
    Sleep(250)
    If (DirExist(ultimaPasta))
        ListarArquivos()
}

SelecionarPasta() {
    global ultimaPasta

    ; Se ultimaPasta estiver vazia (""), o diálogo abre ancorado na raiz virtual do Desktop.
    ; Se já contiver um caminho prévio, abre mantendo a árvore no Desktop, mas com a pasta focada.
    startDir := (ultimaPasta != "" && DirExist(ultimaPasta)) ? "*" . ultimaPasta : ""
    pasta := DirSelect(startDir, 1, "Selecione a pasta para escanear arquivos .desktop:")

    if (pasta != "") {
        ultimaPasta := pasta
        EdtPasta.Value := pasta
        ListarArquivos()
    }
}

ListarArquivos() {
    pasta := EdtPasta.Value
    if (pasta == "" || !DirExist(pasta)) {
        SelecionarPasta()
        return
    }

    LV.Delete()
    TxtStatus.Value := "Buscando arquivos..."
    modoBusca := ChkSubpastas.Value ? "R" : "F"

    encontrados := 0
    Loop Files, pasta "\*.desktop", modoBusca {
        url := ExtrairUrlDesktop(A_LoopFileFullPath)
        if (url != "") {
            dataMod := FormatTime(A_LoopFileTimeModified, "dd/MM/yyyy HH:mm:ss")
            LV.Add("Check", A_LoopFileName, url, dataMod, A_LoopFileFullPath)
            encontrados++
        }
    }

    TxtStatus.Value := encontrados " arquivo(s) .desktop de URL encontrado(s)."
}

AlternarMarcacao(marcar) {
    Loop LV.GetCount() {
        LV.Modify(A_Index, (marcar ? "+Check" : "-Check"))
    }
}

ExecutarConversaoLote() {
    totalLinhas := LV.GetCount()
    if (totalLinhas = 0) {
        MsgBox("Nenhum arquivo para converter.", "Aviso", "Icon!")
        return
    }

    itensParaConverter := []
    Loop totalLinhas {
        if (LV.GetNext(A_Index - 1, "Checked") = A_Index) {
            itensParaConverter.Push({
                Row: A_Index,
                Url: LV.GetText(A_Index, 2),
                Caminho: LV.GetText(A_Index, 4)
            })
        }
    }

    if (itensParaConverter.Length = 0) {
        MsgBox("Marque ao menos um arquivo na lista para converter.", "Aviso", "Icon!")
        return
    }

    sucessos := 0
    erros := 0

    ; Converte iterando de trás para frente para possibilitar remoção limpa do ListView
    i := itensParaConverter.Length
    while (i > 0) {
        item := itensParaConverter[i]
        if ConverterDesktopParaUrl(item.Caminho, item.Url, &novoCaminho) {
            LV.Delete(item.Row)
            sucessos++
        } else {
            erros++
        }
        i--
    }

    TxtStatus.Value := "Conversão concluída: " sucessos " convertidos, " erros " erros."
    MsgBox("Processamento concluído!`n`nConvertidos com sucesso: " sucessos "`nErros: " erros, "Status da Conversão", "Iconi")
}

; ==============================================================================
; PARSING E PRESERVAÇÃO DE METADADOS
; ==============================================================================
ExtrairUrlDesktop(caminhoArquivo) {
    try {
        conteudo := FileRead(caminhoArquivo, "UTF-8")
    } catch {
        return ""
    }

    isLink := false
    urlDestino := ""

    Loop Parse, conteudo, "`n", "`r" {
        linha := Trim(A_LoopField)

        if RegExMatch(linha, "i)^Type\s*=\s*Link")
            isLink := true
        else if RegExMatch(linha, "i)^URL\s*=\s*(.+)$", &match)
            urlDestino := match[1]
    }

    return (isLink && urlDestino != "") ? urlDestino : ""
}

ConverterDesktopParaUrl(caminhoDesktop, urlDestino, &caminhoUrlGerado) {
    try {
        SplitPath(caminhoDesktop, &nome, &diretorio, &ext, &nomeSemExt)
        caminhoUrl := (diretorio != "" ? diretorio "\" : "") . nomeSemExt . ".url"

        ; 1. Lê a data/hora original de modificação
        timestampModifOriginal := FileGetTime(caminhoDesktop, "M")
        timestampCreatOriginal := FileGetTime(caminhoDesktop, "C")

        ; 2. Cria o arquivo .url
        conteudoUrl := "[InternetShortcut]`r`nURL=" . urlDestino . "`r`n"
        if FileExist(caminhoUrl)
            FileDelete(caminhoUrl)

        FileAppend(conteudoUrl, caminhoUrl, "UTF-8")

        ; 3. Restaura o carimbo exato de modificação
        FileSetTime(timestampModifOriginal, caminhoUrl, "M")
        FileSetTime(timestampCreatOriginal, caminhoUrl, "C")

        ; 4. Exclui o arquivo original
        FileDelete(caminhoDesktop)

        caminhoUrlGerado := caminhoUrl
        return true
    } catch {
        return false
    }
}