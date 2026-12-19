#Requires AutoHotkey v2.0
#SingleInstance Force
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon RecycleBinBrowser.ico
; =============================================================================
;  RecycleBinBrowser — browses and repairs the Recycle Bins of every volume
;  without Windows Explorer: reads the $I (information) and $R (content)
;  pairs directly, shows who deleted each item, when, and from where, and
;  restores, moves or deletes them. Checks and repairs the permissions of the
;  bin folders and shows the bin size limit against the size of each drive.
;
;  Version 1.0.4 — 2026-12-19
;    1.0.4: the window repaints itself (frame and every control) a moment
;           after each resize, maximize or restore, and once after it first
;           shows: buttons and labels no longer keep leftover fragments of
;           what was there before (seen mostly over Remote Desktop). Only
;           this window is repainted, never the whole screen.
;    1.0.3: always compiled on the AutoHotkey v2 Unicode 64-bit base:
;           ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;           own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;           default base can stay on a v1 base for v1 scripts; no need to
;           change it in the Ahk2Exe window before compiling this one.
;    1.0.2: the version in the status bar showed only "1.": the size grip
;           covered the end of the last part. The version now has its own part
;           and the grip an empty one after it.
;    1.0.1: $I files were all shown as damaged: the end of the path was looked
;           for with InStr(path, Chr(0)), which AutoHotkey treats as an empty
;           needle (found at 1), so every path became empty. The path now ends
;           at the first zero character counted in the buffer, as RBCmd reads
;           it; a v2 $I shorter than its length field is read as far as it
;           goes. A damaged $I now says why (open error, size, version, no
;           path) in the Status column and in the details.
;    1.0.0: first version.
;
;  How the Recycle Bin is stored (Windows Vista and later):
;    <volume>\$Recycle.Bin\<SID>\   one folder per user (security identifier)
;      $Ixxxxxx.ext   information: original path, size, deletion time
;      $Rxxxxxx.ext   the deleted file or folder itself (renamed)
;    The six characters after $I/$R are random; the extension is the one of
;    the original name. The $I file has two layouts:
;      version 1 (Vista–8.1): Int64 version, Int64 size, FILETIME deleted,
;                             WCHAR path[260]                  (544 bytes)
;      version 2 (Windows 10+): Int64 version, Int64 size, FILETIME deleted,
;                             UInt32 path length (characters, with the
;                             final zero), WCHAR path[length]
;    Explorer says "The Recycle Bin on X:\ is corrupted" when it cannot read
;    the bin folder (permissions changed, the drive came from another PC or
;    another system) or when an $I file is damaged.
;
;  How to use:
;    * "Read bins" reads $Recycle.Bin on every local volume (fixed and
;      removable, with or without a drive letter). Run as administrator to
;      see every user's bin: the script then reads with the backup privilege,
;      so damaged permissions do not block it. Without administrator rights
;      only the bins the current user can open are read.
;    * Items tab: name, original folder, size, deletion date, user (account
;      name from the SID, or the SID alone when it belongs to another PC),
;      volume, type, status. Filter by volume, by user or by text (accents
;      are compared in composed form, so NFD names from macOS are found).
;      Click a column header to sort. Double-click a row for the details.
;    * "Restore to folder" puts the checked items under the destination
;      folder, keeping their original relative path below a folder named
;      after the volume, e.g. <destination>\Dados (D)\Users\me\file.txt.
;      The volume folder can be "Label (X)", "X", "Label" or none. X is the
;      drive letter written in the $I file (where the item was deleted
;      from); the label is the one of the volume that holds the bin now.
;      "Keep in the bin" copies instead of moving.
;    * "Restore to original location" works like Explorer's Restore.
;    * Existing items are never replaced: " (2)", " (3)"... is added.
;    * Restored items get the permissions of their new folder (the bin may
;      hold permissions for a user of another PC).
;    * "Move to another bin…" moves the checked items to another user's bin
;      and/or to the bin of another volume. Optionally the original location
;      is changed to the target drive (same relative path), so Explorer's
;      Restore puts it back on that drive. A valid $I is written.
;    * "Delete permanently…" removes the checked items ($R and $I), e.g.
;      damaged $I files that make Explorer call the bin corrupted.
;    * Volumes tab: size, free space, bin size limit of the current user
;      (Windows setting MaxCapacity of each volume), how much the bins use,
;      and warnings: when a bin goes over its limit Windows silently empties
;      the oldest items, and an item larger than the limit is deleted
;      permanently instead of going to the bin. "Set size limit…" changes
;      the current user's limit for the selected volume.
;    * Bin folders list: the owner and the permissions of $Recycle.Bin and
;      of each user's folder, checked against what Windows creates:
;        $Recycle.Bin: SYSTEM and Administrators full control, Everyone may
;                      list it and create a folder in it (this folder only);
;        <SID>:        owner = that user; SYSTEM, Administrators and the user
;                      full control, inherited by everything inside.
;      "Repair permissions" (administrator) writes those permissions to the
;      checked folders, with the SID of the folder itself (also when it is a
;      user of another PC) and, optionally, resets the items inside to the
;      same owner and inherited permissions.
;
;  Paths, names and long paths:
;    * Every path given to Windows has the "\\?\" prefix (or is a volume GUID
;      path "\\?\Volume{…}\"), so paths longer than 260 characters work; the
;      v2 $I files hold paths of any length.
;    * Original paths may hold any Unicode (NFD accents, characters forbidden
;      on Windows from Linux/macOS names). They are shown with control
;      characters as ␉ ␊… and lone surrogates as U+FFFD; the Status column
;      says "NFD", "forbidden characters" or "long path". When restoring to a
;      folder, forbidden characters in each part of the path become
;      look-alikes (＜ ＞ ： ＂ ｜ ？ ＊), a dot/space at the end is removed
;      and reserved names (CON, NUL…) get "_"; NFD accents are kept as they
;      are (FileNameNormalizer can convert them).
;    * AutoHotkey's RegEx engine fails (error -10) on texts that start with
;      U+DC00–DFFF/U+FC00–FFFF or end with U+D800–DBFF/U+F800–FBFF, so this
;      script uses no RegEx at all: plain string functions only.
;
;  The "…" folder picker starts at the folder in the field or, when it is
;  empty or does not exist, at "This PC" already expanded to show the drives;
;  the tree root stays the Desktop.
;
;  Settings: language, destination, volume folder naming and options are
;  kept in RecycleBinBrowser.ini next to the script; every restore, move,
;  delete and repair is appended to RecycleBinBrowser-log.tsv.
;
;  Code layout:
;    CLang        - interface texts in English and Portuguese.
;    CText        - names for display, NFC, safe path parts, sizes, dates.
;    CPrivilege   - backup/restore privileges (administrator).
;    CFileApi     - long paths, listing, reading/writing, move/copy/delete.
;    CSid         - SID <-> account names, current user, local profiles.
;    CSecurity    - reading, checking and writing the bin permissions.
;    CVolumes     - local volumes, sizes, bin size limit (registry).
;    CInfoFile    - $I files: parse and build (versions 1 and 2).
;    CBin         - reads the bins; restore, move, delete of one item.
;    CFolderPicker - the "…" folder picker (starts at "This PC", expanded).
;    CSettings    - RecycleBinBrowser.ini.
;    CLog         - RecycleBinBrowser-log.tsv.
;    CMoveDialog  - "Move to another bin" dialog.
;    CMainWindow  - the window.
;    CStatusVersion - version number in the status bar (tooltip, click to copy).
; =============================================================================

sAppName := "RecycleBinBrowser"
sAppVersion := "1.0.4"        ; keep in step with the "Version" line of the header
sAppDate := "2026-12-19"

; The start call is the last line of the script: AutoHotkey v2 sets the static
; variables of each class only when the startup code reaches the class.

; ===========================================================================
;  CLang — interface texts
; ===========================================================================
; ----------------------------------------------------------------------------- repaint after resize
; Repaints a whole window (frame and every child control) a moment after its last size change, so moved
; buttons and labels leave no stale fragments behind (seen after maximize/restore, mostly over RDP).
; Debounced per window: each call restarts a 60 ms one-shot timer, so a drag-resize repaints once when it
; pauses. Only that window is repainted, never the whole screen.
;   piHwnd - the window's handle (Gui.Hwnd).
fScheduleRepaint(piHwnd) {
    static mTimers := Map()
    if !mTimers.Has(piHwnd)
        mTimers[piHwnd] := fRepaintWindow.Bind(piHwnd)
    SetTimer(mTimers[piHwnd], -60)
}

; Timer target of fScheduleRepaint: RedrawWindow with RDW_INVALIDATE|RDW_ERASE|RDW_ALLCHILDREN|
; RDW_UPDATENOW|RDW_FRAME (0x585). Skipped when the window is gone, hidden or minimized.
;   piHwnd - the window's handle.
fRepaintWindow(piHwnd) {
    if !DllCall("IsWindow", "Ptr", piHwnd) || !DllCall("IsWindowVisible", "Ptr", piHwnd) || DllCall("IsIconic", "Ptr", piHwnd)
        return
    DllCall("RedrawWindow", "Ptr", piHwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x585)
}

class CLang {
    static sLang := "en"

    ; key => [English, Portuguese]; {1}, {2}... are placeholders.
    static oText := Map(
        "appTitle", ["Recycle Bin Browser", "Navegador de lixeira"],
        "btnRead", ["&Read bins", "&Ler lixeiras"],
        "btnStop", ["&Stop", "&Parar"],
        "lblVolume", ["Volume:", "Volume:"],
        "lblUser", ["User:", "Usuário:"],
        "lblSearch", ["Search:", "Buscar:"],
        "allVolumes", ["All volumes", "Todos os volumes"],
        "allUsers", ["All users", "Todos os usuários"],
        "tabItems", ["Items", "Itens"],
        "tabVolumes", ["Volumes and permissions", "Volumes e permissões"],
        "colName", ["Name", "Nome"],
        "colFolder", ["Original folder", "Pasta original"],
        "colSize", ["Size", "Tamanho"],
        "colDeleted", ["Deleted", "Excluído em"],
        "colUser", ["User", "Usuário"],
        "colVolume", ["Volume", "Volume"],
        "colType", ["Type", "Tipo"],
        "colStatus", ["Status", "Situação"],
        "typeDir", ["Folder", "Pasta"],
        "typeFile", ["File", "Arquivo"],
        "typeUnknown", ["?", "?"],
        "btnAll", ["Check &all", "&Marcar todos"],
        "btnNone", ["&Uncheck all", "&Desmarcar todos"],
        "lblCount", ["{1} item(s) shown ({2}), {3} checked ({4})", "{1} item(ns) exibido(s) ({2}), {3} marcado(s) ({4})"],
        "lblDest", ["Restore to:", "Restaurar em:"],
        "lblVolFolder", ["Volume folder:", "Pasta do volume:"],
        "volFolderLabelLetter", ["Label (X)", "Rótulo (X)"],
        "volFolderLetter", ["X", "X"],
        "volFolderLabel", ["Label", "Rótulo"],
        "volFolderNone", ["(none)", "(nenhuma)"],
        "chkKeep", ["Keep in the bin (copy)", "Manter na lixeira (copiar)"],
        "btnRestoreTo", ["Restore to &folder", "Restaurar na &pasta"],
        "btnRestoreOrig", ["Restore to &original location", "Restaurar no local &original"],
        "btnMove", ["&Move to another bin…", "&Mover para outra lixeira…"],
        "btnDelete", ["Delete &permanently…", "Excluir &definitivamente…"],
        "btnAdmin", ["Restart as administrator", "Reiniciar como administrador"],
        "versionCopied", ["copied", "copiado"],
        ; volumes tab
        "colVLabel", ["Label", "Rótulo"],
        "colVFs", ["File system", "Sistema de arquivos"],
        "colVTotal", ["Size", "Tamanho"],
        "colVFree", ["Free", "Livre"],
        "colVLimit", ["My bin limit", "Limite da minha lixeira"],
        "colVMine", ["My bin uses", "Minha lixeira usa"],
        "colVAll", ["All bins use", "Todas as lixeiras usam"],
        "colVItems", ["Items", "Itens"],
        "colVNotes", ["Notes", "Observações"],
        "colFSid", ["SID", "SID"],
        "colFOwner", ["Owner", "Proprietário"],
        "colFPerm", ["Permissions", "Permissões"],
        "rootFolder", ["$Recycle.Bin (bin root)", "$Recycle.Bin (raiz da lixeira)"],
        "chkResetItems", ["Also reset the items inside (owner and inherited permissions)", "Redefinir também os itens dentro (proprietário e permissões herdadas)"],
        "btnRecheck", ["&Check permissions", "&Verificar permissões"],
        "btnRepair", ["&Repair permissions of checked", "&Reparar permissões dos marcados"],
        "btnLimit", ["Set &size limit…", "Definir &limite de tamanho…"],
        "limitNotSet", ["not set (Windows default)", "não definido (padrão do Windows)"],
        "limitPolicy", ["{1}% (policy)", "{1}% (política)"],
        "limitValue", ["{1} ({2}% of the drive)", "{1} ({2}% da unidade)"],
        "noteNoBin", ["no bin yet", "ainda sem lixeira"],
        "noteNuke", ["files are deleted at once (bin turned off)", "arquivos são excluídos na hora (lixeira desligada)"],
        "noteFull", ["my bin is {1}% full: Windows will purge the oldest items", "minha lixeira está {1}% cheia: o Windows vai apagar os itens mais antigos"],
        "noteSmall", ["small limit: items larger than {1} are deleted permanently", "limite pequeno: itens maiores que {1} são excluídos definitivamente"],
        "noteNoAcl", ["no permissions on this file system", "este sistema de arquivos não tem permissões"],
        "noteXp", ["has an old RECYCLER folder (Windows XP), not read", "tem uma pasta RECYCLER antiga (Windows XP), não lida"],
        "noteRemovable", ["removable drive: Windows does not use the bin here by default", "unidade removível: o Windows não usa a lixeira aqui por padrão"],
        ; permission check texts
        "permOk", ["OK", "OK"],
        "permNoAcl", ["no permissions (FAT/exFAT)", "sem permissões (FAT/exFAT)"],
        "permUnreadable", ["cannot read: {1}", "não foi possível ler: {1}"],
        "permOwner", ["owner is {1}", "proprietário é {1}"],
        "permNoFull", ["{1} has no full control", "{1} não tem controle total"],
        "permNoCreate", ["Everyone cannot create the user folders", "Todos não podem criar as pastas dos usuários"],
        "permDeny", ["has a deny entry", "tem uma entrada de negação"],
        "permNotProtected", ["inherits from the parent", "herda da pasta acima"],
        "permAttr", ["not hidden+system", "não está oculta+sistema"],
        "permNeedsAdmin", ["access denied: restart as administrator", "acesso negado: reinicie como administrador"],
        ; item status
        "stOk", ["OK", "OK"],
        "stNoR", ["content missing ($R)", "conteúdo ausente ($R)"],
        "stNoI", ["no $I (orphan content)", "sem $I (conteúdo órfão)"],
        "stBadI", ["damaged $I", "$I danificado"],
        "stNfd", ["NFD", "NFD"],
        "stForbidden", ["forbidden characters", "caracteres proibidos"],
        "stLong", ["long path", "caminho longo"],
        ; status bar
        "sbReady", ["Press Read bins.", "Aperte Ler lixeiras."],
        "sbReadyUser", ["Not administrator: only the bins this user can open are read.", "Sem administrador: só as lixeiras que este usuário abre são lidas."],
        "sbReading", ["Reading {1}… {2} item(s)", "Lendo {1}… {2} item(ns)"],
        "sbRead", ["{1} item(s) in {2} bin folder(s) on {3} volume(s), read in {4} s.", "{1} item(ns) em {2} pasta(s) de lixeira em {3} volume(s), lidos em {4} s."],
        "sbReadErrors", [" {1} folder(s) could not be read (see the Volumes tab).", " {1} pasta(s) não puderam ser lidas (veja a aba Volumes)."],
        "sbWorking", ["{1} {2} of {3}: {4}", "{1} {2} de {3}: {4}"],
        "sbCopying", ["{1} {2} of {3}: {4} copied", "{1} {2} de {3}: {4} copiados"],
        "sbDone", ["{1}: {2} done, {3} failed.", "{1}: {2} concluído(s), {3} com falha."],
        "sbElevationCanceled", ["Elevation was canceled.", "A elevação foi cancelada."],
        "actRestore", ["Restoring", "Restaurando"],
        "actMove", ["Moving", "Movendo"],
        "actDelete", ["Deleting", "Excluindo"],
        "actRepair", ["Repairing", "Reparando"],
        ; messages
        "noneChecked", ["No item is checked.", "Nenhum item está marcado."],
        "noDest", ["Choose a destination folder.", "Escolha uma pasta de destino."],
        "confirmRestoreTo", ["{1} {2} item(s) to`n{3}`n`nEach one goes to <destination>\<volume folder>\<original path>.",
            "{1} {2} item(ns) para`n{3}`n`nCada um vai para <destino>\<pasta do volume>\<caminho original>."],
        "verbMove", ["Move", "Mover"],
        "verbCopy", ["Copy", "Copiar"],
        "confirmRestoreOrig", ["Restore {1} item(s) to their original location?`nExisting items are not replaced: “ (2)” is added.",
            "Restaurar {1} item(ns) no local original?`nItens existentes não são substituídos: “ (2)” é acrescentado."],
        "confirmDelete", ["Delete {1} item(s) PERMANENTLY ({2})?`n`nThis cannot be undone.", "Excluir {1} item(ns) DEFINITIVAMENTE ({2})?`n`nIsto não pode ser desfeito."],
        "confirmRepair", ["Write the default permissions to {1} bin folder(s)?{2}", "Gravar as permissões padrão em {1} pasta(s) de lixeira?{2}"],
        "confirmRepairItems", ["`n`nThe items inside get the folder's user as owner and only the folder's permissions.", "`n`nOs itens dentro passam a ter o usuário da pasta como proprietário e só as permissões da pasta."],
        "repairNeedsAdmin", ["Repairing permissions needs administrator rights: use “Restart as administrator”.", "Reparar permissões exige administrador: use “Reiniciar como administrador”."],
        "reportDone", ["{1}: {2} item(s) done.", "{1}: {2} item(ns) concluído(s)."],
        "reportFailed", ["{1} failed:", "{1} com falha:"],
        "andMore", ["… and {1} more.", "… e mais {1}."],
        "errOrigUnknown", ["original location unknown", "local original desconhecido"],
        "errNoVolume", ["target volume not found", "volume de destino não encontrado"],
        "errSame", ["already in that bin", "já está nessa lixeira"],
        "errNoContent", ["no content ($R) to restore", "sem conteúdo ($R) para restaurar"],
        "errLink", ["link not copied: {1}", "link não copiado: {1}"],
        "errCanceled", ["canceled", "cancelado"],
        "errNotRemoved", ["copied, but it could not be removed from the bin: {1}", "copiado, mas não foi possível tirar da lixeira: {1}"],
        "errBadSid", ["Not a valid SID.", "Não é um SID válido."],
        "selectVolume", ["Select a volume in the list above.", "Selecione um volume na lista acima."],
        "limitPrompt", ["Bin size limit of the current user on {1} (size {2}).`nType megabytes, or a percentage such as 10%:",
            "Limite da lixeira do usuário atual em {1} (tamanho {2}).`nDigite megabytes, ou uma porcentagem como 10%:"],
        "limitInvalid", ["Type a number of megabytes (e.g. 20000) or a percentage (e.g. 10%).", "Digite um número de megabytes (ex.: 20000) ou uma porcentagem (ex.: 10%)."],
        "limitSaved", ["Limit of {1} set to {2} for the current user.", "Limite de {1} definido como {2} para o usuário atual."],
        ; menu / details
        "menuDetails", ["&Details…", "&Detalhes…"],
        "menuCopyOrig", ["Copy &original path", "Copiar caminho &original"],
        "menuCopyBin", ["Copy path in the &bin ($R)", "Copiar caminho na &lixeira ($R)"],
        "menuOpenBin", ["Open the bin &folder", "Abrir a &pasta da lixeira"],
        "menuCheckSel", ["&Check selected rows", "&Marcar linhas selecionadas"],
        "menuUncheckSel", ["&Uncheck selected rows", "&Desmarcar linhas selecionadas"],
        "detailText", ["Name: {1}`nOriginal path: {2}`nVolume: {3}`nUser: {4}`nSID: {5}`nDeleted: {6}`nSize: {7} bytes`n$I version: {8}`n$I file: {9}`n$R file: {10}`nStatus: {11}",
            "Nome: {1}`nCaminho original: {2}`nVolume: {3}`nUsuário: {4}`nSID: {5}`nExcluído em: {6}`nTamanho: {7} bytes`nVersão do $I: {8}`nArquivo $I: {9}`nArquivo $R: {10}`nSituação: {11}"],
        ; move dialog
        "moveTitle", ["Move to another bin", "Mover para outra lixeira"],
        "moveVolume", ["Target volume:", "Volume de destino:"],
        "moveUser", ["Target user (account or SID):", "Usuário de destino (conta ou SID):"],
        "moveSameVolume", ["(same volume as each item)", "(mesmo volume de cada item)"],
        "moveSameUser", ["(same user as each item)", "(mesmo usuário de cada item)"],
        "moveCurrent", ["current user", "usuário atual"],
        "moveRewrite", ["Change the original location to the target drive (same path)", "Mudar o local original para a unidade de destino (mesmo caminho)"],
        "btnOk", ["OK", "OK"],
        "btnCancel", ["Cancel", "Cancelar"],
        "unknownAccount", ["(unknown: other PC?)", "(desconhecido: outro PC?)"]
    )

    ; Returns the text of psKey in the current language with {1}, {2}... filled in.
    static fsText(psKey, paParams*) {
        sText := CLang.oText[psKey][CLang.sLang = "pt" ? 2 : 1]
        for iIndex, xParam in paParams
            sText := StrReplace(sText, "{" iIndex "}", xParam)
        return sText
    }

    ; Formats an integer with thousands separators ("." in Portuguese, "," in English).
    static fsNumber(piValue) {
        sDigits := String(Abs(piValue)), sOut := ""
        while StrLen(sDigits) > 3 {
            sOut := (CLang.sLang = "pt" ? "." : ",") SubStr(sDigits, -3) sOut
            sDigits := SubStr(sDigits, 1, StrLen(sDigits) - 3)
        }
        return (piValue < 0 ? "-" : "") sDigits sOut
    }
}

; ===========================================================================
;  CText — names for display, NFC, safe path parts, sizes, dates
; ===========================================================================
class CText {
    static sForbidden := '<>:"/\|?*'
    static oLookalike := Map('<', '＜', '>', '＞', ':', '：', '"', '＂', '/', '⧸', '\', '⧹', '|', '｜', '?', '？', '*', '＊')
    static oReserved := ""

    ; True when the text may hold a control character or a surrogate (fast pre-check).
    static flMayHaveOdd(psText) {
        loop parse psText {
            iCode := Ord(A_LoopField)
            if iCode < 0x20 || (iCode >= 0xD800 && iCode <= 0xDFFF)
                return true
        }
        return false
    }

    ; Text for the window: control characters as ␀–␟, lone surrogates as U+FFFD
    ; (valid surrogate pairs are kept).
    static fsDisplay(psText) {
        if !CText.flMayHaveOdd(psText)
            return psText
        sOut := "", iPos := 1, iLen := StrLen(psText)
        while iPos <= iLen {
            iCode := NumGet(StrPtr(psText), (iPos - 1) * 2, "UShort")
            if iCode >= 0xD800 && iCode <= 0xDBFF && iPos < iLen {
                iNext := NumGet(StrPtr(psText), iPos * 2, "UShort")
                if iNext >= 0xDC00 && iNext <= 0xDFFF {
                    sOut .= SubStr(psText, iPos, 2), iPos += 2
                    continue
                }
            }
            if iCode < 0x20
                sOut .= Chr(0x2400 + iCode)
            else if iCode >= 0xD800 && iCode <= 0xDFFF
                sOut .= Chr(0xFFFD)
            else
                sOut .= SubStr(psText, iPos, 1)
            iPos += 1
        }
        return sOut
    }

    ; Text for logs: control characters and lone surrogates as [U+XXXX].
    static fsEscape(psText) {
        if !CText.flMayHaveOdd(psText)
            return psText
        sOut := "", iPos := 1, iLen := StrLen(psText)
        while iPos <= iLen {
            iCode := NumGet(StrPtr(psText), (iPos - 1) * 2, "UShort")
            if iCode >= 0xD800 && iCode <= 0xDBFF && iPos < iLen {
                iNext := NumGet(StrPtr(psText), iPos * 2, "UShort")
                if iNext >= 0xDC00 && iNext <= 0xDFFF {
                    sOut .= SubStr(psText, iPos, 2), iPos += 2
                    continue
                }
            }
            if iCode < 0x20 || (iCode >= 0xD800 && iCode <= 0xDFFF)
                sOut .= Format("[U+{:04X}]", iCode)
            else
                sOut .= SubStr(psText, iPos, 1)
            iPos += 1
        }
        return sOut
    }

    ; Unicode normalization form C (composed). Returns psText unchanged when
    ; Windows cannot normalize it (e.g. invalid UTF-16).
    static fsNfc(psText) {
        if psText = ""
            return psText
        iSize := DllCall("Normaliz\NormalizeString", "Int", 1, "WStr", psText, "Int", -1, "Ptr", 0, "Int", 0, "Int")
        loop 4 {
            if iSize <= 0
                return psText
            oBuf := Buffer(iSize * 2, 0)
            iResult := DllCall("Normaliz\NormalizeString", "Int", 1, "WStr", psText, "Int", -1, "Ptr", oBuf, "Int", iSize, "Int")
            if iResult > 0
                return StrGet(oBuf, "UTF-16")
            if A_LastError != 122   ; ERROR_INSUFFICIENT_BUFFER
                return psText
            iSize := -iResult + 16  ; a negative result is the estimated size
        }
        return psText
    }

    ; Folded form for searching: lower case, composed accents.
    static fsFold(psText) => CText.fsNfc(StrLower(psText))

    ; True when psName has a character Windows forbids in names (or a control character).
    static flHasForbidden(psName) {
        loop parse psName {
            if Ord(A_LoopField) < 0x20 || (A_LoopField != "\" && InStr(CText.sForbidden, A_LoopField, true))
                return true
        }
        return false
    }

    static flIsReservedBase(psBase) {
        if StrLen(psBase) < 3 || StrLen(psBase) > 7
            return false
        if !IsObject(CText.oReserved) {
            oSet := Map()
            for sBase in ["CON", "PRN", "AUX", "NUL", "CONIN$", "CONOUT$", "COM¹", "COM²", "COM³", "LPT¹", "LPT²", "LPT³"]
                oSet[sBase] := true
            loop 10
                oSet["COM" (A_Index - 1)] := true, oSet["LPT" (A_Index - 1)] := true
            CText.oReserved := oSet
        }
        return CText.oReserved.Has(StrUpper(psBase))
    }

    ; One part of a path made usable on Windows: forbidden and control
    ; characters -> look-alikes / "_", lone surrogates -> "_", no dot or space
    ; at the end, reserved names get "_". NFD accents are kept.
    static fsSafePart(psName) {
        sOut := "", iPos := 1, iLen := StrLen(psName)
        while iPos <= iLen {
            iCode := NumGet(StrPtr(psName), (iPos - 1) * 2, "UShort")
            if iCode >= 0xD800 && iCode <= 0xDBFF && iPos < iLen {
                iNext := NumGet(StrPtr(psName), iPos * 2, "UShort")
                if iNext >= 0xDC00 && iNext <= 0xDFFF {
                    sOut .= SubStr(psName, iPos, 2), iPos += 2
                    continue
                }
            }
            sChar := SubStr(psName, iPos, 1)
            if iCode < 0x20 || (iCode >= 0xD800 && iCode <= 0xDFFF)
                sOut .= "_"
            else if CText.oLookalike.Has(sChar)
                sOut .= CText.oLookalike[sChar]
            else
                sOut .= sChar
            iPos += 1
        }
        sOut := RTrim(sOut, ". ")
        if sOut = ""
            return "_"
        iDot := InStr(sOut, ".")
        sBase := RTrim(iDot ? SubStr(sOut, 1, iDot - 1) : sOut, " ")
        if CText.flIsReservedBase(sBase)
            sOut := sBase "_" SubStr(sOut, StrLen(sBase) + 1)
        return sOut
    }

    ; "name.ext" -> "name (2).ext"; folders and names without extension get the number at the end.
    static fsWithSuffix(psName, plDir, piNumber) {
        iDot := plDir ? 0 : InStr(psName, ".", true, -1)
        if iDot > 1
            return SubStr(psName, 1, iDot - 1) " (" piNumber ")" SubStr(psName, iDot)
        return psName " (" piNumber ")"
    }

    ; 1536 -> "1.5 KB" (binary units; "," as decimal separator in Portuguese).
    static fsBytes(piBytes) {
        if piBytes < 0
            return "?"
        aUnits := ["B", "KB", "MB", "GB", "TB", "PB"]
        fValue := piBytes, iUnit := 1
        while fValue >= 1024 && iUnit < aUnits.Length
            fValue /= 1024, iUnit += 1
        sText := iUnit = 1 ? String(piBytes) : Format(fValue >= 100 ? "{:.0f}" : "{:.1f}", fValue)
        if CLang.sLang = "pt"
            sText := StrReplace(sText, ".", ",")
        return sText " " aUnits[iUnit]
    }

    ; FILETIME (UTC) -> "yyyy-MM-dd HH:mm:ss" local time ("" for 0).
    static fsFileTime(piTime) {
        if !piTime
            return ""
        oFt := Buffer(8, 0), oSt := Buffer(16, 0), oLocal := Buffer(16, 0)
        NumPut("Int64", piTime, oFt)
        if !DllCall("FileTimeToSystemTime", "Ptr", oFt, "Ptr", oSt)
            return ""
        if !DllCall("SystemTimeToTzSpecificLocalTime", "Ptr", 0, "Ptr", oSt, "Ptr", oLocal)
            oLocal := oSt
        return Format("{:04}-{:02}-{:02} {:02}:{:02}:{:02}", NumGet(oLocal, 0, "UShort"), NumGet(oLocal, 2, "UShort"),
            NumGet(oLocal, 6, "UShort"), NumGet(oLocal, 8, "UShort"), NumGet(oLocal, 10, "UShort"), NumGet(oLocal, 12, "UShort"))
    }

    ; Quotes one command line argument.
    static fsQuote(psArg) => '"' StrReplace(psArg, '"', '\"') '"'
}

; ===========================================================================
;  CPrivilege — backup/restore privileges (administrator)
; ===========================================================================
class CPrivilege {
    static lEnabled := false

    ; Enables the privileges that let an administrator read and write any
    ; file regardless of its permissions (with FILE_FLAG_BACKUP_SEMANTICS) and
    ; set any owner.
    static fEnable() {
        if !A_IsAdmin
            return
        hToken := 0
        if !DllCall("advapi32\OpenProcessToken", "Ptr", DllCall("GetCurrentProcess", "Ptr"), "UInt", 0x28, "Ptr*", &hToken)
            return   ; TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY
        for sName in ["SeBackupPrivilege", "SeRestorePrivilege", "SeTakeOwnershipPrivilege", "SeSecurityPrivilege"] {
            oLuid := Buffer(8, 0)
            if !DllCall("advapi32\LookupPrivilegeValueW", "Ptr", 0, "WStr", sName, "Ptr", oLuid)
                continue
            oPriv := Buffer(16, 0)                     ; TOKEN_PRIVILEGES with one entry
            NumPut("UInt", 1, oPriv, 0)
            NumPut("Int64", NumGet(oLuid, 0, "Int64"), oPriv, 4)
            NumPut("UInt", 2, oPriv, 12)               ; SE_PRIVILEGE_ENABLED
            if DllCall("advapi32\AdjustTokenPrivileges", "Ptr", hToken, "Int", 0, "Ptr", oPriv, "UInt", 0, "Ptr", 0, "Ptr", 0)
                && A_LastError = 0 && sName = "SeBackupPrivilege"
                CPrivilege.lEnabled := true
        }
        DllCall("CloseHandle", "Ptr", hToken)
    }
}

; ===========================================================================
;  CFileApi — long paths, listing, reading/writing, move/copy/delete
; ===========================================================================
class CFileApi {
    static iGenericRead := 0x80000000, iGenericWrite := 0x40000000, iDelete := 0x10000, iSynchronize := 0x100000
    static iReadControl := 0x20000, iListDirectory := 0x0001, iReadAttributes := 0x0080, iWriteAttributes := 0x0100
    static iBackupSemantics := 0x02000000, iOpenReparsePoint := 0x00200000, iSequentialScan := 0x08000000
    static lCancel := false, pfProgress := "", iCopyBase := 0, iLastProgress := 0, pProgress := 0

    ; "C:\a" -> "\\?\C:\a", "\\srv\share\a" -> "\\?\UNC\srv\share\a"; "\\?\..." unchanged.
    static fsLongPath(psPath) {
        if SubStr(psPath, 1, 4) = "\\?\"
            return psPath
        if SubStr(psPath, 1, 2) = "\\"
            return "\\?\UNC\" SubStr(psPath, 3)
        return "\\?\" psPath
    }

    ; NT form for NtSetInformationFile: "\??\C:\a", "\??\Volume{…}\a", "\??\UNC\srv\share\a".
    static fsNtPath(psPath) => "\??\" SubStr(CFileApi.fsLongPath(psPath), 5)

    static fsJoin(psDir, psName) => (SubStr(psDir, -1) = "\" ? psDir psName : psDir "\" psName)

    ; Parent folder of a path ("" for a root).
    static fsParent(psPath) {
        sPath := RTrim(psPath, "\")
        iPos := InStr(sPath, "\", true, -1)
        if !iPos
            return ""
        sParent := SubStr(sPath, 1, iPos - 1)
        if StrLen(sParent) = 2 && SubStr(sParent, 2, 1) = ":"
            sParent .= "\"
        else if SubStr(sParent, 1, 4) = "\\?\" && !InStr(SubStr(sParent, 5), "\")
            sParent .= "\"    ; "\\?\C:" / "\\?\Volume{…}" -> root with its backslash
        if sParent = "\\?" || sParent = "\\" || sParent = "\"
            return ""
        return sParent
    }

    ; Last part of a path.
    static fsLeaf(psPath) {
        sPath := RTrim(psPath, "\")
        iPos := InStr(sPath, "\", true, -1)
        return iPos ? SubStr(sPath, iPos + 1) : sPath
    }

    ; Full, clean form of a folder typed by the user (it does not need to exist).
    static fsFullPath(psPath) {
        sPath := Trim(psPath, " `t`"")
        if sPath = ""
            return ""
        oBuf := Buffer(65536 * 2, 0)
        if DllCall("GetFullPathNameW", "WStr", sPath, "UInt", 65536, "Ptr", oBuf, "Ptr", 0, "UInt")
            sPath := StrGet(oBuf, "UTF-16")
        if StrLen(sPath) > 3 && SubStr(sPath, -1) = "\"
            sPath := RTrim(sPath, "\")
        if StrLen(sPath) = 2 && SubStr(sPath, 2, 1) = ":"
            sPath .= "\"
        return sPath
    }

    ; File attributes, or -1 when the item does not exist / cannot be reached.
    static fiAttributes(psPath) {
        iAttr := DllCall("GetFileAttributesW", "WStr", CFileApi.fsLongPath(psPath), "UInt")
        return iAttr = 0xFFFFFFFF ? -1 : iAttr
    }

    static flExists(psPath) => CFileApi.fiAttributes(psPath) != -1
    static flIsDir(psPath) {
        iAttr := CFileApi.fiAttributes(psPath)
        return iAttr != -1 && (iAttr & 0x10)
    }

    ; Opens a file or folder. Returns the handle, or 0 (A_LastError is kept).
    static fhOpen(psPath, piAccess, piDisposition := 3, piFlags := 0x02200000, piShare := 7) {
        hFile := DllCall("CreateFileW", "WStr", CFileApi.fsLongPath(psPath), "UInt", piAccess, "UInt", piShare,
            "Ptr", 0, "UInt", piDisposition, "UInt", piFlags, "Ptr", 0, "Ptr")
        return hFile = -1 ? 0 : hFile
    }

    ; Lists one folder (backup semantics: an administrator reads any folder).
    ; Returns {aEntries, iErr}; each entry is {sName, iAttr, iSize}.
    static foListDir(psPath) {
        hDir := CFileApi.fhOpen(psPath, CFileApi.iListDirectory | CFileApi.iSynchronize, 3, CFileApi.iBackupSemantics)
        if !hDir {
            iErr := A_LastError
            oResult := CFileApi.foListByFind(psPath)
            return oResult.iErr ? {aEntries: [], iErr: iErr} : oResult
        }
        oResult := CFileApi.foListByHandle(hDir)
        DllCall("CloseHandle", "Ptr", hDir)
        if oResult.iErr = 1 || oResult.iErr = 50 || oResult.iErr = 87 || oResult.iErr = 124
            return CFileApi.foListByFind(psPath)   ; file system without this listing
        return oResult
    }

    ; Listing through GetFileInformationByHandleEx (FILE_ID_BOTH_DIR_INFO).
    static foListByHandle(phDir) {
        aEntries := []
        oBuf := Buffer(65536)
        loop {
            if !DllCall("GetFileInformationByHandleEx", "Ptr", phDir, "Int", 10, "Ptr", oBuf, "UInt", oBuf.Size) {
                iErr := A_LastError
                if iErr = 18    ; ERROR_NO_MORE_FILES
                    break
                return {aEntries: aEntries, iErr: iErr}
            }
            iOffset := 0
            loop {
                iNext := NumGet(oBuf, iOffset, "UInt")
                iSize := NumGet(oBuf, iOffset + 40, "Int64")
                iAttr := NumGet(oBuf, iOffset + 56, "UInt")
                iNameBytes := NumGet(oBuf, iOffset + 60, "UInt")
                sName := StrGet(oBuf.Ptr + iOffset + 104, iNameBytes // 2, "UTF-16")
                if sName !== "." && sName !== ".."
                    aEntries.Push({sName: sName, iAttr: iAttr, iSize: iSize})
                if !iNext
                    break
                iOffset += iNext
            }
        }
        return {aEntries: aEntries, iErr: 0}
    }

    ; Listing through FindFirstFileExW.
    static foListByFind(psPath) {
        aEntries := []
        oData := Buffer(592, 0)    ; WIN32_FIND_DATAW
        hFind := DllCall("FindFirstFileExW", "WStr", CFileApi.fsJoin(CFileApi.fsLongPath(psPath), "*"), "Int", 1,
            "Ptr", oData, "Int", 0, "Ptr", 0, "UInt", 2, "Ptr")
        if hFind = -1 {
            iErr := A_LastError
            return {aEntries: aEntries, iErr: iErr = 2 || iErr = 18 ? 0 : iErr}
        }
        loop {
            sName := StrGet(oData.Ptr + 44, 260, "UTF-16")
            if sName !== "." && sName !== ".."
                aEntries.Push({sName: sName, iAttr: NumGet(oData, 0, "UInt"),
                    iSize: (NumGet(oData, 28, "UInt") << 32) | NumGet(oData, 32, "UInt")})
            if !DllCall("FindNextFileW", "Ptr", hFind, "Ptr", oData)
                break
        }
        DllCall("FindClose", "Ptr", hFind)
        return {aEntries: aEntries, iErr: 0}
    }

    ; Reads a whole (small) file. Returns {oBuf, iSize, iErr}.
    static foReadFile(psPath, piMax := 1048576) {
        hFile := CFileApi.fhOpen(psPath, CFileApi.iGenericRead, 3, CFileApi.iBackupSemantics)
        if !hFile
            return {oBuf: "", iSize: 0, iErr: A_LastError}
        iSize := 0
        DllCall("GetFileSizeEx", "Ptr", hFile, "Int64*", &iSize)
        iSize := Min(iSize, piMax)
        oBuf := Buffer(Max(iSize, 1), 0), iRead := 0
        lOk := DllCall("ReadFile", "Ptr", hFile, "Ptr", oBuf, "UInt", iSize, "UInt*", &iRead, "Ptr", 0)
        iErr := lOk ? 0 : A_LastError
        DllCall("CloseHandle", "Ptr", hFile)
        return {oBuf: oBuf, iSize: iRead, iErr: iErr}
    }

    ; Writes a new file (fails when it exists). Returns 0 or the error code.
    static fiWriteNewFile(psPath, poBuf, piSize) {
        hFile := CFileApi.fhOpen(psPath, CFileApi.iGenericWrite, 1, 0x80 | CFileApi.iBackupSemantics, 0)   ; CREATE_NEW
        if !hFile
            return A_LastError
        iWritten := 0
        lOk := DllCall("WriteFile", "Ptr", hFile, "Ptr", poBuf, "UInt", piSize, "UInt*", &iWritten, "Ptr", 0)
        iErr := lOk && iWritten = piSize ? 0 : (A_LastError ? A_LastError : 29)
        DllCall("CloseHandle", "Ptr", hFile)
        if iErr
            CFileApi.fiDeleteTree(psPath)
        return iErr
    }

    ; Creates a folder and the missing folders above it. Returns 0 or the error code.
    static fiCreateDirs(psPath) {
        if CFileApi.flIsDir(psPath)
            return 0
        sParent := CFileApi.fsParent(psPath)
        if sParent != "" && sParent != psPath && !CFileApi.flIsDir(sParent) {
            iErr := CFileApi.fiCreateDirs(sParent)
            if iErr
                return iErr
        }
        if DllCall("CreateDirectoryW", "WStr", CFileApi.fsLongPath(psPath), "Ptr", 0)
            return 0
        iErr := A_LastError
        return iErr = 183 && CFileApi.flIsDir(psPath) ? 0 : iErr
    }

    ; First free name: psPath, else "name (2).ext", "name (3).ext"...
    static fsFreeName(psPath, plDir) {
        if !CFileApi.flExists(psPath)
            return psPath
        sDir := CFileApi.fsParent(psPath), sName := CFileApi.fsLeaf(psPath)
        loop 9999 {
            sTry := CFileApi.fsJoin(sDir, CText.fsWithSuffix(sName, plDir, A_Index + 1))
            if !CFileApi.flExists(sTry)
                return sTry
        }
        return psPath
    }

    ; Moves (renames) an item to another path on the SAME volume, opening it
    ; with backup semantics so an administrator can move items whose
    ; permissions deny access. Never replaces. Returns 0 or the error code
    ; (17 = another volume).
    static fiMoveSameVolume(psFrom, psTo) {
        hFile := CFileApi.fhOpen(psFrom, CFileApi.iDelete | CFileApi.iSynchronize, 3,
            CFileApi.iBackupSemantics | CFileApi.iOpenReparsePoint)
        if hFile {
            ; FILE_RENAME_INFORMATION: ReplaceIfExists = FALSE, RootDirectory =
            ; NULL, FileNameLength, FileName = full NT path of the target.
            sTarget := CFileApi.fsNtPath(psTo)
            iNameOffset := A_PtrSize = 8 ? 20 : 12
            iBytes := StrLen(sTarget) * 2
            oInfo := Buffer(Max(iNameOffset + iBytes + 2, A_PtrSize * 3 + 8), 0)
            NumPut("Ptr", 0, oInfo, A_PtrSize)
            NumPut("UInt", iBytes, oInfo, A_PtrSize * 2)
            StrPut(sTarget, oInfo.Ptr + iNameOffset, StrLen(sTarget) + 1, "UTF-16")
            oStatus := Buffer(A_PtrSize * 2, 0)    ; IO_STATUS_BLOCK
            iStatus := DllCall("ntdll\NtSetInformationFile", "Ptr", hFile, "Ptr", oStatus, "Ptr", oInfo,
                "UInt", oInfo.Size, "Int", 10, "Int")   ; FileRenameInformation
            DllCall("CloseHandle", "Ptr", hFile)
            if iStatus = 0
                return 0
            iErr := DllCall("ntdll\RtlNtStatusToDosError", "Int", iStatus, "UInt")
            if iErr = 17 || iErr = 183 || iErr = 80
                return iErr
        }
        ; Plain rename (no copy across volumes).
        if DllCall("MoveFileExW", "WStr", CFileApi.fsLongPath(psFrom), "WStr", CFileApi.fsLongPath(psTo), "UInt", 0)
            return 0
        return A_LastError
    }

    ; Copies a file or a folder tree to psTo (which must not exist). Times and
    ; attributes are kept; links are not followed (file links are copied as
    ; links, folder links are skipped and reported in paSkipped).
    ; Returns 0 or the error code (1235 = canceled).
    static fiCopyTree(psFrom, psTo, paSkipped) {
        iAttr := CFileApi.fiAttributes(psFrom)
        if iAttr = -1
            return A_LastError ? A_LastError : 2
        if !(iAttr & 0x10)
            return CFileApi.fiCopyFile(psFrom, psTo)
        if iAttr & 0x400 {   ; folder link / junction: not followed
            paSkipped.Push(psFrom)
            return 0
        }
        if !DllCall("CreateDirectoryW", "WStr", CFileApi.fsLongPath(psTo), "Ptr", 0)
            return A_LastError
        oList := CFileApi.foListDir(psFrom)
        if oList.iErr
            return oList.iErr
        for oEntry in oList.aEntries {
            if CFileApi.lCancel
                return 1235
            iErr := CFileApi.fiCopyTree(CFileApi.fsJoin(psFrom, oEntry.sName), CFileApi.fsJoin(psTo, oEntry.sName), paSkipped)
            if iErr
                return iErr
        }
        CFileApi.fCopyTimes(psFrom, psTo)
        DllCall("SetFileAttributesW", "WStr", CFileApi.fsLongPath(psTo), "UInt", (iAttr & 0x27) | 0x10)
        return 0
    }

    ; Copies one file: CopyFileEx (keeps streams), or a read with backup
    ; semantics when the permissions of the source deny access.
    static fiCopyFile(psFrom, psTo) {
        if !CFileApi.pProgress
            CFileApi.pProgress := CallbackCreate(ObjBindMethod(CFileApi, "fiOnCopyProgress"), "F", A_PtrSize = 8 ? 9 : 13)
        CFileApi.iLastProgress := 0
        ; COPY_FILE_FAIL_IF_EXISTS | COPY_FILE_COPY_SYMLINK
        if DllCall("CopyFileExW", "WStr", CFileApi.fsLongPath(psFrom), "WStr", CFileApi.fsLongPath(psTo),
            "Ptr", CFileApi.pProgress, "Ptr", 0, "Ptr", 0, "UInt", 0x801) {
            CFileApi.iCopyBase += CFileApi.fiFileSize(psTo)
            return 0
        }
        iErr := A_LastError
        if iErr = 1235 || CFileApi.lCancel {
            CFileApi.fiDeleteTree(psTo)
            return 1235
        }
        if iErr != 5 && iErr != 1314
            return iErr
        CFileApi.fiDeleteTree(psTo)   ; a partial copy may be there
        return CFileApi.fiCopyByBackup(psFrom, psTo)
    }

    static fiFileSize(psPath) {
        hFile := CFileApi.fhOpen(psPath, CFileApi.iReadAttributes, 3, CFileApi.iBackupSemantics)
        if !hFile
            return 0
        iSize := 0
        DllCall("GetFileSizeEx", "Ptr", hFile, "Int64*", &iSize)
        DllCall("CloseHandle", "Ptr", hFile)
        return iSize
    }

    ; CopyFileEx progress routine: updates the status bar, Stop cancels.
    static fiOnCopyProgress(p1, p2, p3, p4, p5, p6, p7, p8, p9, p10 := 0, p11 := 0, p12 := 0, p13 := 0) {
        iDone := A_PtrSize = 8 ? p2 : (p3 & 0xFFFFFFFF) | (p4 << 32)
        if A_TickCount - CFileApi.iLastProgress > 250 {
            CFileApi.iLastProgress := A_TickCount
            if IsObject(CFileApi.pfProgress)
                CFileApi.pfProgress.Call(CFileApi.iCopyBase + iDone)
            Sleep(-1)
        }
        return CFileApi.lCancel ? 1 : 0   ; PROGRESS_CANCEL / PROGRESS_CONTINUE
    }

    ; Copy by reading with backup semantics (main data stream only).
    static fiCopyByBackup(psFrom, psTo) {
        hFrom := CFileApi.fhOpen(psFrom, CFileApi.iGenericRead, 3, CFileApi.iBackupSemantics | CFileApi.iSequentialScan)
        if !hFrom
            return A_LastError
        hTo := CFileApi.fhOpen(psTo, CFileApi.iGenericWrite, 1, 0x80 | CFileApi.iBackupSemantics, 0)
        if !hTo {
            iErr := A_LastError
            DllCall("CloseHandle", "Ptr", hFrom)
            return iErr
        }
        oBuf := Buffer(4 * 1048576), iErr := 0, iDone := 0
        loop {
            iRead := 0
            if !DllCall("ReadFile", "Ptr", hFrom, "Ptr", oBuf, "UInt", oBuf.Size, "UInt*", &iRead, "Ptr", 0) {
                iErr := A_LastError
                break
            }
            if !iRead
                break
            iWritten := 0
            if !DllCall("WriteFile", "Ptr", hTo, "Ptr", oBuf, "UInt", iRead, "UInt*", &iWritten, "Ptr", 0) || iWritten != iRead {
                iErr := A_LastError ? A_LastError : 29
                break
            }
            iDone += iRead
            if A_TickCount - CFileApi.iLastProgress > 250 {
                CFileApi.iLastProgress := A_TickCount
                if IsObject(CFileApi.pfProgress)
                    CFileApi.pfProgress.Call(CFileApi.iCopyBase + iDone)
                Sleep(-1)
            }
            if CFileApi.lCancel {
                iErr := 1235
                break
            }
        }
        if !iErr {
            oTimes := Buffer(24, 0)
            if DllCall("GetFileTime", "Ptr", hFrom, "Ptr", oTimes.Ptr, "Ptr", oTimes.Ptr + 8, "Ptr", oTimes.Ptr + 16)
                DllCall("SetFileTime", "Ptr", hTo, "Ptr", oTimes.Ptr, "Ptr", oTimes.Ptr + 8, "Ptr", oTimes.Ptr + 16)
        }
        DllCall("CloseHandle", "Ptr", hTo)
        DllCall("CloseHandle", "Ptr", hFrom)
        if iErr {
            CFileApi.fiDeleteTree(psTo)
            return iErr
        }
        CFileApi.iCopyBase += iDone
        iAttr := CFileApi.fiAttributes(psFrom)
        if iAttr != -1
            DllCall("SetFileAttributesW", "WStr", CFileApi.fsLongPath(psTo), "UInt", iAttr & 0x27)
        return 0
    }

    ; Copies the creation/access/write times of one item to another (folders too).
    static fCopyTimes(psFrom, psTo) {
        hFrom := CFileApi.fhOpen(psFrom, CFileApi.iReadAttributes, 3, CFileApi.iBackupSemantics)
        if !hFrom
            return
        hTo := CFileApi.fhOpen(psTo, CFileApi.iWriteAttributes, 3, CFileApi.iBackupSemantics)
        if hTo {
            oTimes := Buffer(24, 0)
            if DllCall("GetFileTime", "Ptr", hFrom, "Ptr", oTimes.Ptr, "Ptr", oTimes.Ptr + 8, "Ptr", oTimes.Ptr + 16)
                DllCall("SetFileTime", "Ptr", hTo, "Ptr", oTimes.Ptr, "Ptr", oTimes.Ptr + 8, "Ptr", oTimes.Ptr + 16)
            DllCall("CloseHandle", "Ptr", hTo)
        }
        DllCall("CloseHandle", "Ptr", hFrom)
    }

    ; Deletes a file or a folder tree (links are removed, not followed).
    ; Returns 0 (also when it does not exist) or the error code.
    static fiDeleteTree(psPath) {
        iAttr := CFileApi.fiAttributes(psPath)
        if iAttr = -1
            return A_LastError = 2 || A_LastError = 3 ? 0 : A_LastError
        if (iAttr & 0x10) && !(iAttr & 0x400) {
            oList := CFileApi.foListDir(psPath)
            for oEntry in oList.aEntries {
                iErr := CFileApi.fiDeleteTree(CFileApi.fsJoin(psPath, oEntry.sName))
                if iErr
                    return iErr
            }
        }
        if iAttr & 0x7 {   ; read-only / hidden / system
            iNew := iAttr & ~0x17 & 0xFFFF
            DllCall("SetFileAttributesW", "WStr", CFileApi.fsLongPath(psPath), "UInt", iNew ? iNew : 0x80)
        }
        if iAttr & 0x10
            lOk := DllCall("RemoveDirectoryW", "WStr", CFileApi.fsLongPath(psPath))
        else
            lOk := DllCall("DeleteFileW", "WStr", CFileApi.fsLongPath(psPath))
        if lOk
            return 0
        ; Permissions deny it: delete through a handle opened with backup semantics.
        hFile := CFileApi.fhOpen(psPath, CFileApi.iDelete | CFileApi.iSynchronize, 3,
            CFileApi.iBackupSemantics | CFileApi.iOpenReparsePoint)
        if !hFile
            return A_LastError
        oInfo := Buffer(4, 0)
        NumPut("UChar", 1, oInfo, 0)   ; FILE_DISPOSITION_INFO.DeleteFile = TRUE
        lOk := DllCall("SetFileInformationByHandle", "Ptr", hFile, "Int", 4, "Ptr", oInfo, "UInt", 4)
        iErr := lOk ? 0 : A_LastError
        DllCall("CloseHandle", "Ptr", hFile)
        return iErr
    }

    ; Text of a Windows error code.
    static fsErrorText(piErr) {
        if piErr = 1235
            return CLang.fsText("errCanceled")
        try
            return Trim(OSError(piErr).Message, " `r`n")
        catch
            return "error " piErr
    }
}

; ===========================================================================
;  CSid — SID <-> account names, current user, local profiles
; ===========================================================================
class CSid {
    static oNames := Map(), oCanon := Map(), sCurrent := ""

    ; SID of the user running the script.
    static fsCurrent() {
        if CSid.sCurrent != ""
            return CSid.sCurrent
        hToken := 0
        if DllCall("advapi32\OpenProcessToken", "Ptr", DllCall("GetCurrentProcess", "Ptr"), "UInt", 8, "Ptr*", &hToken) {
            oBuf := Buffer(512, 0), iLen := 0
            if DllCall("advapi32\GetTokenInformation", "Ptr", hToken, "Int", 1, "Ptr", oBuf, "UInt", 512, "UInt*", &iLen)
                CSid.sCurrent := CSid.fsFromPtr(NumGet(oBuf, 0, "Ptr"))
            DllCall("CloseHandle", "Ptr", hToken)
        }
        return CSid.sCurrent
    }

    ; String form of a binary SID.
    static fsFromPtr(ppSid) {
        pText := 0
        if !ppSid || !DllCall("advapi32\ConvertSidToStringSidW", "Ptr", ppSid, "Ptr*", &pText)
            return ""
        sText := StrGet(pText, "UTF-16")
        DllCall("LocalFree", "Ptr", pText)
        return sText
    }

    ; True when psSid is a valid SID string (S-1-…).
    static flValid(psSid) {
        if SubStr(psSid, 1, 4) != "S-1-"
            return false
        pSid := 0
        if !DllCall("advapi32\ConvertStringSidToSidW", "WStr", psSid, "Ptr*", &pSid)
            return false
        DllCall("LocalFree", "Ptr", pSid)
        return true
    }

    ; "S-1-…" form of a SID or of an SDDL alias ("BA", "SY", "LA"…).
    static fsCanon(psSid) {
        if SubStr(psSid, 1, 2) = "S-"
            return StrUpper(psSid)
        if CSid.oCanon.Has(psSid)
            return CSid.oCanon[psSid]
        pSid := 0, sText := psSid
        if DllCall("advapi32\ConvertStringSidToSidW", "WStr", psSid, "Ptr*", &pSid) {
            sText := StrUpper(CSid.fsFromPtr(pSid))
            DllCall("LocalFree", "Ptr", pSid)
        }
        CSid.oCanon[psSid] := sText
        return sText
    }

    ; "DOMAIN\user" of a SID; for an unknown SID, the profile folder name of
    ; this PC when there is one, else "".
    static fsAccount(psSid) {
        if CSid.oNames.Has(psSid)
            return CSid.oNames[psSid]
        sName := "", pSid := 0
        if DllCall("advapi32\ConvertStringSidToSidW", "WStr", psSid, "Ptr*", &pSid) {
            oName := Buffer(1024, 0), oDomain := Buffer(1024, 0), iName := 512, iDomain := 512, iUse := 0
            if DllCall("advapi32\LookupAccountSidW", "Ptr", 0, "Ptr", pSid, "Ptr", oName, "UInt*", &iName,
                "Ptr", oDomain, "UInt*", &iDomain, "Int*", &iUse) {
                sDomain := StrGet(oDomain, "UTF-16"), sUser := StrGet(oName, "UTF-16")
                sName := sDomain != "" ? sDomain "\" sUser : sUser
            }
            DllCall("LocalFree", "Ptr", pSid)
        }
        if sName = "" {
            try {
                sProfile := RegRead("HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\" psSid, "ProfileImagePath")
                if sProfile != ""
                    sName := "(" CFileApi.fsLeaf(sProfile) ")"
            }
        }
        CSid.oNames[psSid] := sName
        return sName
    }

    ; Account name, or "(unknown: other PC?)".
    static fsDisplay(psSid) {
        sName := CSid.fsAccount(psSid)
        return sName != "" ? sName : CLang.fsText("unknownAccount")
    }

    ; SIDs of the user profiles of this PC (S-1-5-21-… and Azure AD S-1-12-1-…).
    static faProfiles() {
        aSids := []
        try {
            loop reg "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList", "K" {
                if SubStr(A_LoopRegName, 1, 9) = "S-1-5-21-" || SubStr(A_LoopRegName, 1, 9) = "S-1-12-1-"
                    aSids.Push(A_LoopRegName)
            }
        }
        return aSids
    }

    ; SID of an account name ("user", "PC\user", "DOMAIN\user"), "" when unknown.
    static fsFromAccount(psName) {
        oSid := Buffer(256, 0), iSid := 256, oDomain := Buffer(1024, 0), iDomain := 512, iUse := 0
        if !DllCall("advapi32\LookupAccountNameW", "Ptr", 0, "WStr", psName, "Ptr", oSid, "UInt*", &iSid,
            "Ptr", oDomain, "UInt*", &iDomain, "Int*", &iUse)
            return ""
        return CSid.fsFromPtr(oSid.Ptr)
    }
}

; ===========================================================================
;  CSecurity — reading, checking and writing the bin permissions
; ===========================================================================
class CSecurity {
    ; What Windows writes (SDDL). Root: SYSTEM/Administrators full control,
    ; Everyone may list it and create a folder in it (this folder only).
    static sRootSddl := "O:SYD:P(A;;FA;;;SY)(A;OICIIO;GA;;;SY)(A;;FA;;;BA)(A;OICIIO;GA;;;BA)(A;;0x1201ad;;;WD)"
    static fsUserSddl(psSid, plOwner := true) => (plOwner ? "O:" psSid : "") "D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;FA;;;" psSid ")"

    ; Reads the owner and DACL of an item as SDDL. Returns {sSddl, iErr}.
    static foRead(psPath) {
        hFile := CFileApi.fhOpen(psPath, CFileApi.iReadControl, 3, CFileApi.iBackupSemantics)
        if !hFile
            return {sSddl: "", iErr: A_LastError}
        pOwner := 0, pDacl := 0, pSd := 0
        iErr := DllCall("advapi32\GetSecurityInfo", "Ptr", hFile, "Int", 1, "UInt", 0x5, "Ptr*", &pOwner, "Ptr", 0,
            "Ptr*", &pDacl, "Ptr", 0, "Ptr*", &pSd, "UInt")
        DllCall("CloseHandle", "Ptr", hFile)
        if iErr
            return {sSddl: "", iErr: iErr}
        pText := 0, sSddl := ""
        if DllCall("advapi32\ConvertSecurityDescriptorToStringSecurityDescriptorW", "Ptr", pSd, "UInt", 1, "UInt", 0x5,
            "Ptr*", &pText, "Ptr", 0) {
            sSddl := StrGet(pText, "UTF-16")
            DllCall("LocalFree", "Ptr", pText)
        }
        DllCall("LocalFree", "Ptr", pSd)
        return {sSddl: sSddl, iErr: 0}
    }

    ; Splits an SDDL (owner + DACL) into {sOwner, lProtected, aAces}; each ACE
    ; is {sType, sFlags, iRights, sSid}. Plain string functions (ASCII text).
    static foParse(psSddl) {
        oResult := {sOwner: "", lProtected: false, aAces: []}
        iDacl := InStr(psSddl, "D:", true)
        if SubStr(psSddl, 1, 2) == "O:"
            oResult.sOwner := CSid.fsCanon(SubStr(psSddl, 3, (iDacl ? iDacl : StrLen(psSddl) + 1) - 3))
        if !iDacl
            return oResult
        sDacl := SubStr(psSddl, iDacl + 2)
        iAce := InStr(sDacl, "(")
        oResult.lProtected := InStr(iAce ? SubStr(sDacl, 1, iAce - 1) : sDacl, "P", true) > 0
        if !iAce
            return oResult
        for sPart in StrSplit(SubStr(sDacl, iAce), ")") {
            sPart := LTrim(sPart, "(")
            if sPart = ""
                continue
            aFields := StrSplit(sPart, ";")
            if aFields.Length < 6
                continue
            oResult.aAces.Push({sType: aFields[1], sFlags: aFields[2], iRights: CSecurity.fiRights(aFields[3]),
                sSid: CSid.fsCanon(aFields[6])})
        }
        return oResult
    }

    ; Access mask of the rights field of an ACE ("0x1f01ff", "FA", "FRFX"…).
    static fiRights(psRights) {
        if SubStr(psRights, 1, 2) = "0x"
            try return Integer(psRights)
        static oCodes := Map("FA", 0x1F01FF, "GA", 0x1F01FF, "FR", 0x120089, "GR", 0x120089, "FW", 0x120116, "GW", 0x120116,
            "FX", 0x1200A0, "GX", 0x1200A0, "RC", 0x20000, "SD", 0x10000, "WD", 0x40000, "WO", 0x80000,
            "CC", 0x1, "DC", 0x2, "LC", 0x4, "SW", 0x8, "RP", 0x10, "WP", 0x20, "DT", 0x40, "LO", 0x80, "CR", 0x100)
        iMask := 0, iPos := 1
        while iPos < StrLen(psRights) {
            sCode := StrUpper(SubStr(psRights, iPos, 2))
            if oCodes.Has(sCode)
                iMask |= oCodes[sCode]
            iPos += 2
        }
        return iMask
    }

    ; Checks a bin folder against what Windows creates.
    ;   poFolder - {sPath, sSid ("" for the root), oVol}
    ; Sets poFolder.sOwner, sPerm (text) and lPermOk.
    static fCheck(poFolder) {
        poFolder.sOwner := "", poFolder.lPermOk := false
        if !poFolder.oVol.lAcl {
            poFolder.sPerm := CLang.fsText("permNoAcl"), poFolder.lPermOk := true
            return
        }
        oRead := CSecurity.foRead(poFolder.sPath)
        if oRead.iErr {
            poFolder.sPerm := oRead.iErr = 5 && !A_IsAdmin ? CLang.fsText("permNeedsAdmin")
                : CLang.fsText("permUnreadable", CFileApi.fsErrorText(oRead.iErr))
            return
        }
        oSd := CSecurity.foParse(oRead.sSddl)
        poFolder.sOwner := oSd.sOwner
        aProblems := []
        if poFolder.sSid = "" {
            ; root: SYSTEM and Administrators full control, Everyone list + create folder
            for sWho in ["S-1-5-18", "S-1-5-32-544"]
                if !CSecurity.flHasAllow(oSd, sWho, 0x1F01FF, false)
                    aProblems.Push(CLang.fsText("permNoFull", CSid.fsDisplay(sWho)))
            if !CSecurity.flHasAllow(oSd, "S-1-1-0", 0x25, false)
                aProblems.Push(CLang.fsText("permNoCreate"))
        } else {
            sSid := StrUpper(poFolder.sSid)
            if oSd.sOwner != sSid
                aProblems.Push(CLang.fsText("permOwner", oSd.sOwner = "" ? "?" : CSid.fsDisplay(oSd.sOwner) " " oSd.sOwner))
            for sWho in ["S-1-5-18", "S-1-5-32-544", sSid]
                if !CSecurity.flHasAllow(oSd, sWho, 0x1F01FF, true)
                    aProblems.Push(CLang.fsText("permNoFull", sWho = sSid ? CSid.fsDisplay(sWho) : CSid.fsAccount(sWho)))
            if !oSd.lProtected
                aProblems.Push(CLang.fsText("permNotProtected"))
        }
        for oAce in oSd.aAces
            if oAce.sType = "D" {
                aProblems.Push(CLang.fsText("permDeny"))
                break
            }
        if poFolder.sSid = "" {
            iAttr := CFileApi.fiAttributes(poFolder.sPath)
            if iAttr != -1 && (iAttr & 0x6) != 0x6
                aProblems.Push(CLang.fsText("permAttr"))
        }
        poFolder.lPermOk := aProblems.Length = 0
        sText := ""
        for sProblem in aProblems
            sText .= (sText = "" ? "" : "; ") sProblem
        poFolder.sPerm := sText = "" ? CLang.fsText("permOk") : sText
    }

    ; True when the DACL allows psSid at least piRights on the folder itself
    ; (plInherit: and on everything inside: object + container inherit).
    static flHasAllow(poSd, psSid, piRights, plInherit) {
        for oAce in poSd.aAces {
            if oAce.sType != "A" || oAce.sSid != psSid || InStr(oAce.sFlags, "IO", true)
                continue
            if (oAce.iRights & piRights) != piRights
                continue
            if plInherit && !(InStr(oAce.sFlags, "OI", true) && InStr(oAce.sFlags, "CI", true))
                continue
            return true
        }
        return false
    }

    ; Writes an SDDL (owner + protected DACL) to an item; plTree also resets
    ; everything inside to the same owner and inherited permissions only.
    ; Returns 0 or the error code.
    static fiApply(psPath, psSddl, plTree) {
        pSd := 0
        if !DllCall("advapi32\ConvertStringSecurityDescriptorToSecurityDescriptorW", "WStr", psSddl, "UInt", 1, "Ptr*", &pSd, "Ptr", 0)
            return A_LastError
        lPresent := 0, pDacl := 0, lDefault := 0, pOwner := 0
        DllCall("advapi32\GetSecurityDescriptorDacl", "Ptr", pSd, "Int*", &lPresent, "Ptr*", &pDacl, "Int*", &lDefault)
        DllCall("advapi32\GetSecurityDescriptorOwner", "Ptr", pSd, "Ptr*", &pOwner, "Int*", &lDefault)
        iInfo := 0x4 | 0x80000000 | (pOwner ? 0x1 : 0)   ; DACL | PROTECTED_DACL | OWNER
        sPath := StrLen(psPath) < 240 && SubStr(psPath, 1, 4) != "\\?\" ? psPath : CFileApi.fsLongPath(psPath)
        if plTree
            iErr := DllCall("advapi32\TreeResetNamedSecurityInfoW", "WStr", sPath, "Int", 1, "UInt", iInfo, "Ptr", pOwner,
                "Ptr", 0, "Ptr", pDacl, "Ptr", 0, "Int", 0, "Ptr", 0, "Int", 1, "Ptr", 0, "UInt")
        else
            iErr := DllCall("advapi32\SetNamedSecurityInfoW", "WStr", sPath, "Int", 1, "UInt", iInfo, "Ptr", pOwner,
                "Ptr", 0, "Ptr", pDacl, "Ptr", 0, "UInt")
        DllCall("LocalFree", "Ptr", pSd)
        return iErr
    }

    ; Makes an item (and its tree) take only the permissions of its folder,
    ; with psOwnerSid as owner ("" keeps the owner). Returns 0 or the error code.
    static fiInherit(psPath, psOwnerSid := "") {
        oAcl := Buffer(8, 0)
        DllCall("advapi32\InitializeAcl", "Ptr", oAcl, "UInt", 8, "UInt", 2)   ; empty ACL, ACL_REVISION
        pOwner := 0
        if psOwnerSid != ""
            DllCall("advapi32\ConvertStringSidToSidW", "WStr", psOwnerSid, "Ptr*", &pOwner)
        iInfo := 0x4 | 0x20000000 | (pOwner ? 0x1 : 0)   ; DACL | UNPROTECTED_DACL | OWNER
        sPath := StrLen(psPath) < 240 && SubStr(psPath, 1, 4) != "\\?\" ? psPath : CFileApi.fsLongPath(psPath)
        iErr := DllCall("advapi32\TreeResetNamedSecurityInfoW", "WStr", sPath, "Int", 1, "UInt", iInfo, "Ptr", pOwner,
            "Ptr", 0, "Ptr", oAcl, "Ptr", 0, "Int", 0, "Ptr", 0, "Int", 1, "Ptr", 0, "UInt")
        if pOwner
            DllCall("LocalFree", "Ptr", pOwner)
        return iErr
    }

    ; Creates a folder with an SDDL (falls back to no owner, then to default
    ; permissions). Returns 0 or the error code.
    static fiCreateFolder(psPath, psSddl, psSddlNoOwner) {
        iErr := 0
        for sSddl in [psSddl, psSddlNoOwner, ""] {
            pSd := 0
            if sSddl != "" && !DllCall("advapi32\ConvertStringSecurityDescriptorToSecurityDescriptorW", "WStr", sSddl,
                "UInt", 1, "Ptr*", &pSd, "Ptr", 0)
                continue
            oAttr := Buffer(A_PtrSize * 3, 0)   ; SECURITY_ATTRIBUTES
            NumPut("UInt", A_PtrSize * 3, oAttr, 0)
            NumPut("Ptr", pSd, oAttr, A_PtrSize)
            lOk := DllCall("CreateDirectoryW", "WStr", CFileApi.fsLongPath(psPath), "Ptr", pSd ? oAttr.Ptr : 0)
            iErr := lOk ? 0 : A_LastError
            if pSd
                DllCall("LocalFree", "Ptr", pSd)
            if !iErr || iErr = 183
                return 0
            if iErr != 1307 && iErr != 1308 && iErr != 5   ; invalid owner / not allowed: try the next form
                return iErr
        }
        return iErr
    }
}

; ===========================================================================
;  CVolumes — local volumes, sizes, bin size limit (registry)
; ===========================================================================
class CVolumes {
    static sBitBucket := "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\BitBucket\Volume\"

    ; Every local fixed or removable volume with a file system.
    ; Each is {sGuid "\\?\Volume{…}\", sGuidId "{…}", aMounts, sLetter, sRoot,
    ; sLabel, sFs, lAcl, iTotal, iFree, iType, sName}.
    static faList() {
        aVols := []
        oBuf := Buffer(1024, 0)
        hFind := DllCall("FindFirstVolumeW", "Ptr", oBuf, "UInt", 512, "Ptr")
        if hFind = -1
            return aVols
        loop {
            sGuid := StrGet(oBuf, "UTF-16")
            oVol := CVolumes.foDescribe(sGuid)
            if IsObject(oVol)
                aVols.Push(oVol)
            if !DllCall("FindNextVolumeW", "Ptr", hFind, "Ptr", oBuf, "UInt", 512)
                break
        }
        DllCall("FindVolumeClose", "Ptr", hFind)
        ; sort by drive letter, volumes without a letter last
        sLines := ""
        for iIndex, oVol in aVols
            sLines .= (oVol.sLetter != "" ? "0" oVol.sLetter : "1" oVol.sName) "`t" iIndex "`n"
        aSorted := []
        for sLine in StrSplit(Sort(RTrim(sLines, "`n")), "`n")
            if sLine != ""
                aSorted.Push(aVols[Integer(SubStr(sLine, InStr(sLine, "`t", true, -1) + 1))])
        return aSorted
    }

    static foDescribe(psGuid) {
        iType := DllCall("GetDriveTypeW", "WStr", psGuid, "UInt")
        if iType != 2 && iType != 3   ; DRIVE_REMOVABLE, DRIVE_FIXED
            return ""
        oLabel := Buffer(522, 0), oFs := Buffer(522, 0), iSerial := 0, iMaxLen := 0, iFlags := 0
        if !DllCall("GetVolumeInformationW", "WStr", psGuid, "Ptr", oLabel, "UInt", 261, "UInt*", &iSerial,
            "UInt*", &iMaxLen, "UInt*", &iFlags, "Ptr", oFs, "UInt", 261)
            return ""   ; no media / not mounted
        aMounts := [], sLetter := ""
        oNames := Buffer(8192, 0), iNeeded := 0
        if DllCall("GetVolumePathNamesForVolumeNameW", "WStr", psGuid, "Ptr", oNames, "UInt", 4096, "UInt*", &iNeeded) {
            pName := oNames.Ptr
            loop {
                sName := StrGet(pName, "UTF-16")
                if sName = ""
                    break
                aMounts.Push(sName)
                if sLetter = "" && StrLen(sName) = 3 && SubStr(sName, 2, 2) = ":\"
                    sLetter := StrUpper(SubStr(sName, 1, 1))
                pName += (StrLen(sName) + 1) * 2
            }
        }
        iFreeUser := 0, iTotal := 0, iFree := 0
        DllCall("GetDiskFreeSpaceExW", "WStr", psGuid, "Int64*", &iFreeUser, "Int64*", &iTotal, "Int64*", &iFree)
        sGuidId := ""
        iOpen := InStr(psGuid, "{"), iClose := InStr(psGuid, "}")
        if iOpen && iClose > iOpen
            sGuidId := SubStr(psGuid, iOpen, iClose - iOpen + 1)
        oVol := {sGuid: psGuid, sGuidId: sGuidId, aMounts: aMounts, sLetter: sLetter,
            sRoot: sLetter != "" ? sLetter ":\" : psGuid, sLabel: StrGet(oLabel, "UTF-16"), sFs: StrGet(oFs, "UTF-16"),
            lAcl: (iFlags & 0x8) != 0, iTotal: iTotal, iFree: iFree, iType: iType}
        oVol.sName := sLetter != "" ? sLetter ":" (oVol.sLabel != "" ? " " oVol.sLabel : "")
            : (aMounts.Length ? aMounts[1] : (oVol.sLabel != "" ? oVol.sLabel " " : "") sGuidId)
        return oVol
    }

    ; Bin size limit of the current user on a volume: {iLimitMb (-1 = not
    ; set), lNuke, iPolicyPct (-1 = no policy)}.
    static foLimit(poVol) {
        oResult := {iLimitMb: -1, lNuke: false, iPolicyPct: -1}
        if poVol.sGuidId != "" {
            try oResult.iLimitMb := RegRead(CVolumes.sBitBucket poVol.sGuidId, "MaxCapacity")
            try oResult.lNuke := RegRead(CVolumes.sBitBucket poVol.sGuidId, "NukeOnDelete") ? true : false
        }
        for sRoot in ["HKCU", "HKLM"] {   ; the machine policy wins
            try oResult.iPolicyPct := RegRead(sRoot "\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer", "RecycleBinSize")
            try {
                if RegRead(sRoot "\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer", "NoRecycleFiles")
                    oResult.lNuke := true
            }
        }
        return oResult
    }

    ; Sets the current user's bin size limit (MB) on a volume. Returns true on success.
    static flSetLimit(poVol, piMb) {
        if poVol.sGuidId = ""
            return false
        try {
            RegWrite(piMb, "REG_DWORD", CVolumes.sBitBucket poVol.sGuidId, "MaxCapacity")
            RegWrite(0, "REG_DWORD", CVolumes.sBitBucket poVol.sGuidId, "NukeOnDelete")
            return true
        }
        return false
    }
}

; ===========================================================================
;  CInfoFile — $I files: parse and build
; ===========================================================================
class CInfoFile {
    ; Parses the bytes of an $I file (same layout RBCmd reads). Returns
    ; {iVersion, iSize, iTime, sPath, sWhy}; sWhy = "" when valid, else why not.
    static foParse(poBuf, piSize) {
        oInfo := {iVersion: 0, iSize: -1, iTime: 0, sPath: "", sWhy: ""}
        if piSize < 26 {
            oInfo.sWhy := piSize " bytes"
            return oInfo
        }
        oInfo.iVersion := NumGet(poBuf, 0, "Int64")
        oInfo.iSize := NumGet(poBuf, 8, "Int64"), oInfo.iTime := NumGet(poBuf, 16, "Int64")
        if oInfo.iVersion = 1 {
            iStart := 24, iChars := Min(260, (piSize - 24) // 2)
        } else if oInfo.iVersion = 2 {
            iStart := 28, iChars := piSize >= 28 ? NumGet(poBuf, 24, "UInt") : 0
            iChars := Min(iChars, (piSize - 28) // 2)   ; a short file: read what is there
        } else {
            oInfo.sWhy := "version " oInfo.iVersion
            return oInfo
        }
        ; the path ends at the first zero character (counted here: StrGet and
        ; InStr cannot be trusted with binary zeros)
        iLen := 0
        while iLen < iChars && NumGet(poBuf, iStart + iLen * 2, "UShort")
            iLen += 1
        oInfo.sPath := iLen ? StrGet(poBuf.Ptr + iStart, iLen, "UTF-16") : ""
        if oInfo.sPath = ""
            oInfo.sWhy := "no path"
        return oInfo
    }

    ; Builds an $I file. piVersion 1 is used only when the path fits in 259
    ; characters; otherwise version 2. Returns {oBuf, iSize}.
    static foBuild(piVersion, piSize, piTime, psPath) {
        iChars := StrLen(psPath)
        if piVersion = 1 && iChars <= 259 {
            oBuf := Buffer(544, 0)
            NumPut("Int64", 1, oBuf, 0)
            StrPut(psPath, oBuf.Ptr + 24, iChars + 1, "UTF-16")
        } else {
            oBuf := Buffer(28 + (iChars + 1) * 2, 0)
            NumPut("Int64", 2, oBuf, 0)
            NumPut("UInt", iChars + 1, oBuf, 24)
            StrPut(psPath, oBuf.Ptr + 28, iChars + 1, "UTF-16")
        }
        NumPut("Int64", piSize, oBuf, 8)
        NumPut("Int64", piTime, oBuf, 16)
        return {oBuf: oBuf, iSize: oBuf.Size}
    }
}

; ===========================================================================
;  CBin — reads the bins; restore, move, delete of one item
; ===========================================================================
class CBin {
    static lCancel := false
    static sChars := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

    ; Reads the bins of every volume. pfProgress(psWhere, piItems) is called
    ; from time to time. Returns {aVols, aItems, aFolders, iErrors, iMs, lStopped}.
    ;   item:   {oVol, oFolder, sSid, sSuffix, sIPath, sRPath, lHasI, lHasR,
    ;            lDir, iVersion, iSize, iTime, sOrig, sName, sOrigDir,
    ;            sStatus (key), aNotes}
    ;   folder: {oVol, sSid ("" = root), sPath, iItems, iBytes, sOwner, sPerm, lPermOk, lRead}
    static foScan(pfProgress) {
        iStart := A_TickCount
        CBin.lCancel := false
        oResult := {aVols: CVolumes.faList(), aItems: [], aFolders: [], iErrors: 0, iMs: 0, lStopped: false}
        sMe := CSid.fsCurrent()
        for oVol in oResult.aVols {
            oVol.lHasBin := false, oVol.iItems := 0, oVol.iAllBytes := 0, oVol.iMyBytes := 0
            oVol.lXp := CFileApi.flIsDir(CFileApi.fsJoin(oVol.sRoot, "RECYCLER"))
            oVol.oLimit := CVolumes.foLimit(oVol)
            if CBin.lCancel {
                oResult.lStopped := true
                continue
            }
            pfProgress.Call(oVol.sName, oResult.aItems.Length)
            sBin := CFileApi.fsJoin(oVol.sRoot, "$Recycle.Bin")
            if !CFileApi.flIsDir(sBin)
                continue
            oVol.lHasBin := true
            oRoot := {oVol: oVol, sSid: "", sPath: sBin, iItems: 0, iBytes: 0, sOwner: "", sPerm: "", lPermOk: false, lRead: true}
            oResult.aFolders.Push(oRoot)
            CSecurity.fCheck(oRoot)
            oList := CFileApi.foListDir(sBin)
            if oList.iErr {
                oRoot.lRead := false, oRoot.lPermOk := false, oResult.iErrors += 1
                oRoot.sPerm := oList.iErr = 5 && !A_IsAdmin ? CLang.fsText("permNeedsAdmin")
                    : CLang.fsText("permUnreadable", CFileApi.fsErrorText(oList.iErr))
                continue
            }
            for oEntry in oList.aEntries {
                if !(oEntry.iAttr & 0x10) || SubStr(oEntry.sName, 1, 4) != "S-1-"
                    continue
                oFolder := {oVol: oVol, sSid: StrUpper(oEntry.sName), sPath: CFileApi.fsJoin(sBin, oEntry.sName),
                    iItems: 0, iBytes: 0, sOwner: "", sPerm: "", lPermOk: false, lRead: true}
                oResult.aFolders.Push(oFolder)
                CSecurity.fCheck(oFolder)
                CBin.fReadFolder(oFolder, oResult, sMe)
                if CBin.lCancel {
                    oResult.lStopped := true
                    break
                }
            }
        }
        oResult.iMs := A_TickCount - iStart
        return oResult
    }

    ; Reads the $I/$R pairs of one user folder.
    static fReadFolder(poFolder, poResult, psMe) {
        oList := CFileApi.foListDir(poFolder.sPath)
        if oList.iErr {
            poFolder.lRead := false, poResult.iErrors += 1
            poFolder.sPerm := oList.iErr = 5 && !A_IsAdmin ? CLang.fsText("permNeedsAdmin")
                : CLang.fsText("permUnreadable", CFileApi.fsErrorText(oList.iErr))
            poFolder.lPermOk := false
            return
        }
        oPairs := Map()
        for oEntry in oList.aEntries {
            sPrefix := StrUpper(SubStr(oEntry.sName, 1, 2))
            if (sPrefix != "$I" && sPrefix != "$R") || StrLen(oEntry.sName) < 3
                continue
            sKey := StrUpper(SubStr(oEntry.sName, 3))
            if !oPairs.Has(sKey)
                oPairs[sKey] := {sSuffix: SubStr(oEntry.sName, 3), oInfoEntry: "", oContentEntry: ""}
            if sPrefix = "$I"
                oPairs[sKey].oInfoEntry := oEntry
            else
                oPairs[sKey].oContentEntry := oEntry
        }
        oVol := poFolder.oVol
        for sKey, oPair in oPairs {
            oItem := {oVol: oVol, oFolder: poFolder, sSid: poFolder.sSid, sSuffix: oPair.sSuffix,
                sIPath: CFileApi.fsJoin(poFolder.sPath, "$I" oPair.sSuffix), sRPath: CFileApi.fsJoin(poFolder.sPath, "$R" oPair.sSuffix),
                lHasI: IsObject(oPair.oInfoEntry), lHasR: IsObject(oPair.oContentEntry),
                lDir: IsObject(oPair.oContentEntry) && (oPair.oContentEntry.iAttr & 0x10) != 0, sWhy: "",
                iVersion: 0, iSize: -1, iTime: 0, sOrig: "", sName: "", sOrigDir: "", sStatus: "stOk", aNotes: []}
            if oItem.lHasI {
                oRead := CFileApi.foReadFile(oItem.sIPath)
                if oRead.iErr {
                    oItem.sStatus := "stBadI", oItem.sWhy := CFileApi.fsErrorText(oRead.iErr)
                } else {
                    oInfo := CInfoFile.foParse(oRead.oBuf, oRead.iSize)
                    oItem.iVersion := oInfo.iVersion, oItem.iTime := oInfo.iTime, oItem.sOrig := oInfo.sPath
                    if oInfo.iSize >= 0
                        oItem.iSize := oInfo.iSize
                    if oInfo.sWhy != ""
                        oItem.sStatus := "stBadI", oItem.sWhy := oInfo.sWhy
                }
            }
            if !oItem.lHasR && oItem.sStatus = "stOk"
                oItem.sStatus := "stNoR"
            if !oItem.lHasI
                oItem.sStatus := "stNoI"
            if oItem.iSize < 0 && oItem.lHasR && !oItem.lDir
                oItem.iSize := oPair.oContentEntry.iSize
            CBin.fSetNames(oItem)
            poResult.aItems.Push(oItem)
            poFolder.iItems += 1, oVol.iItems += 1
            if oItem.iSize > 0 {
                poFolder.iBytes += oItem.iSize, oVol.iAllBytes += oItem.iSize
                if poFolder.sSid = psMe
                    oVol.iMyBytes += oItem.iSize
            }
            if Mod(poResult.aItems.Length, 200) = 0
                Sleep(-1)
        }
    }

    ; Name, original folder and notes (NFD, forbidden characters, long path) of an item.
    static fSetNames(poItem) {
        if poItem.sOrig != "" {
            poItem.sName := CFileApi.fsLeaf(poItem.sOrig)
            poItem.sOrigDir := CFileApi.fsParent(poItem.sOrig)
        } else
            poItem.sName := "$R" poItem.sSuffix, poItem.sOrigDir := ""
        poItem.sFold := CText.fsFold(poItem.sOrig != "" ? poItem.sOrig : poItem.sName)
        poItem.aNotes := []
        sRel := CBin.foSplitOriginal(poItem).sRel
        if sRel != "" {
            if CText.fsNfc(sRel) !== sRel
                poItem.aNotes.Push("stNfd")
            if CText.flHasForbidden(sRel)
                poItem.aNotes.Push("stForbidden")
        }
        if StrLen(poItem.sOrig) >= 260
            poItem.aNotes.Push("stLong")
    }

    ; Splits the original path into the drive part and the path below it.
    ; Returns {sLetter ("D" or ""), sVolHint (server share, volume GUID…), sRel}.
    static foSplitOriginal(poItem) {
        sPath := poItem.sOrig, oResult := {sLetter: "", sVolHint: "", sRel: ""}
        if sPath = ""
            return oResult
        if SubStr(sPath, 1, 4) = "\\?\" || SubStr(sPath, 1, 4) = "\??\" {
            sPath := SubStr(sPath, 5)
            if SubStr(sPath, 1, 4) = "UNC\"
                sPath := "\\" SubStr(sPath, 5)
        }
        ; a folder mount point of the volume that holds the bin
        for sMount in poItem.oVol.aMounts {
            if StrLen(sMount) > 3 && SubStr(sPath, 1, StrLen(sMount)) = sMount {
                oResult.sLetter := poItem.oVol.sLetter, oResult.sRel := SubStr(sPath, StrLen(sMount) + 1)
                if oResult.sLetter = ""
                    oResult.sVolHint := CFileApi.fsLeaf(sMount)   ; name of the mount folder
                return oResult
            }
        }
        if SubStr(sPath, 2, 2) = ":\" {
            oResult.sLetter := StrUpper(SubStr(sPath, 1, 1)), oResult.sRel := SubStr(sPath, 4)
        } else if SubStr(sPath, 1, 2) = "\\" {
            aParts := StrSplit(SubStr(sPath, 3), "\", , 3)
            oResult.sVolHint := aParts.Length >= 2 ? aParts[1] " " aParts[2] : aParts[1]
            oResult.sRel := aParts.Length >= 3 ? aParts[3] : ""
        } else if SubStr(sPath, 1, 7) = "Volume{" {
            iPos := InStr(sPath, "\")
            oResult.sVolHint := iPos ? SubStr(sPath, 1, iPos - 1) : sPath
            oResult.sRel := iPos ? SubStr(sPath, iPos + 1) : ""
        } else
            oResult.sRel := LTrim(sPath, "\")
        return oResult
    }

    ; Folder named after the volume, for "Restore to folder".
    ;   piMode - 1 "Label (X)", 2 "X", 3 "Label", 4 none ("").
    static fsVolumeFolder(poItem, piMode) {
        if piMode = 4
            return ""
        oSplit := CBin.foSplitOriginal(poItem)
        sLetter := oSplit.sLetter, sLabel := Trim(poItem.oVol.sLabel)
        if sLetter = "" && oSplit.sVolHint != ""
            sLetter := oSplit.sVolHint
        if piMode = 1
            sName := sLabel != "" && sLetter != "" ? sLabel " (" sLetter ")" : (sLetter != "" ? sLetter : sLabel)
        else if piMode = 2
            sName := sLetter != "" ? sLetter : sLabel
        else
            sName := sLabel != "" ? sLabel : sLetter
        if sName = ""
            sName := poItem.oVol.sGuidId != "" ? "Volume" poItem.oVol.sGuidId : "Volume"
        return CText.fsSafePart(sName)
    }

    ; Target path for "Restore to folder": destination\volume folder\relative path.
    static fsRestorePath(poItem, psDest, piMode) {
        sPath := psDest
        sVolFolder := CBin.fsVolumeFolder(poItem, piMode)
        if sVolFolder != ""
            sPath := CFileApi.fsJoin(sPath, sVolFolder)
        sRel := CBin.foSplitOriginal(poItem).sRel
        if sRel = ""
            sRel := "_orphans\$R" poItem.sSuffix
        for sPart in StrSplit(sRel, "\")
            if sPart != ""
                sPath := CFileApi.fsJoin(sPath, CText.fsSafePart(sPart))
        return sPath
    }

    ; Restores an item to psTarget (a free name is chosen when it exists).
    ; plKeep copies and leaves the item in the bin. Returns {iErr, sTarget, sSkipped}.
    static foRestore(poItem, psTarget, plKeep) {
        oResult := {iErr: 0, sTarget: "", sSkipped: ""}
        if !poItem.lHasR {
            oResult.iErr := -1, oResult.sMsg := CLang.fsText("errNoContent")
            return oResult
        }
        sTarget := CFileApi.fsFreeName(psTarget, poItem.lDir)
        oResult.sTarget := sTarget
        iErr := CFileApi.fiCreateDirs(CFileApi.fsParent(sTarget))
        if iErr {
            oResult.iErr := iErr
            return oResult
        }
        aSkipped := []
        if plKeep {
            iErr := CFileApi.fiCopyTree(poItem.sRPath, sTarget, aSkipped)
            if iErr
                CFileApi.fiDeleteTree(sTarget)
        } else {
            iErr := CFileApi.fiMoveSameVolume(poItem.sRPath, sTarget)
            if iErr && iErr != 183 && iErr != 80 {
                ; another volume (or a rename that is not allowed): copy, then delete the original
                iErr := CFileApi.fiCopyTree(poItem.sRPath, sTarget, aSkipped)
                if iErr
                    CFileApi.fiDeleteTree(sTarget)
                else {
                    iDelErr := CFileApi.fiDeleteTree(poItem.sRPath)
                    if iDelErr {   ; restored, but the item also stays in the bin
                        plKeep := true
                        oResult.sMsg := "OK; " CLang.fsText("errNotRemoved", CFileApi.fsErrorText(iDelErr))
                    }
                }
            }
        }
        if iErr {
            oResult.iErr := iErr
            return oResult
        }
        ; the bin's permissions may name a user of another PC: take the new folder's
        CSecurity.fiInherit(sTarget, A_IsAdmin ? CSid.fsCurrent() : "")
        if !plKeep {
            CFileApi.fiDeleteTree(poItem.sIPath)
            poItem.lHasR := false, poItem.lHasI := CFileApi.flExists(poItem.sIPath)
        }
        for sSkip in aSkipped
            oResult.sSkipped .= (oResult.sSkipped = "" ? "" : ", ") CText.fsDisplay(sSkip)
        return oResult
    }

    ; Makes sure the bin root and a user's folder exist on a volume (with the
    ; default permissions). Returns {iErr, sPath}.
    static foEnsureUserFolder(poVol, psSid) {
        sBin := CFileApi.fsJoin(poVol.sRoot, "$Recycle.Bin")
        if !CFileApi.flIsDir(sBin) {
            iErr := poVol.lAcl ? CSecurity.fiCreateFolder(sBin, CSecurity.sRootSddl, SubStr(CSecurity.sRootSddl, 5))
                : CFileApi.fiCreateDirs(sBin)
            if iErr
                return {iErr: iErr, sPath: ""}
            DllCall("SetFileAttributesW", "WStr", CFileApi.fsLongPath(sBin), "UInt", 0x16)   ; hidden | system | directory
        }
        sDir := CFileApi.fsJoin(sBin, psSid)
        if !CFileApi.flIsDir(sDir) {
            iErr := poVol.lAcl ? CSecurity.fiCreateFolder(sDir, CSecurity.fsUserSddl(psSid), CSecurity.fsUserSddl(psSid, false))
                : CFileApi.fiCreateDirs(sDir)
            if iErr
                return {iErr: iErr, sPath: ""}
            DllCall("SetFileAttributesW", "WStr", CFileApi.fsLongPath(sDir), "UInt", 0x16)
        }
        return {iErr: 0, sPath: sDir}
    }

    ; A suffix ("XXXXXX.ext") free for both $I and $R in a folder: the item's
    ; own when free, else six new random characters with the same extension.
    static fsFreeSuffix(psDir, psSuffix) {
        sSuffix := psSuffix
        sExt := StrLen(psSuffix) > 6 ? SubStr(psSuffix, 7) : ""
        loop 1000 {
            if !CFileApi.flExists(CFileApi.fsJoin(psDir, "$I" sSuffix)) && !CFileApi.flExists(CFileApi.fsJoin(psDir, "$R" sSuffix))
                return sSuffix
            sSuffix := ""
            loop 6
                sSuffix .= SubStr(CBin.sChars, Random(1, StrLen(CBin.sChars)), 1)
            sSuffix .= sExt
        }
        return sSuffix
    }

    ; Original path moved to another drive: same path below the drive root.
    static fsRewriteOriginal(poItem, poVol) {
        sRel := CBin.foSplitOriginal(poItem).sRel
        return CFileApi.fsJoin(poVol.sLetter != "" ? poVol.sLetter ":\" : poVol.sGuid, sRel)
    }

    ; Moves an item to the bin of another user and/or volume.
    ;   poVol - target volume; psSid - target user; plRewrite - change the
    ;   original location to the target drive.
    ; Returns 0, the error code, or -2 (already there).
    static fiMoveToBin(poItem, poVol, psSid, plRewrite) {
        lSameVol := poVol.sGuid = poItem.oVol.sGuid
        sNewOrig := plRewrite && poItem.lHasI && poItem.sOrig != "" ? CBin.fsRewriteOriginal(poItem, poVol) : poItem.sOrig
        if lSameVol && psSid = poItem.sSid && sNewOrig == poItem.sOrig
            return -2
        oDir := CBin.foEnsureUserFolder(poVol, psSid)
        if oDir.iErr
            return oDir.iErr
        sSuffix := CBin.fsFreeSuffix(oDir.sPath, poItem.sSuffix)
        sNewI := CFileApi.fsJoin(oDir.sPath, "$I" sSuffix), sNewR := CFileApi.fsJoin(oDir.sPath, "$R" sSuffix)
        ; the $I to write: the same bytes, or a new one with the new original path
        oIBytes := ""
        if poItem.lHasI {
            if sNewOrig !== poItem.sOrig
                oIBytes := CInfoFile.foBuild(poItem.iVersion, Max(poItem.iSize, 0), poItem.iTime, sNewOrig)
            else {
                oRead := CFileApi.foReadFile(poItem.sIPath)
                if oRead.iErr
                    return oRead.iErr
                oIBytes := {oBuf: oRead.oBuf, iSize: oRead.iSize}
            }
        }
        ; content first
        if poItem.lHasR {
            if lSameVol
                iErr := CFileApi.fiMoveSameVolume(poItem.sRPath, sNewR)
            else {
                aSkipped := []
                iErr := CFileApi.fiCopyTree(poItem.sRPath, sNewR, aSkipped)
                if iErr
                    CFileApi.fiDeleteTree(sNewR)
            }
            if iErr
                return iErr
        }
        ; then the information file
        if IsObject(oIBytes) {
            iErr := CFileApi.fiWriteNewFile(sNewI, oIBytes.oBuf, oIBytes.iSize)
            if iErr {
                if poItem.lHasR {   ; put the content back
                    if lSameVol
                        CFileApi.fiMoveSameVolume(sNewR, poItem.sRPath)
                    else
                        CFileApi.fiDeleteTree(sNewR)
                }
                return iErr
            }
            CFileApi.fiDeleteTree(poItem.sIPath)
        }
        if poItem.lHasR && !lSameVol
            CFileApi.fiDeleteTree(poItem.sRPath)
        ; the moved items take the permissions of their new folder
        if poVol.lAcl {
            if poItem.lHasR
                CSecurity.fiInherit(sNewR, psSid)
            if poItem.lHasI
                CSecurity.fiInherit(sNewI, psSid)
        }
        ; the item now lives in the new bin
        poItem.oVol := poVol, poItem.sSid := psSid, poItem.sSuffix := sSuffix
        poItem.sIPath := sNewI, poItem.sRPath := sNewR, poItem.sOrig := sNewOrig
        poItem.oFolder := ""
        CBin.fSetNames(poItem)
        return 0
    }

    ; Deletes an item permanently: content first, then the $I. Returns 0 or the error code.
    static fiDelete(poItem) {
        if poItem.lHasR {
            iErr := CFileApi.fiDeleteTree(poItem.sRPath)
            if iErr
                return iErr
            poItem.lHasR := false
        }
        if poItem.lHasI {
            iErr := CFileApi.fiDeleteTree(poItem.sIPath)
            if iErr
                return iErr
            poItem.lHasI := false
        }
        return 0
    }
}

; ===========================================================================
;  CFolderPicker — folder picker that starts at "This PC", expanded
; ===========================================================================
class CFolderPicker {
    static sThisPcClsid := "::{20D04FE0-3AEA-1069-A2D8-08002B30309D}"   ; "This PC" shell folder
    static iTries := 0, sThisPcName := ""

    ; Shows the folder picker, modal to poOwner. Returns the chosen folder, or "".
    static fsPick(poOwner, psStart, psPrompt) {
        poOwner.Opt("+OwnDialogs")
        sStart := CFileApi.fsFullPath(psStart)
        if sStart = "" || !CFileApi.flIsDir(sStart) {
            sStart := CFolderPicker.sThisPcClsid
            CFolderPicker.iTries := 0
            SetTimer(CFolderPicker.foTimer(), 100)   ; runs while the picker is open
        }
        ; "*" = initial selection only: the tree root stays the Desktop
        sChosen := DirSelect("*" sStart, 3, psPrompt)
        CFolderPicker.fStopTimer()
        return sChosen
    }

    ; Timer while the picker is open: once "This PC" is the selected tree item,
    ; expands it so the drives show at once. Gives up after about 3 s.
    static fExpandThisPc() {
        if CFolderPicker.sThisPcName = ""
            try CFolderPicker.sThisPcName := ComObject("Shell.Application").NameSpace(17).Title   ; 17 = ssfDRIVES (localized name)
        if ++CFolderPicker.iTries > 30 {
            CFolderPicker.fStopTimer()
            return
        }
        hDialog := WinExist("ahk_class #32770 ahk_pid " DllCall("GetCurrentProcessId"))
        if !hDialog
            return
        try hTree := ControlGetHwnd("SysTreeView321", hDialog)
        catch
            return
        hItem := SendMessage(0x110A, 9, 0, hTree)   ; TVM_GETNEXTITEM, TVGN_CARET (selected item)
        if !hItem || (CFolderPicker.sThisPcName != "" && CFolderPicker.fsTreeItemText(hTree, hItem) != CFolderPicker.sThisPcName)
            return   ; the picker has not selected "This PC" yet
        SendMessage(0x1102, 2, hItem, hTree)   ; TVM_EXPAND, TVE_EXPAND
        SendMessage(0x1114, 0, hItem, hTree)   ; TVM_ENSUREVISIBLE
        CFolderPicker.fStopTimer()
    }

    ; SetTimer needs the same function object to stop it.
    static fStopTimer() => SetTimer(CFolderPicker.foTimer(), 0)

    static foTimer() {
        static oTimer := ObjBindMethod(CFolderPicker, "fExpandThisPc")
        return oTimer
    }

    ; Text of a tree view item (the tree belongs to this process).
    static fsTreeItemText(phTree, phItem) {
        oItem := Buffer(16 + 6 * A_PtrSize, 0), oText := Buffer(2 * 260, 0)
        NumPut("UInt", 0x11, oItem, 0)                          ; TVIF_TEXT | TVIF_HANDLE
        NumPut("Ptr", phItem, oItem, A_PtrSize)                 ; hItem
        NumPut("Ptr", oText.Ptr, oItem, 8 + 2 * A_PtrSize)      ; pszText
        NumPut("Int", 260, oItem, 8 + 3 * A_PtrSize)            ; cchTextMax
        if !SendMessage(0x113E, 0, oItem, phTree)               ; TVM_GETITEMW
            return ""
        return StrGet(NumGet(oItem, 8 + 2 * A_PtrSize, "Ptr"))
    }
}

; ===========================================================================
;  CSettings — RecycleBinBrowser.ini next to the script
; ===========================================================================
class CSettings {
    static sFile := A_ScriptDir "\RecycleBinBrowser.ini"
    static sDest := "", iVolFolder := 1, lKeep := false, lResetItems := true, lRewrite := false

    static fLoad() {
        if !FileExist(CSettings.sFile)
            return
        try {
            CLang.sLang := IniRead(CSettings.sFile, "Settings", "Language", "en") = "pt" ? "pt" : "en"
            CSettings.sDest := IniRead(CSettings.sFile, "Settings", "Destination", "")
            iMode := Integer(IniRead(CSettings.sFile, "Settings", "VolumeFolder", 1))
            CSettings.iVolFolder := iMode >= 1 && iMode <= 4 ? iMode : 1
            CSettings.lKeep := IniRead(CSettings.sFile, "Settings", "KeepInBin", 0) ? true : false
            CSettings.lResetItems := IniRead(CSettings.sFile, "Settings", "ResetItems", 1) ? true : false
            CSettings.lRewrite := IniRead(CSettings.sFile, "Settings", "RewriteOriginal", 0) ? true : false
        }
    }

    static fSave() {
        try {
            if !FileExist(CSettings.sFile)
                FileAppend("[Settings]`r`n", CSettings.sFile, "UTF-16")   ; UTF-16 so any folder name is kept
            IniWrite(CLang.sLang, CSettings.sFile, "Settings", "Language")
            IniWrite(CSettings.sDest, CSettings.sFile, "Settings", "Destination")
            IniWrite(CSettings.iVolFolder, CSettings.sFile, "Settings", "VolumeFolder")
            IniWrite(CSettings.lKeep ? 1 : 0, CSettings.sFile, "Settings", "KeepInBin")
            IniWrite(CSettings.lResetItems ? 1 : 0, CSettings.sFile, "Settings", "ResetItems")
            IniWrite(CSettings.lRewrite ? 1 : 0, CSettings.sFile, "Settings", "RewriteOriginal")
        }
    }
}

; ===========================================================================
;  CLog — RecycleBinBrowser-log.tsv next to the script
; ===========================================================================
class CLog {
    static sFile := A_ScriptDir "\RecycleBinBrowser-log.tsv"

    ; Appends one line per row: time, action, original path, from, to, result.
    static fWrite(psAction, paRows) {
        if !paRows.Length
            return
        try {
            sText := FileExist(CLog.sFile) ? "" : "Time`tAction`tOriginal path`tFrom`tTo`tResult`r`n"
            sTime := FormatTime(, "yyyy-MM-dd HH:mm:ss")
            for aRow in paRows
                sText .= sTime "`t" psAction "`t" CText.fsEscape(aRow[1]) "`t" CText.fsEscape(aRow[2]) "`t"
                    . CText.fsEscape(aRow[3]) "`t" aRow[4] "`r`n"
            FileAppend(sText, CLog.sFile, "UTF-8")
        }
    }
}

; ===========================================================================
;  CMoveDialog — "Move to another bin": target volume, user, rewrite option
; ===========================================================================
class CMoveDialog {
    ; Shows the dialog modal to poOwner. paVols = volumes with a usable file
    ; system; paSids = SIDs to offer. Returns {oVol ("" = same as each
    ; item), sSid ("" = same as each item), lRewrite} or "" when canceled.
    static foShow(poOwner, paVols, paSids) {
        oDlg := Gui("+Owner" poOwner.Hwnd " -MinimizeBox", CLang.fsText("moveTitle"))
        oDlg.SetFont("s9", "Segoe UI")
        oDlg.Add("Text", "x12 y12 w460", CLang.fsText("moveVolume"))
        aVolNames := [CLang.fsText("moveSameVolume")]
        for oVol in paVols
            aVolNames.Push(oVol.sName " (" oVol.sFs ")")
        oDdlVol := oDlg.Add("DropDownList", "x12 y30 w460 Choose1", aVolNames)
        oDlg.Add("Text", "x12 y64 w460", CLang.fsText("moveUser"))
        aUserNames := [CLang.fsText("moveSameUser")], aUserSids := [""]
        sMe := CSid.fsCurrent()
        for sSid in paSids {
            sName := CSid.fsDisplay(sSid) "  " sSid (sSid = sMe ? "  — " CLang.fsText("moveCurrent") : "")
            aUserNames.Push(sName), aUserSids.Push(sSid)
        }
        oCboUser := oDlg.Add("ComboBox", "x12 y82 w460 Choose1", aUserNames)
        oChkRewrite := oDlg.Add("CheckBox", "x12 y116 w460", CLang.fsText("moveRewrite"))
        oChkRewrite.Value := CSettings.lRewrite ? 1 : 0
        oBtnOk := oDlg.Add("Button", "x292 y148 w86 h26 Default", CLang.fsText("btnOk"))
        oBtnCancel := oDlg.Add("Button", "x386 y148 w86 h26", CLang.fsText("btnCancel"))
        oState := {oResult: "", lDone: false}   ; changed by the nested functions (properties, not variables)
        fOk(*) {
            ; user: an entry of the list, a typed SID or a typed account name
            iChoice := oCboUser.Value
            sText := Trim(oCboUser.Text)
            if iChoice >= 1 && iChoice <= aUserNames.Length && sText == aUserNames[iChoice]
                sSid := aUserSids[iChoice]
            else if CSid.flValid(sText)
                sSid := StrUpper(sText)
            else {
                sSid := CSid.fsFromAccount(sText)
                if sSid = "" {
                    oDlg.Opt("+OwnDialogs")
                    MsgBox(CLang.fsText("errBadSid"), CLang.fsText("moveTitle"), "Icon!")
                    return
                }
            }
            oState.oResult := {oVol: oDdlVol.Value > 1 ? paVols[oDdlVol.Value - 1] : "", sSid: sSid, lRewrite: oChkRewrite.Value ? true : false}
            oState.lDone := true
            oDlg.Destroy()
        }
        fCancel(*) {
            oState.lDone := true
            oDlg.Destroy()
        }
        oBtnOk.OnEvent("Click", fOk)
        oBtnCancel.OnEvent("Click", fCancel)
        oDlg.OnEvent("Close", fCancel)
        oDlg.OnEvent("Escape", fCancel)
        poOwner.Opt("+Disabled")
        oDlg.Show("w484 h186")
        while !oState.lDone
            Sleep(50)
        poOwner.Opt("-Disabled")
        WinActivate("ahk_id " poOwner.Hwnd)
        return oState.oResult
    }
}

; ===========================================================================
;  CMainWindow — the window
; ===========================================================================
class CMainWindow {
    static oGui := "", oTab := "", oLv := "", oLvVol := "", oLvFolders := "", oSb := ""
    static aVols := [], aItems := [], aFolders := [], aView := [], aFilterVols := [], aFilterSids := []
    static lBusy := false, lFilling := false, sStatusKey := "", iSortCol := 4, lSortDesc := true
    static iTop := 40

    static fCreate() {
        ; icon (windows): RecycleBinBrowser.ico in the same folder as the script (the .exe carries its own)
        if (!A_IsCompiled && FileExist(A_ScriptDir "\RecycleBinBrowser.ico"))
            TraySetIcon(A_ScriptDir "\RecycleBinBrowser.ico")
        oGui := Gui("+Resize +MinSize1000x560")
        CMainWindow.oGui := oGui
        oGui.SetFont("s9", "Segoe UI")
        oGui.OnEvent("Close", (*) => CMainWindow.fOnClose())
        oGui.OnEvent("Size", (poGui, piMinMax, piWidth, piHeight) => (CMainWindow.fOnSize(piMinMax, piWidth, piHeight), fScheduleRepaint(poGui.Hwnd)))

        ; top row: read / stop, filters
        CMainWindow.oBtnRead := oGui.Add("Button", "x10 y9 w110 h25 Default")
        CMainWindow.oBtnStop := oGui.Add("Button", "x10 y9 w110 h25 Hidden")
        CMainWindow.oLblVolume := oGui.Add("Text", "x132 y14 w60 Right")
        CMainWindow.oDdlVolume := oGui.Add("DropDownList", "x196 y10 w200")
        CMainWindow.oLblUser := oGui.Add("Text", "x404 y14 w60 Right")
        CMainWindow.oDdlUser := oGui.Add("DropDownList", "x468 y10 w280")
        CMainWindow.oLblSearch := oGui.Add("Text", "x756 y14 w60 Right")
        CMainWindow.oEdSearch := oGui.Add("Edit", "x820 y10 w260 h23")

        CMainWindow.oTab := oGui.Add("Tab3", "x10 y" CMainWindow.iTop " w1080 h520", [CLang.fsText("tabItems"), CLang.fsText("tabVolumes")])

        ; --- tab 1: items
        CMainWindow.oTab.UseTab(1)
        oLv := oGui.Add("ListView", "x20 y72 w1060 h330 Checked Grid", ["", "", "", "", "", "", "", "", "#"])
        CMainWindow.oLv := oLv
        oLv.ModifyCol(1, 220), oLv.ModifyCol(2, 300), oLv.ModifyCol(3, "80 Right"), oLv.ModifyCol(4, 125)
        oLv.ModifyCol(5, 150), oLv.ModifyCol(6, 90), oLv.ModifyCol(7, 55), oLv.ModifyCol(8, 160), oLv.ModifyCol(9, 0)
        oLv.OnEvent("DoubleClick", (poLv, piRow) => CMainWindow.fShowDetails(piRow))
        oLv.OnEvent("ItemCheck", (*) => CMainWindow.lFilling ? "" : SetTimer(ObjBindMethod(CMainWindow, "fUpdateCount"), -60))
        oLv.OnEvent("ContextMenu", (poLv, piRow, *) => CMainWindow.fShowMenu(piRow))
        oLv.OnEvent("ColClick", (poLv, piCol) => CMainWindow.fOnColClick(piCol))
        CMainWindow.oBtnAll := oGui.Add("Button", "x20 y410 w120 h26")
        CMainWindow.oBtnNone := oGui.Add("Button", "x146 y410 w120 h26")
        CMainWindow.oLblCount := oGui.Add("Text", "x276 y416 w600")
        CMainWindow.oLblDest := oGui.Add("Text", "x20 y448 w80 h22 +0x200")
        CMainWindow.oEdDest := oGui.Add("Edit", "x104 y447 w300 h23", CSettings.sDest)
        CMainWindow.oBtnDest := oGui.Add("Button", "x408 y446 w30 h25", "…")
        CMainWindow.oLblVolFolder := oGui.Add("Text", "x446 y448 w100 h22 +0x200 Right")
        CMainWindow.oDdlVolFolder := oGui.Add("DropDownList", "x550 y447 w110")
        CMainWindow.oChkKeep := oGui.Add("CheckBox", "x668 y448 w170 h22")
        CMainWindow.oChkKeep.Value := CSettings.lKeep ? 1 : 0
        CMainWindow.oBtnRestoreTo := oGui.Add("Button", "x840 y446 w150 h26")
        CMainWindow.oBtnRestoreOrig := oGui.Add("Button", "x840 y478 w220 h26")
        CMainWindow.oBtnMove := oGui.Add("Button", "x20 y478 w190 h26")
        CMainWindow.oBtnDelete := oGui.Add("Button", "x216 y478 w170 h26")

        ; --- tab 2: volumes and permissions
        CMainWindow.oTab.UseTab(2)
        oLvVol := oGui.Add("ListView", "x20 y72 w1060 h150 Grid -Multi", ["", "", "", "", "", "", "", "", "", "", "#"])
        CMainWindow.oLvVol := oLvVol
        oLvVol.ModifyCol(1, 140), oLvVol.ModifyCol(2, 110), oLvVol.ModifyCol(3, 80), oLvVol.ModifyCol(4, "80 Right")
        oLvVol.ModifyCol(5, "80 Right"), oLvVol.ModifyCol(6, 170), oLvVol.ModifyCol(7, "90 Right"), oLvVol.ModifyCol(8, "90 Right")
        oLvVol.ModifyCol(9, "60 Right"), oLvVol.ModifyCol(10, 400), oLvVol.ModifyCol(11, 0)
        CMainWindow.oBtnLimit := oGui.Add("Button", "x20 y228 w170 h26")
        oLvFolders := oGui.Add("ListView", "x20 y262 w1060 h180 Checked Grid", ["", "", "", "", "", "", "", "#"])
        CMainWindow.oLvFolders := oLvFolders
        oLvFolders.ModifyCol(1, 120), oLvFolders.ModifyCol(2, 330), oLvFolders.ModifyCol(3, 180), oLvFolders.ModifyCol(4, "60 Right")
        oLvFolders.ModifyCol(5, "80 Right"), oLvFolders.ModifyCol(6, 160), oLvFolders.ModifyCol(7, 400), oLvFolders.ModifyCol(8, 0)
        CMainWindow.oBtnRecheck := oGui.Add("Button", "x20 y450 w160 h26")
        CMainWindow.oBtnRepair := oGui.Add("Button", "x186 y450 w230 h26")
        CMainWindow.oChkResetItems := oGui.Add("CheckBox", "x424 y452 w560 h22")
        CMainWindow.oChkResetItems.Value := CSettings.lResetItems ? 1 : 0
        CMainWindow.oTab.UseTab()

        ; bottom-right corner strip: "Restart as administrator" (red text: a button cannot have a text colour),
        ; then the language selector in the corner
        oGui.SetFont("s9 Bold cRed")
        CMainWindow.oBtnAdmin := oGui.Add("Text", "x770 y566 w210 h23 Border Center 0x200")   ; SS_CENTERIMAGE
        oGui.SetFont("s9 Norm cDefault")
        CMainWindow.oDdlLang := oGui.Add("DropDownList", "x986 y567 w100", ["English", "Português"])
        CMainWindow.oDdlLang.Value := CLang.sLang = "pt" ? 2 : 1
        CMainWindow.oBtnAdmin.Visible := !A_IsAdmin
        CMainWindow.oSb := oGui.Add("StatusBar")

        CMainWindow.oBtnRead.OnEvent("Click", (*) => CMainWindow.fOnRead())
        CMainWindow.oBtnStop.OnEvent("Click", (*) => (CBin.lCancel := true, CFileApi.lCancel := true))
        CMainWindow.oDdlVolume.OnEvent("Change", (*) => CMainWindow.fApplyView())
        CMainWindow.oDdlUser.OnEvent("Change", (*) => CMainWindow.fApplyView())
        CMainWindow.oEdSearch.OnEvent("Change", (*) => SetTimer(CMainWindow.foViewTimer(), -300))
        CMainWindow.oBtnAll.OnEvent("Click", (*) => CMainWindow.fCheckAll(true))
        CMainWindow.oBtnNone.OnEvent("Click", (*) => CMainWindow.fCheckAll(false))
        CMainWindow.oBtnDest.OnEvent("Click", (*) => CMainWindow.fOnBrowse())
        CMainWindow.oBtnRestoreTo.OnEvent("Click", (*) => CMainWindow.fOnRestore(false))
        CMainWindow.oBtnRestoreOrig.OnEvent("Click", (*) => CMainWindow.fOnRestore(true))
        CMainWindow.oBtnMove.OnEvent("Click", (*) => CMainWindow.fOnMove())
        CMainWindow.oBtnDelete.OnEvent("Click", (*) => CMainWindow.fOnDelete())
        CMainWindow.oBtnLimit.OnEvent("Click", (*) => CMainWindow.fOnSetLimit())
        CMainWindow.oBtnRecheck.OnEvent("Click", (*) => CMainWindow.fOnRecheck())
        CMainWindow.oBtnRepair.OnEvent("Click", (*) => CMainWindow.fOnRepair())
        CMainWindow.oBtnAdmin.OnEvent("Click", (*) => CMainWindow.fRelaunchAdmin())
        CMainWindow.oDdlLang.OnEvent("Change", (*) => CMainWindow.fOnLanguage())

        CMainWindow.sStatusKey := A_IsAdmin ? "sbReady" : "sbReadyUser"
        CMainWindow.fApplyTexts()
        CMainWindow.fFillFilters()
        CMainWindow.fUpdateButtons()
        oGui.Show("w1100 h620")
        fScheduleRepaint(oGui.Hwnd)   ; first paint after the window shows
        CStatusVersion.fSetup(CMainWindow.oSb)
    }

    ; Sets every text of the window in the current language.
    static fApplyTexts() {
        oGui := CMainWindow.oGui
        oGui.Title := CLang.fsText("appTitle") (A_IsAdmin ? " (admin)" : "")
        CMainWindow.oBtnRead.Text := CLang.fsText("btnRead")
        CMainWindow.oBtnStop.Text := CLang.fsText("btnStop")
        CMainWindow.oLblVolume.Text := CLang.fsText("lblVolume")
        CMainWindow.oLblUser.Text := CLang.fsText("lblUser")
        CMainWindow.oLblSearch.Text := CLang.fsText("lblSearch")
        ; Tab3 texts: replace the tab names
        CMainWindow.fSetTabText(0, CLang.fsText("tabItems"))
        CMainWindow.fSetTabText(1, CLang.fsText("tabVolumes"))
        for iIndex, sKey in ["colName", "colFolder", "colSize", "colDeleted", "colUser", "colVolume", "colType", "colStatus"]
            CMainWindow.oLv.ModifyCol(iIndex, , CLang.fsText(sKey))
        for iIndex, sKey in ["colVolume", "colVLabel", "colVFs", "colVTotal", "colVFree", "colVLimit", "colVMine", "colVAll", "colVItems", "colVNotes"]
            CMainWindow.oLvVol.ModifyCol(iIndex, , CLang.fsText(sKey))
        for iIndex, sKey in ["colVolume", "colFSid", "colUser", "colVItems", "colSize", "colFOwner", "colFPerm"]
            CMainWindow.oLvFolders.ModifyCol(iIndex, , CLang.fsText(sKey))
        CMainWindow.oBtnAll.Text := CLang.fsText("btnAll")
        CMainWindow.oBtnNone.Text := CLang.fsText("btnNone")
        CMainWindow.oLblDest.Text := CLang.fsText("lblDest")
        CMainWindow.oLblVolFolder.Text := CLang.fsText("lblVolFolder")
        iMode := CMainWindow.oDdlVolFolder.Value ? CMainWindow.oDdlVolFolder.Value : CSettings.iVolFolder
        CMainWindow.oDdlVolFolder.Delete()
        CMainWindow.oDdlVolFolder.Add([CLang.fsText("volFolderLabelLetter"), CLang.fsText("volFolderLetter"),
            CLang.fsText("volFolderLabel"), CLang.fsText("volFolderNone")])
        CMainWindow.oDdlVolFolder.Value := iMode
        CMainWindow.oChkKeep.Text := CLang.fsText("chkKeep")
        CMainWindow.oBtnRestoreTo.Text := CLang.fsText("btnRestoreTo")
        CMainWindow.oBtnRestoreOrig.Text := CLang.fsText("btnRestoreOrig")
        CMainWindow.oBtnMove.Text := CLang.fsText("btnMove")
        CMainWindow.oBtnDelete.Text := CLang.fsText("btnDelete")
        CMainWindow.oBtnLimit.Text := CLang.fsText("btnLimit")
        CMainWindow.oBtnRecheck.Text := CLang.fsText("btnRecheck")
        CMainWindow.oBtnRepair.Text := CLang.fsText("btnRepair")
        CMainWindow.oChkResetItems.Text := CLang.fsText("chkResetItems")
        CMainWindow.oBtnAdmin.Text := CLang.fsText("btnAdmin")
        if CMainWindow.sStatusKey != ""
            CMainWindow.fSetStatus(CLang.fsText(CMainWindow.sStatusKey), CMainWindow.sStatusKey)
        CMainWindow.fUpdateCount()
    }

    ; Renames a tab of the Tab3 control (TCM_SETITEMW).
    static fSetTabText(piIndex, psText) {
        oItem := Buffer(A_PtrSize = 8 ? 40 : 28, 0)
        NumPut("UInt", 1, oItem, 0)                               ; TCIF_TEXT
        NumPut("Ptr", StrPtr(psText), oItem, A_PtrSize = 8 ? 16 : 12)   ; pszText
        SendMessage(0x133D, piIndex, oItem, CMainWindow.oTab)     ; TCM_SETITEMW
    }

    static fSetStatus(psText, psKey := "") {
        CMainWindow.sStatusKey := psKey
        CMainWindow.oSb.SetText(" " psText)
    }

    static fOnSize(piMinMax, piWidth, piHeight) {
        if piMinMax = -1
            return
        iFootY := piHeight - 23 - 30
        iTabH := iFootY - 6 - CMainWindow.iTop
        CMainWindow.oTab.Move(, , piWidth - 20, iTabH)
        iInnerW := piWidth - 40
        iTabBottom := CMainWindow.iTop + iTabH
        ; search box takes the rest of the top row
        CMainWindow.oEdSearch.Move(, , Max(120, piWidth - 10 - 820))
        ; items tab
        iRow2 := iTabBottom - 36, iRow1 := iRow2 - 32, iRow0 := iRow1 - 34
        CMainWindow.oLv.Move(, , iInnerW, iRow0 - 6 - 72)
        CMainWindow.oBtnAll.Move(, iRow0), CMainWindow.oBtnNone.Move(, iRow0)
        CMainWindow.oLblCount.Move(, iRow0 + 6, iInnerW - 256)
        iRight := 20 + iInnerW
        CMainWindow.oBtnRestoreTo.Move(iRight - 150, iRow1)
        CMainWindow.oChkKeep.Move(iRight - 150 - 8 - 170, iRow1 + 2)
        CMainWindow.oDdlVolFolder.Move(iRight - 150 - 8 - 170 - 6 - 110, iRow1 + 1)
        CMainWindow.oLblVolFolder.Move(iRight - 150 - 8 - 170 - 6 - 110 - 4 - 100, iRow1 + 2)
        iBrowseX := iRight - 150 - 8 - 170 - 6 - 110 - 4 - 100 - 8 - 30
        CMainWindow.oBtnDest.Move(iBrowseX, iRow1)
        CMainWindow.oEdDest.Move(, iRow1 + 1, Max(80, iBrowseX - 4 - 104))
        CMainWindow.oLblDest.Move(, iRow1 + 2)
        CMainWindow.oBtnMove.Move(, iRow2), CMainWindow.oBtnDelete.Move(, iRow2)
        CMainWindow.oBtnRestoreOrig.Move(iRight - 220, iRow2)
        ; volumes tab
        iAvail := iTabBottom - 36 - 72 - 6
        iVolH := Max(80, Round((iAvail - 34) * 0.4))
        CMainWindow.oLvVol.Move(, , iInnerW, iVolH)
        CMainWindow.oBtnLimit.Move(, 72 + iVolH + 4)
        iFolderY := 72 + iVolH + 36
        CMainWindow.oLvFolders.Move(, iFolderY, iInnerW, Max(60, iTabBottom - 42 - iFolderY))
        CMainWindow.oBtnRecheck.Move(, iTabBottom - 36), CMainWindow.oBtnRepair.Move(, iTabBottom - 36)
        CMainWindow.oChkResetItems.Move(, iTabBottom - 34, Max(100, iInnerW - 404))
        ; footer: admin + language in the bottom-right corner
        iLangX := piWidth - 10 - 100
        CMainWindow.oDdlLang.Move(iLangX, iFootY + 1)
        CMainWindow.oBtnAdmin.Move(iLangX - 6 - 210, iFootY)
        CStatusVersion.fLayout(CMainWindow.oSb, piWidth)
    }

    static fOnClose() {
        if CMainWindow.lBusy {
            CBin.lCancel := true, CFileApi.lCancel := true
            return true
        }
        CMainWindow.fSaveSettings()
        ExitApp()
    }

    static fSaveSettings() {
        CSettings.sDest := CMainWindow.oEdDest.Value
        CSettings.iVolFolder := CMainWindow.oDdlVolFolder.Value
        CSettings.lKeep := CMainWindow.oChkKeep.Value ? true : false
        CSettings.lResetItems := CMainWindow.oChkResetItems.Value ? true : false
        CSettings.fSave()
    }

    ; "Restart as administrator": saves the settings and reopens the script through UAC.
    static fRelaunchAdmin() {
        CMainWindow.fSaveSettings()
        sCommand := A_IsCompiled ? CText.fsQuote(A_ScriptFullPath) : CText.fsQuote(A_AhkPath) " " CText.fsQuote(A_ScriptFullPath)
        try Run("*RunAs " sCommand " /read")
        catch {
            CMainWindow.fSetStatus(CLang.fsText("sbElevationCanceled"))
            return
        }
        ExitApp()
    }

    static fOnBrowse() {
        sPath := CFolderPicker.fsPick(CMainWindow.oGui, CMainWindow.oEdDest.Value, CLang.fsText("lblDest"))
        if sPath != ""
            CMainWindow.oEdDest.Value := sPath
    }

    static fOnLanguage() {
        CLang.sLang := CMainWindow.oDdlLang.Value = 2 ? "pt" : "en"
        CMainWindow.fApplyTexts()
        if CMainWindow.aItems.Length || CMainWindow.aVols.Length {
            ; texts computed at read time (permissions) are refreshed by checking again
            for oFolder in CMainWindow.aFolders
                if oFolder.lRead
                    CSecurity.fCheck(oFolder)
            CMainWindow.fFillFilters()
            CMainWindow.fApplyView()
            CMainWindow.fFillVolumes()
        }
    }

    static fSetBusy(plBusy) {
        CMainWindow.lBusy := plBusy
        for oCtrl in [CMainWindow.oDdlVolume, CMainWindow.oDdlUser, CMainWindow.oEdSearch, CMainWindow.oLv, CMainWindow.oLvVol,
            CMainWindow.oLvFolders, CMainWindow.oBtnAll, CMainWindow.oBtnNone, CMainWindow.oEdDest, CMainWindow.oBtnDest,
            CMainWindow.oDdlVolFolder, CMainWindow.oChkKeep, CMainWindow.oChkResetItems, CMainWindow.oDdlLang, CMainWindow.oBtnAdmin]
            oCtrl.Enabled := !plBusy
        CMainWindow.oBtnRead.Visible := !plBusy
        CMainWindow.oBtnStop.Visible := plBusy
        CMainWindow.fUpdateButtons()
    }

    ; Buttons are enabled only when they can run.
    static fUpdateButtons() {
        lIdle := !CMainWindow.lBusy
        lAny := CMainWindow.aView.Length > 0
        CMainWindow.oBtnRestoreTo.Enabled := lIdle && lAny
        CMainWindow.oBtnRestoreOrig.Enabled := lIdle && lAny
        CMainWindow.oBtnMove.Enabled := lIdle && lAny
        CMainWindow.oBtnDelete.Enabled := lIdle && lAny
        CMainWindow.oBtnLimit.Enabled := lIdle && CMainWindow.aVols.Length > 0
        CMainWindow.oBtnRecheck.Enabled := lIdle && CMainWindow.aFolders.Length > 0
        CMainWindow.oBtnRepair.Enabled := lIdle && CMainWindow.aFolders.Length > 0 && A_IsAdmin
        CMainWindow.oBtnRead.Enabled := lIdle
    }

    ; Reads every bin again.
    static fOnRead() {
        if CMainWindow.lBusy
            return
        CMainWindow.fSetBusy(true)
        CBin.lCancel := false
        oResult := CBin.foScan(ObjBindMethod(CMainWindow, "fShowReadProgress"))
        CMainWindow.aVols := oResult.aVols
        CMainWindow.aItems := oResult.aItems
        CMainWindow.aFolders := oResult.aFolders
        CMainWindow.fSetBusy(false)
        CMainWindow.fFillFilters()
        CMainWindow.fApplyView()
        CMainWindow.fFillVolumes()
        iBins := 0
        for oFolder in oResult.aFolders
            if oFolder.sSid != ""
                iBins += 1
        iVolsWithBin := 0
        for oVol in oResult.aVols
            if oVol.lHasBin
                iVolsWithBin += 1
        sText := CLang.fsText("sbRead", CLang.fsNumber(oResult.aItems.Length), CLang.fsNumber(iBins),
            CLang.fsNumber(iVolsWithBin), Round(oResult.iMs / 1000, 1))
        if oResult.iErrors
            sText .= CLang.fsText("sbReadErrors", CLang.fsNumber(oResult.iErrors))
        CMainWindow.fSetStatus(sText)
        CMainWindow.fUpdateButtons()
    }

    static fShowReadProgress(psWhere, piItems) {
        CMainWindow.fSetStatus(CLang.fsText("sbReading", psWhere, CLang.fsNumber(piItems)))
        Sleep(-1)
    }

    ; Volume and user filter lists, from what was read (choice kept when possible).
    static fFillFilters() {
        sVolKey := CMainWindow.oDdlVolume.Value > 1 && CMainWindow.aFilterVols.Length >= CMainWindow.oDdlVolume.Value - 1
            ? CMainWindow.aFilterVols[CMainWindow.oDdlVolume.Value - 1].sGuid : ""
        sSidKey := CMainWindow.oDdlUser.Value > 1 && CMainWindow.aFilterSids.Length >= CMainWindow.oDdlUser.Value - 1
            ? CMainWindow.aFilterSids[CMainWindow.oDdlUser.Value - 1] : ""
        CMainWindow.aFilterVols := []
        aNames := [CLang.fsText("allVolumes")], iVolChoice := 1
        for oVol in CMainWindow.aVols
            if oVol.lHasBin {
                CMainWindow.aFilterVols.Push(oVol), aNames.Push(oVol.sName)
                if oVol.sGuid = sVolKey
                    iVolChoice := aNames.Length
            }
        CMainWindow.oDdlVolume.Delete(), CMainWindow.oDdlVolume.Add(aNames), CMainWindow.oDdlVolume.Value := iVolChoice
        CMainWindow.aFilterSids := CMainWindow.faKnownSids(false)
        aNames := [CLang.fsText("allUsers")], iSidChoice := 1
        for sSid in CMainWindow.aFilterSids {
            aNames.Push(CSid.fsDisplay(sSid) "  " sSid)
            if sSid = sSidKey
                iSidChoice := aNames.Length
        }
        CMainWindow.oDdlUser.Delete(), CMainWindow.oDdlUser.Add(aNames), CMainWindow.oDdlUser.Value := iSidChoice
    }

    ; SIDs of the bin folders read (plProfiles: also the user profiles of this PC and the current user).
    static faKnownSids(plProfiles) {
        oSeen := Map(), aSids := []
        aSources := []
        for oFolder in CMainWindow.aFolders
            if oFolder.sSid != ""
                aSources.Push(oFolder.sSid)
        for oItem in CMainWindow.aItems
            aSources.Push(oItem.sSid)
        if plProfiles {
            aSources.Push(CSid.fsCurrent())
            for sSid in CSid.faProfiles()
                aSources.Push(StrUpper(sSid))
        }
        for sSid in aSources
            if sSid != "" && !oSeen.Has(sSid)
                oSeen[sSid] := true, aSids.Push(sSid)
        return aSids
    }

    ; One timer object for the search box, so typing restarts the same timer.
    static foViewTimer() {
        static oTimer := ObjBindMethod(CMainWindow, "fApplyView")
        return oTimer
    }

    ; Builds the list of shown items from the filters, sorts it and fills the list.
    static fApplyView() {
        oVolFilter := CMainWindow.oDdlVolume.Value > 1 ? CMainWindow.aFilterVols[CMainWindow.oDdlVolume.Value - 1] : ""
        sSidFilter := CMainWindow.oDdlUser.Value > 1 ? CMainWindow.aFilterSids[CMainWindow.oDdlUser.Value - 1] : ""
        sSearch := CText.fsFold(Trim(CMainWindow.oEdSearch.Value))
        aView := [], oAccounts := Map()
        for iIndex, oItem in CMainWindow.aItems {
            if !oItem.lHasI && !oItem.lHasR
                continue   ; restored / deleted
            if IsObject(oVolFilter) && oItem.oVol.sGuid != oVolFilter.sGuid
                continue
            if sSidFilter != "" && oItem.sSid != sSidFilter
                continue
            if sSearch != "" && !InStr(oItem.sFold, sSearch) {
                if !oAccounts.Has(oItem.sSid)
                    oAccounts[oItem.sSid] := CText.fsFold(CSid.fsAccount(oItem.sSid))
                if !InStr(oAccounts[oItem.sSid], sSearch)
                    continue
            }
            aView.Push(iIndex)
        }
        CMainWindow.aView := CMainWindow.faSorted(aView)
        CMainWindow.fFillList()
    }

    ; Sorts item indices by the current sort column.
    static faSorted(paView) {
        if paView.Length < 2
            return paView
        iCol := CMainWindow.iSortCol
        sLines := ""
        for iIndex in paView {
            oItem := CMainWindow.aItems[iIndex]
            switch iCol {
                case 1: sKey := CText.fsDisplay(StrLower(oItem.sName))
                case 2: sKey := CText.fsDisplay(StrLower(oItem.sOrigDir))
                case 3: sKey := Format("{:020}", Max(oItem.iSize, 0))
                case 4: sKey := Format("{:020}", oItem.iTime)
                case 5: sKey := StrLower(CSid.fsDisplay(oItem.sSid))
                case 6: sKey := StrLower(oItem.oVol.sName)
                case 7: sKey := oItem.lDir ? "1" : "0"
                default: sKey := oItem.sStatus
            }
            sLines .= StrReplace(StrReplace(sKey, "`t", " "), "`n", " ") "`t" iIndex "`n"
        }
        sLines := Sort(RTrim(sLines, "`n"), CMainWindow.lSortDesc ? "R" : "")
        aOut := []
        loop parse sLines, "`n"
            if A_LoopField != ""
                aOut.Push(Integer(SubStr(A_LoopField, InStr(A_LoopField, "`t", true, -1) + 1)))
        return aOut
    }

    static fOnColClick(piCol) {
        if piCol > 8
            return
        if piCol = CMainWindow.iSortCol
            CMainWindow.lSortDesc := !CMainWindow.lSortDesc
        else
            CMainWindow.iSortCol := piCol, CMainWindow.lSortDesc := piCol = 3 || piCol = 4
        CMainWindow.aView := CMainWindow.faSorted(CMainWindow.aView)
        CMainWindow.fFillList()
    }

    ; Fills the items list from aView (checks are kept for items still shown).
    static fFillList() {
        oLv := CMainWindow.oLv
        oChecked := Map(), iRow := 0
        while iRow := oLv.GetNext(iRow, "C")
            oChecked[Integer(oLv.GetText(iRow, 9))] := true
        CMainWindow.lFilling := true
        oLv.Opt("-Redraw")
        oLv.Delete()
        for iIndex in CMainWindow.aView {
            oItem := CMainWindow.aItems[iIndex]
            oLv.Add(oChecked.Has(iIndex) ? "Check" : "", CText.fsDisplay(oItem.sName), CText.fsDisplay(oItem.sOrigDir),
                CText.fsBytes(oItem.iSize), CText.fsFileTime(oItem.iTime), CSid.fsDisplay(oItem.sSid), oItem.oVol.sName,
                CLang.fsText(oItem.lHasR ? (oItem.lDir ? "typeDir" : "typeFile") : "typeUnknown"),
                CMainWindow.fsStatusText(oItem), iIndex)
        }
        oLv.Opt("+Redraw")
        CMainWindow.lFilling := false
        CMainWindow.fUpdateCount()
        CMainWindow.fUpdateButtons()
    }

    static fsStatusText(poItem) {
        sText := CLang.fsText(poItem.sStatus)
        if poItem.HasProp("sWhy") && poItem.sWhy != ""
            sText .= " (" poItem.sWhy ")"
        for sNote in poItem.aNotes
            sText .= ", " CLang.fsText(sNote)
        return sText
    }

    static fUpdateCount() {
        if !IsObject(CMainWindow.oLv)
            return
        iChecked := 0, iCheckedBytes := 0, iShownBytes := 0, iRow := 0
        for iIndex in CMainWindow.aView
            iShownBytes += Max(CMainWindow.aItems[iIndex].iSize, 0)
        while iRow := CMainWindow.oLv.GetNext(iRow, "C") {
            iChecked += 1
            iCheckedBytes += Max(CMainWindow.aItems[CMainWindow.fiItemOfRow(iRow)].iSize, 0)
        }
        CMainWindow.oLblCount.Text := CLang.fsText("lblCount", CLang.fsNumber(CMainWindow.aView.Length), CText.fsBytes(iShownBytes),
            CLang.fsNumber(iChecked), CText.fsBytes(iCheckedBytes))
    }

    static fiItemOfRow(piRow) => Integer(CMainWindow.oLv.GetText(piRow, 9))

    static fCheckAll(plCheck) {
        CMainWindow.lFilling := true
        CMainWindow.oLv.Modify(0, plCheck ? "Check" : "-Check")
        CMainWindow.lFilling := false
        CMainWindow.fUpdateCount()
    }

    static fCheckSelected(plCheck) {
        CMainWindow.lFilling := true
        iRow := 0
        while iRow := CMainWindow.oLv.GetNext(iRow)
            CMainWindow.oLv.Modify(iRow, plCheck ? "Check" : "-Check")
        CMainWindow.lFilling := false
        CMainWindow.fUpdateCount()
    }

    ; Indices (into aItems) of the checked rows.
    static faChecked() {
        aOut := [], iRow := 0
        while iRow := CMainWindow.oLv.GetNext(iRow, "C")
            aOut.Push(CMainWindow.fiItemOfRow(iRow))
        return aOut
    }

    static fShowMenu(piRow) {
        if CMainWindow.lBusy || !piRow
            return
        oItem := CMainWindow.aItems[CMainWindow.fiItemOfRow(piRow)]
        oMenu := Menu()
        oMenu.Add(CLang.fsText("menuDetails"), (*) => CMainWindow.fShowDetails(piRow))
        oMenu.Add(CLang.fsText("menuCopyOrig"), (*) => A_Clipboard := oItem.sOrig)
        oMenu.Add(CLang.fsText("menuCopyBin"), (*) => A_Clipboard := oItem.sRPath)
        oMenu.Add(CLang.fsText("menuOpenBin"), (*) => CMainWindow.fOpenBinFolder(oItem))
        if oItem.sOrig = ""
            oMenu.Disable(CLang.fsText("menuCopyOrig"))
        oMenu.Add()
        oMenu.Add(CLang.fsText("menuCheckSel"), (*) => CMainWindow.fCheckSelected(true))
        oMenu.Add(CLang.fsText("menuUncheckSel"), (*) => CMainWindow.fCheckSelected(false))
        oMenu.Show()
    }

    static fOpenBinFolder(poItem) {
        try Run('explorer.exe "' CFileApi.fsParent(poItem.sRPath) '"')
    }

    static fShowDetails(piRow) {
        if !piRow || CMainWindow.lBusy
            return
        oItem := CMainWindow.aItems[CMainWindow.fiItemOfRow(piRow)]
        sText := CLang.fsText("detailText", CText.fsDisplay(oItem.sName), CText.fsDisplay(oItem.sOrig), oItem.oVol.sName,
            CSid.fsDisplay(oItem.sSid), oItem.sSid, CText.fsFileTime(oItem.iTime), CLang.fsNumber(oItem.iSize),
            oItem.iVersion ? oItem.iVersion : "-", oItem.lHasI ? oItem.sIPath : "-", oItem.lHasR ? oItem.sRPath : "-",
            CMainWindow.fsStatusText(oItem))
        MsgBox(sText, CLang.fsText("appTitle"), "Iconi Owner" CMainWindow.oGui.Hwnd)
    }

    ; Runs an action on a list of items, with progress, Stop and a report.
    ;   pfAction(oItem) returns {iErr, sMsg?, sTo?}; psActKey = "actRestore"...
    static fRun(paItems, psActKey, psLogAction, pfAction) {
        CMainWindow.fSetBusy(true)
        CFileApi.lCancel := false, CFileApi.iCopyBase := 0
        sAct := CLang.fsText(psActKey)
        iTotalBytes := 0
        for oItem in paItems
            iTotalBytes += Max(oItem.iSize, 0)
        aLog := [], aFailed := [], iDone := 0, iLast := 0
        for iStep, oItem in paItems {
            if CFileApi.lCancel
                break
            CFileApi.pfProgress := (piBytes) => CMainWindow.fSetStatus(CLang.fsText("sbCopying", sAct, CLang.fsNumber(iStep),
                CLang.fsNumber(paItems.Length), CText.fsBytes(piBytes) " / " CText.fsBytes(iTotalBytes)))
            if A_TickCount - iLast > 200 {
                iLast := A_TickCount
                CMainWindow.fSetStatus(CLang.fsText("sbWorking", sAct, CLang.fsNumber(iStep), CLang.fsNumber(paItems.Length),
                    CText.fsDisplay(oItem.sName)))
                Sleep(-1)
            }
            sFrom := oItem.lHasR ? oItem.sRPath : oItem.sIPath, sOrig := oItem.sOrig
            oResult := pfAction.Call(oItem)
            sMsg := oResult.HasProp("sMsg") && oResult.sMsg != "" ? oResult.sMsg
                : (oResult.iErr ? CFileApi.fsErrorText(oResult.iErr) : "OK")
            if !oResult.iErr && oResult.HasProp("sSkipped") && oResult.sSkipped != ""
                sMsg := "OK; " CLang.fsText("errLink", oResult.sSkipped)
            aLog.Push([sOrig, sFrom, oResult.HasProp("sTo") ? oResult.sTo : "", sMsg])
            if oResult.iErr
                aFailed.Push(CText.fsDisplay(oItem.sOrig != "" ? oItem.sOrig : oItem.sName) "  —  " sMsg)
            else
                iDone += 1
        }
        CFileApi.pfProgress := ""
        CLog.fWrite(psLogAction, aLog)
        CMainWindow.fSetBusy(false)
        CMainWindow.fRecount()
        CMainWindow.fFillFilters()
        CMainWindow.fApplyView()
        CMainWindow.fFillVolumes()
        CMainWindow.fSetStatus(CLang.fsText("sbDone", sAct, CLang.fsNumber(iDone), CLang.fsNumber(aFailed.Length)))
        CMainWindow.fReport(CLang.fsText("reportDone", sAct, CLang.fsNumber(iDone)), aFailed)
    }

    ; Recomputes the per-volume and per-folder totals after items changed.
    static fRecount() {
        sMe := CSid.fsCurrent()
        for oVol in CMainWindow.aVols
            oVol.iItems := 0, oVol.iAllBytes := 0, oVol.iMyBytes := 0
        oFolders := Map(), oRoots := Map()
        for oFolder in CMainWindow.aFolders {
            if oFolder.sSid = ""
                oRoots[oFolder.oVol.sGuid] := true
            oFolder.iItems := 0, oFolder.iBytes := 0
            oFolders[oFolder.oVol.sGuid "|" oFolder.sSid] := oFolder
        }
        for oItem in CMainWindow.aItems {
            if !oItem.lHasI && !oItem.lHasR
                continue
            oVol := oItem.oVol
            oVol.iItems += 1, oVol.lHasBin := true
            sKey := oVol.sGuid "|" oItem.sSid
            if !oRoots.Has(oVol.sGuid) {   ; a bin created by a move
                oRoot := {oVol: oVol, sSid: "", sPath: CFileApi.fsJoin(oVol.sRoot, "$Recycle.Bin"), iItems: 0, iBytes: 0,
                    sOwner: "", sPerm: "", lPermOk: false, lRead: true}
                CSecurity.fCheck(oRoot)
                CMainWindow.aFolders.Push(oRoot), oRoots[oVol.sGuid] := true
            }
            if !oFolders.Has(sKey) {   ; a folder created by a move
                oFolder := {oVol: oVol, sSid: oItem.sSid, sPath: CFileApi.fsParent(oItem.sIPath), iItems: 0, iBytes: 0,
                    sOwner: "", sPerm: "", lPermOk: false, lRead: true}
                CSecurity.fCheck(oFolder)
                CMainWindow.aFolders.Push(oFolder), oFolders[sKey] := oFolder
            }
            oFolder := oFolders[sKey]
            oItem.oFolder := oFolder
            oFolder.iItems += 1
            if oItem.iSize > 0 {
                oFolder.iBytes += oItem.iSize, oVol.iAllBytes += oItem.iSize
                if oItem.sSid = sMe
                    oVol.iMyBytes += oItem.iSize
            }
        }
    }

    ; "Restore to folder" (plOriginal false) / "Restore to original location" (true).
    static fOnRestore(plOriginal) {
        if CMainWindow.lBusy
            return
        aIndices := CMainWindow.faChecked()
        if !aIndices.Length {
            MsgBox(CLang.fsText("noneChecked"), CLang.fsText("appTitle"), "Iconi Owner" CMainWindow.oGui.Hwnd)
            return
        }
        lKeep := CMainWindow.oChkKeep.Value ? true : false
        iMode := CMainWindow.oDdlVolFolder.Value
        if plOriginal {
            if MsgBox(CLang.fsText("confirmRestoreOrig", CLang.fsNumber(aIndices.Length)), CLang.fsText("appTitle"),
                "OKCancel Icon? Owner" CMainWindow.oGui.Hwnd) != "OK"
                return
            sDest := ""
        } else {
            sDest := CFileApi.fsFullPath(CMainWindow.oEdDest.Value)
            if sDest = "" {
                MsgBox(CLang.fsText("noDest"), CLang.fsText("appTitle"), "Icon! Owner" CMainWindow.oGui.Hwnd)
                return
            }
            CMainWindow.oEdDest.Value := sDest
            if MsgBox(CLang.fsText("confirmRestoreTo", CLang.fsText(lKeep ? "verbCopy" : "verbMove"), CLang.fsNumber(aIndices.Length), sDest),
                CLang.fsText("appTitle"), "OKCancel Icon? Owner" CMainWindow.oGui.Hwnd) != "OK"
                return
        }
        CMainWindow.fSaveSettings()
        aItems := []
        for iIndex in aIndices
            aItems.Push(CMainWindow.aItems[iIndex])
        fAction(poItem) {
            if plOriginal {
                if poItem.sOrig = ""
                    return {iErr: -1, sMsg: CLang.fsText("errOrigUnknown")}
                sTarget := poItem.sOrig
            } else
                sTarget := CBin.fsRestorePath(poItem, sDest, iMode)
            oResult := CBin.foRestore(poItem, sTarget, lKeep)
            oResult.sTo := oResult.sTarget
            return oResult
        }
        CMainWindow.fRun(aItems, "actRestore", lKeep ? "restore-copy" : (plOriginal ? "restore-original" : "restore"), fAction)
    }

    ; "Move to another bin…".
    static fOnMove() {
        if CMainWindow.lBusy
            return
        aIndices := CMainWindow.faChecked()
        if !aIndices.Length {
            MsgBox(CLang.fsText("noneChecked"), CLang.fsText("appTitle"), "Iconi Owner" CMainWindow.oGui.Hwnd)
            return
        }
        aVols := []
        for oVol in CMainWindow.aVols
            if oVol.sFs != ""
                aVols.Push(oVol)
        oChoice := CMoveDialog.foShow(CMainWindow.oGui, aVols, CMainWindow.faKnownSids(true))
        if !IsObject(oChoice)
            return
        CSettings.lRewrite := oChoice.lRewrite
        CMainWindow.fSaveSettings()
        aItems := []
        for iIndex in aIndices
            aItems.Push(CMainWindow.aItems[iIndex])
        fAction(poItem) {
            oVol := IsObject(oChoice.oVol) ? oChoice.oVol : poItem.oVol
            sSid := oChoice.sSid != "" ? oChoice.sSid : poItem.sSid
            iErr := CBin.fiMoveToBin(poItem, oVol, sSid, oChoice.lRewrite)
            if iErr = -2
                return {iErr: -2, sMsg: CLang.fsText("errSame")}
            return {iErr: iErr, sTo: iErr ? "" : (poItem.lHasR ? poItem.sRPath : poItem.sIPath)}
        }
        CMainWindow.fRun(aItems, "actMove", "move", fAction)
    }

    ; "Delete permanently…".
    static fOnDelete() {
        if CMainWindow.lBusy
            return
        aIndices := CMainWindow.faChecked()
        if !aIndices.Length {
            MsgBox(CLang.fsText("noneChecked"), CLang.fsText("appTitle"), "Iconi Owner" CMainWindow.oGui.Hwnd)
            return
        }
        aItems := [], iBytes := 0
        for iIndex in aIndices
            aItems.Push(CMainWindow.aItems[iIndex]), iBytes += Max(CMainWindow.aItems[iIndex].iSize, 0)
        if MsgBox(CLang.fsText("confirmDelete", CLang.fsNumber(aItems.Length), CText.fsBytes(iBytes)), CLang.fsText("appTitle"),
            "OKCancel Icon! Default2 Owner" CMainWindow.oGui.Hwnd) != "OK"
            return
        CMainWindow.fRun(aItems, "actDelete", "delete", (poItem) => ({iErr: CBin.fiDelete(poItem)}))
    }

    ; Fills the volumes list and the bin folders list.
    static fFillVolumes() {
        oLv := CMainWindow.oLvVol
        iSelected := oLv.GetNext()
        oLv.Opt("-Redraw")
        oLv.Delete()
        for iIndex, oVol in CMainWindow.aVols {
            oLimit := oVol.HasProp("oLimit") ? oVol.oLimit : CVolumes.foLimit(oVol)
            oVol.oLimit := oLimit
            iLimitBytes := -1
            if oLimit.iPolicyPct >= 0 {
                sLimit := CLang.fsText("limitPolicy", oLimit.iPolicyPct)
                iLimitBytes := oVol.iTotal * oLimit.iPolicyPct // 100
            } else if oLimit.iLimitMb >= 0 {
                iLimitBytes := oLimit.iLimitMb * 1048576
                sLimit := CLang.fsText("limitValue", CText.fsBytes(iLimitBytes),
                    oVol.iTotal ? Round(iLimitBytes * 100 / oVol.iTotal, 1) : "?")
            } else
                sLimit := CLang.fsText("limitNotSet")
            aNotes := []
            if !oVol.HasProp("lHasBin") || !oVol.lHasBin
                aNotes.Push(CLang.fsText("noteNoBin"))
            if oLimit.lNuke
                aNotes.Push(CLang.fsText("noteNuke"))
            if iLimitBytes > 0 && oVol.HasProp("iMyBytes") && oVol.iMyBytes > iLimitBytes * 0.8
                aNotes.Push(CLang.fsText("noteFull", Round(oVol.iMyBytes * 100 / iLimitBytes)))
            if iLimitBytes >= 0 && oVol.iTotal && iLimitBytes < oVol.iTotal * 0.02
                aNotes.Push(CLang.fsText("noteSmall", CText.fsBytes(iLimitBytes)))
            if !oVol.lAcl
                aNotes.Push(CLang.fsText("noteNoAcl"))
            if oVol.iType = 2
                aNotes.Push(CLang.fsText("noteRemovable"))
            if oVol.HasProp("lXp") && oVol.lXp
                aNotes.Push(CLang.fsText("noteXp"))
            sNotes := ""
            for sNote in aNotes
                sNotes .= (sNotes = "" ? "" : "; ") sNote
            oLv.Add(iIndex = iSelected ? "Select" : "", oVol.sName, oVol.sLabel, oVol.sFs, CText.fsBytes(oVol.iTotal),
                CText.fsBytes(oVol.iFree), sLimit, CText.fsBytes(oVol.HasProp("iMyBytes") ? oVol.iMyBytes : 0),
                CText.fsBytes(oVol.HasProp("iAllBytes") ? oVol.iAllBytes : 0),
                CLang.fsNumber(oVol.HasProp("iItems") ? oVol.iItems : 0), sNotes, iIndex)
        }
        oLv.Opt("+Redraw")

        oLvF := CMainWindow.oLvFolders
        oChecked := Map(), iRow := 0
        while iRow := oLvF.GetNext(iRow, "C")
            oChecked[Integer(oLvF.GetText(iRow, 8))] := true
        oLvF.Opt("-Redraw")
        oLvF.Delete()
        for iIndex, oFolder in CMainWindow.aFolders {
            lRoot := oFolder.sSid = ""
            sOwner := oFolder.sOwner = "" ? "" : (CSid.fsAccount(oFolder.sOwner) != "" ? CSid.fsAccount(oFolder.sOwner) : oFolder.sOwner)
            oLvF.Add(oChecked.Has(iIndex) ? "Check" : "", oFolder.oVol.sName, lRoot ? CLang.fsText("rootFolder") : oFolder.sSid,
                lRoot ? "" : CSid.fsDisplay(oFolder.sSid), lRoot ? "" : CLang.fsNumber(oFolder.iItems),
                lRoot ? "" : CText.fsBytes(oFolder.iBytes), sOwner, oFolder.sPerm, iIndex)
        }
        oLvF.Opt("+Redraw")
        CMainWindow.fUpdateButtons()
    }

    ; "Check permissions": checks every bin folder again.
    static fOnRecheck() {
        if CMainWindow.lBusy
            return
        for oFolder in CMainWindow.aFolders
            CSecurity.fCheck(oFolder)
        CMainWindow.fFillVolumes()
    }

    ; "Repair permissions of checked".
    static fOnRepair() {
        if CMainWindow.lBusy
            return
        if !A_IsAdmin {
            MsgBox(CLang.fsText("repairNeedsAdmin"), CLang.fsText("appTitle"), "Icon! Owner" CMainWindow.oGui.Hwnd)
            return
        }
        aFolders := [], iRow := 0
        while iRow := CMainWindow.oLvFolders.GetNext(iRow, "C")
            aFolders.Push(CMainWindow.aFolders[Integer(CMainWindow.oLvFolders.GetText(iRow, 8))])
        if !aFolders.Length {
            MsgBox(CLang.fsText("noneChecked"), CLang.fsText("appTitle"), "Iconi Owner" CMainWindow.oGui.Hwnd)
            return
        }
        lTree := CMainWindow.oChkResetItems.Value ? true : false
        if MsgBox(CLang.fsText("confirmRepair", CLang.fsNumber(aFolders.Length), lTree ? CLang.fsText("confirmRepairItems") : ""),
            CLang.fsText("appTitle"), "OKCancel Icon? Owner" CMainWindow.oGui.Hwnd) != "OK"
            return
        CMainWindow.fSaveSettings()
        CMainWindow.fSetBusy(true)
        aLog := [], aFailed := [], iDone := 0
        sAct := CLang.fsText("actRepair")
        for iStep, oFolder in aFolders {
            CMainWindow.fSetStatus(CLang.fsText("sbWorking", sAct, iStep, aFolders.Length, oFolder.sPath))
            Sleep(-1)
            if !oFolder.oVol.lAcl {
                iErr := 0
            } else if oFolder.sSid = "" {
                iErr := CSecurity.fiApply(oFolder.sPath, CSecurity.sRootSddl, false)
            } else {
                iErr := CSecurity.fiApply(oFolder.sPath, CSecurity.fsUserSddl(oFolder.sSid), lTree)
            }
            iAttr := oFolder.sSid = "" ? CFileApi.fiAttributes(oFolder.sPath) : -1   ; the root is hidden + system
            if iAttr != -1
                DllCall("SetFileAttributesW", "WStr", CFileApi.fsLongPath(oFolder.sPath), "UInt", (iAttr | 0x6) & 0xFFFF)
            sMsg := iErr ? CFileApi.fsErrorText(iErr) : "OK"
            aLog.Push(["", oFolder.sPath, oFolder.sSid = "" ? "root" : oFolder.sSid (lTree ? " +items" : ""), sMsg])
            if iErr
                aFailed.Push(oFolder.sPath "  —  " sMsg)
            else
                iDone += 1
            CSecurity.fCheck(oFolder)
        }
        CLog.fWrite("repair-permissions", aLog)
        CMainWindow.fSetBusy(false)
        CMainWindow.fFillVolumes()
        CMainWindow.fSetStatus(CLang.fsText("sbDone", sAct, CLang.fsNumber(iDone), CLang.fsNumber(aFailed.Length)))
        CMainWindow.fReport(CLang.fsText("reportDone", sAct, CLang.fsNumber(iDone)), aFailed)
    }

    ; "Set size limit…" for the selected volume.
    static fOnSetLimit() {
        iRow := CMainWindow.oLvVol.GetNext()
        if !iRow {
            MsgBox(CLang.fsText("selectVolume"), CLang.fsText("appTitle"), "Iconi Owner" CMainWindow.oGui.Hwnd)
            return
        }
        oVol := CMainWindow.aVols[Integer(CMainWindow.oLvVol.GetText(iRow, 11))]
        sCurrent := oVol.oLimit.iLimitMb >= 0 ? String(oVol.oLimit.iLimitMb) : ""
        loop {
            CMainWindow.oGui.Opt("+OwnDialogs")
            oAnswer := InputBox(CLang.fsText("limitPrompt", oVol.sName, CText.fsBytes(oVol.iTotal)), CLang.fsText("appTitle"), "w440 h160", sCurrent)
            if oAnswer.Result != "OK"
                return
            sText := Trim(StrReplace(StrReplace(oAnswer.Value, ".", ""), ",", ""))
            iMb := -1
            if SubStr(sText, -1) = "%" {
                sNumber := Trim(SubStr(sText, 1, -1))
                if IsInteger(sNumber) && Integer(sNumber) >= 1 && Integer(sNumber) <= 100
                    iMb := oVol.iTotal * Integer(sNumber) // 100 // 1048576
            } else if IsInteger(sText) && Integer(sText) >= 0
                iMb := Integer(sText)
            if iMb >= 0 && iMb <= 0xFFFFFFFF
                break
            MsgBox(CLang.fsText("limitInvalid"), CLang.fsText("appTitle"), "Icon! Owner" CMainWindow.oGui.Hwnd)
        }
        if CVolumes.flSetLimit(oVol, iMb) {
            oVol.oLimit := CVolumes.foLimit(oVol)
            CLog.fWrite("set-limit", [["", oVol.sName, iMb " MB", "OK"]])
            CMainWindow.fSetStatus(CLang.fsText("limitSaved", oVol.sName, CText.fsBytes(iMb * 1048576)))
        }
        CMainWindow.fFillVolumes()
    }

    ; Message box with a summary and the first failures.
    static fReport(psSummary, paFailed) {
        sText := psSummary
        if paFailed.Length {
            sText .= "`n`n" CLang.fsText("reportFailed", CLang.fsNumber(paFailed.Length)) "`n"
            for sLine in paFailed {
                if A_Index > 15 {
                    sText .= CLang.fsText("andMore", CLang.fsNumber(paFailed.Length - 15)) "`n"
                    break
                }
                sText .= "• " sLine "`n"
            }
        }
        MsgBox(sText, CLang.fsText("appTitle"), (paFailed.Length ? "Icon!" : "Iconi") " Owner" CMainWindow.oGui.Hwnd)
    }
}

; ===========================================================================
;  CStatusVersion — version number in the last part of the status bar
; ===========================================================================
; Right-aligned version number. Over its text: tooltip "name version — date"; a click there copies the
; same text. The size grip (bottom-right corner) never counts.
class CStatusVersion {
    static oSb := ""

    static fsInfo() => sAppName " " sAppVersion " — " sAppDate

    ; Hooks the status bar (call once, after the window is shown).
    static fSetup(poStatusBar) {
        CStatusVersion.oSb := poStatusBar
        poStatusBar.OnEvent("Click", (poCtrl, piPart) => CStatusVersion.fOnClick(piPart))
        OnMessage(0x200, (pwParam, plParam, piMsg, phWnd) => (phWnd = CStatusVersion.oSb.Hwnd ? CStatusVersion.fUpdateTip() : ""))   ; WM_MOUSEMOVE
    }

    ; Sizes the parts: the version part is as wide as its text; the size grip gets its own empty part.
    static fLayout(poStatusBar, piWidth) {
        CStatusVersion.oSb := poStatusBar
        fScale := A_ScreenDPI / 96
        iVersion := Round((CStatusVersion.fiTextWidth(sAppVersion) + 16) / fScale)
        iGrip := Round((DllCall("GetSystemMetrics", "Int", 2) + 4) / fScale)   ; SM_CXVSCROLL: the size grip
        ; three parts: status text, version, an empty part under the size grip (so the grip never hides the version)
        poStatusBar.SetParts(Max(50, piWidth - iVersion - iGrip), iVersion)
        poStatusBar.SetText("`t`t" sAppVersion, 2)   ; two tabs = right-aligned
    }

    ; Width in pixels of a text in the status bar's font.
    static fiTextWidth(psText) {
        hWnd := CStatusVersion.oSb.Hwnd
        hFont := SendMessage(0x31, 0, 0, hWnd)   ; WM_GETFONT
        hDC := DllCall("GetDC", "Ptr", hWnd, "Ptr")
        hOld := DllCall("SelectObject", "Ptr", hDC, "Ptr", hFont, "Ptr")
        oSize := Buffer(8, 0)
        DllCall("GetTextExtentPoint32W", "Ptr", hDC, "Str", psText, "Int", StrLen(psText), "Ptr", oSize)
        DllCall("SelectObject", "Ptr", hDC, "Ptr", hOld)
        DllCall("ReleaseDC", "Ptr", hWnd, "Ptr", hDC)
        return NumGet(oSize, 0, "Int")
    }

    ; True when the mouse pointer is over the version text itself.
    static flOverText() {
        hWnd := CStatusVersion.oSb.Hwnd
        oPoint := Buffer(8, 0)
        DllCall("GetCursorPos", "Ptr", oPoint)
        if (DllCall("WindowFromPoint", "Int64", NumGet(oPoint, 0, "Int64"), "Ptr") != hWnd)
            return false
        DllCall("ScreenToClient", "Ptr", hWnd, "Ptr", oPoint)
        iX := NumGet(oPoint, 0, "Int"), iY := NumGet(oPoint, 4, "Int")
        oRect := Buffer(16, 0)
        DllCall("GetClientRect", "Ptr", hWnd, "Ptr", oRect)
        iGripLeft := NumGet(oRect, 8, "Int") - DllCall("GetSystemMetrics", "Int", 2)
        if !SendMessage(0x40A, 1, oRect, hWnd)   ; SB_GETRECT, part 2 (0-based 1)
            return false
        iRight := Min(NumGet(oRect, 8, "Int"), iGripLeft) - 2
        iLeft := iRight - CStatusVersion.fiTextWidth(sAppVersion) - 6
        return iX >= iLeft && iX < iRight && iY >= NumGet(oRect, 4, "Int") && iY < NumGet(oRect, 12, "Int")
    }

    ; Shows or hides the version tooltip; while shown, a timer hides it once the pointer leaves the text.
    static fUpdateTip(*) {
        static lShown := false, oTimer := ""
        if !IsObject(oTimer)
            oTimer := ObjBindMethod(CStatusVersion, "fUpdateTip")
        lOver := CStatusVersion.flOverText()
        if (lOver && !lShown)
            ToolTip(CStatusVersion.fsInfo(), , , 19)
        else if (!lOver && lShown)
            ToolTip(, , , 19)
        lShown := lOver
        SetTimer(oTimer, lOver ? 200 : 0)
    }

    ; Status bar click: copies the version text when the click is over it.
    static fOnClick(piPart) {
        if (piPart != 2 || !CStatusVersion.flOverText())
            return
        A_Clipboard := CStatusVersion.fsInfo()
        ToolTip(CStatusVersion.fsInfo() "  ✓ " CLang.fsText("versionCopied"), , , 19)
    }
}

; ===========================================================================
;  Start (last line: every class above is initialized by now)
; ===========================================================================
fStart() {
    CSettings.fLoad()
    CPrivilege.fEnable()
    CMainWindow.fCreate()
    ; read at once when restarted as administrator, or when /read is given
    for sArg in A_Args
        if sArg = "/read" {
            CMainWindow.fOnRead()
            break
        }
}

fStart()
