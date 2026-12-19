#Requires AutoHotkey v2.0 64-bit
#SingleInstance Off   ; several windows may be open; the indexing jobs are copies of this script
#NoTrayIcon      ; a window tool: open, browse, close
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon MboxBrowser.ico
; =============================================================================
;  MboxBrowser — opens an mbox file (made for Gmail's Google Takeout backup,
;  works with any mbox), shows its Gmail labels as a folder tree and the
;  e-mails of the selected folder as a list, finds the newest and the oldest
;  e-mail, and writes three companion files next to the mbox: an SQLite
;  index, a text summary and a checksum sidecar. Can set the dates of those
;  files (created = oldest e-mail, modified = newest) and export e-mails as
;  .eml files. The mbox itself is only read, never changed (except its
;  created/modified dates, and only when you ask).
;
;  Version 1.2.3 — 2026-12-19
;    1.2.3: the window repaints itself (frame and every control) a moment
;           after each resize, maximize or restore, and once after it first
;           shows: buttons and labels no longer keep leftover fragments of
;           what was there before (seen mostly over Remote Desktop). Only
;           this window is repainted, never the whole screen.
;    1.2.2: progress on the taskbar button (green bar, like Explorer's copy
;           or FreeFileSync) while indexing, writing the checksum sidecar
;           and exporting .eml files; moving stripes while the index parts
;           are joined; cleared when the task ends or is canceled.
;    1.2.1: the window sometimes opened not maximized (the first ShowWindow
;           of a process may take the show mode of whoever started it), or
;           maximized with the controls still at the startup size until a
;           manual resize. It is now maximized for sure once shown and the
;           layout is applied again from the real client size (at once and
;           200 ms later), then the whole window is repainted (the lists
;           of the footer left images of themselves over the buttons).
;           Nothing about the window is saved in the INI.
;    1.2.0: labels Gmail sets by itself are kept apart from the user's
;           labels, in a "Gmail organization" folder of All mail (Inbox,
;           Starred and Sent stay at the top): Important, Chat, Archived,
;           Opened, Unread, Spam (Drafts, Trash when present); then an
;           "Automatically categorized" folder with Gmail's categories
;           ("Category Updates" shown as "Updates", …); then the keywords
;           IMAP mail programs leave (IMAP_NonJunk, IMAP_Junk, …) in a row.
;           Folders are sorted with numbers by value, like Gmail ("9. X"
;           before "10. X"), in the tree and in the summary; names that
;           start with a symbol (arrows, emoji…) come after all the others,
;           as in Gmail. The load log of 1.1.1 is off unless MboxBrowser.ini
;           has LoadLog=1 (the loading steps still show in the status bar).
;           Only the tree changes: the index is the same as 1.1.1's.
;    1.1.1: fixes the hang after indexing and when opening an mbox whose
;           index already exists: the count of e-mails without a label
;           compared every e-mail with the whole e-mail/label table (no
;           index for that lookup), so a real Takeout with many e-mails
;           took hours. It now reads the e-mail's own label column. Each
;           loading step (check, open, folders, tree, list) is shown in the
;           status bar and written with its time to MboxBrowser-load.log
;           beside the script (temporary, to find slow steps; %TEMP% if
;           the script folder cannot be written). New /opentest mode:
;           opens an existing index without rebuilding it and reports the
;           time of each step. Labels with accents were split inside the
;           encoded text Gmail writes (=?UTF-8?Q?Archived,Unread,10._Servi=
;           C3=A7os?=) and showed as "=?UTF-8?Q?…" folders: the list is now
;           decoded before being split; indexes made by 1.0.0/1.1.0 are
;           built again once (index schema 2). With a narrow window the
;           buttons of the footer move one row up instead of lying under
;           the lists. A zero byte inside an e-mail (an RTF body in a real
;           Takeout) hid the "From " lines after it in the same 8 MiB block,
;           so 1 job joined 8 e-mails into one while 4 jobs did not; zero
;           bytes are now read as byte 1 and 1 and 4 jobs give the same index.
;    1.1.0: indexing many times faster: 1.0.0 copied the 16 MB text block it
;           was reading for every e-mail (AutoHotkey copies a string passed
;           to a function); the block is now handed over by reference. New
;           "Jobs" selector in the footer (left of the checksum algorithm):
;           the mbox is cut in that many equal parts, indexed at the same
;           time by copies of this script (/indexpart), then joined. An
;           e-mail cut by a boundary is skipped by the job of the next part
;           and finished by the job of the part before (it reads past its
;           end up to the next "From " line), so none is lost or doubled.
;           Files under 32 MiB always use one job. While indexing, the
;           status bar shows percent, bytes read, e-mails, elapsed time,
;           MiB/s, e-mails/s and the estimated time left (all jobs summed).
;    1.0.0: first version.
;
;  How to use:
;    Open an .mbox file ("…" button, drag and drop it on the window, or give
;    it on the command line). The first time, the file is read from start to
;    end (streaming: files of many GB are fine) and an index is written next
;    to it, "<name>.mbox.db" (SQLite). The next time, the index is used at
;    once. The index is checked against the mbox (size and the bytes at its
;    start and end); when they do not match, you are asked to rebuild it.
;
;  The window:
;    * Left: the folder tree. The root, "All mail", holds every e-mail and is
;      the only node that counts everything: e-mails, folders and subfolders,
;      bytes. Every other node is a Gmail label (header X-Gmail-Labels; a
;      label "A/B" is subfolder B inside A) and counts only the e-mails that
;      carry that label itself, never those of its subfolders. E-mails
;      without any label go to "(no label)". The size is the e-mail's bytes
;      as they are in the mbox (attachments stay in their Base64 text).
;    * Right: the e-mails of the selected node: Sender, Recipient, Subject,
;      Date, Size, Delivered to (Delivered-To; with "→" the X-Forwarded-To of
;      an e-mail Gmail forwarded) and Labels (the other labels of the
;      e-mail). The check boxes above the list hide or show columns (only in
;      this window, not saved). A click on a column header sorts by it.
;    * Status bar: for the selected node, e-mails directly in it, direct
;      subfolders, bytes, newest and oldest e-mail; for "All mail", the
;      totals. Script version at the right (tooltip, click to copy).
;    * Footer, right to left: language, number format, byte units, checksum
;      algorithm, indexing jobs (remembered in MboxBrowser.ini with the last
;      file).
;
;  Dates: read from the "Date:" header with its time zone; when it is
;  missing or unreadable, from the newest "Received:" header; then from the
;  mbox "From " line. Shown in this computer's local time (with the daylight
;  saving rules of each date), as YYYY-MM-DD HH:MM:SS. The index keeps the
;  date text as it is in the e-mail (plus the UTC time used to sort).
;
;  Files written next to "<name>.mbox" (buttons under the list):
;    <name>.mbox.db           SQLite index (written once, when opening).
;    <name>.mbox.summary.txt  the folder tree as text: per folder its
;                             e-mails, bytes, oldest and newest e-mail; the
;                             totals only on the root line. In the language
;                             of the window when it was written.
;    <name>.mbox.<algorithm>  checksum sidecar (sha256, md5, blake3, sfv…)
;                             with three lines: the mbox, the index and the
;                             summary (a missing summary is written first).
;    "Set file dates": created = oldest e-mail, modified = newest e-mail, on
;    the mbox and on the three files above (the ones that exist).
;
;  Export .eml: the selected e-mails (or, when none is selected, all the
;  e-mails of the folder) to a folder you choose, one file each, named
;  "YYYYMMDD_HHMMSS Subject.eml" (local time of the e-mail's date;
;  characters Windows forbids in names become look-alikes: ＜ ＞ ： ＂ ⧸ ⧹ ｜
;  ？ ＊). Each file gets the e-mail's date as created and modified date.
;  mbox ">From " escaping is undone.
;
;  Needs: Windows 10 or later (SQLite comes with Windows as winsqlite3.dll;
;  a sqlite3.dll (64-bit) next to the script is used instead when present).
;
;  Command line: MboxBrowser.ahk [file.mbox]
;                MboxBrowser.ahk /indexpart file.mbox start stop part.db
;                (an indexing job, started by the window; no window)
;                MboxBrowser.ahk /selftest file.mbox report.txt [jobs]  (no window:
;                builds the index, writes the summary, the SHA-256 sidecar
;                and a report; used to test the parser).
;
;  Code layout:
;    CLang          - interface texts (English / Portuguese).
;    CFormat        - numbers, byte sizes, local dates.
;    CFiles         - long paths, file times, small file helpers.
;    CSqlite, CSqliteStmt - SQLite through winsqlite3.dll.
;    CMailText      - header decoding (RFC 2047, charsets), dates, labels.
;    CMboxParser    - streaming mbox reader.
;    CMboxIndex     - the .db index: build, check, folders, rows.
;    CSummary       - <name>.mbox.summary.txt.
;    CChecksum      - checksum sidecar (same algorithms as ChecksumSidecars).
;    CEmlExport     - .eml export.
;    CFolderPicker  - folder picker (field's folder selected, or This PC).
;    CSettings      - MboxBrowser.ini.
;    CMainWindow    - the window.
;    CTaskbarProgress - progress on the taskbar button (ITaskbarList3).
;    CStatusVersion - version in the status bar (tooltip, click to copy).
;    Hash engine    - flat functions copied from ArchiveRepacker 1.4.17.
; =============================================================================

sAppName := "MboxBrowser"
sAppVersion := "1.2.3"        ; keep in step with the "Version" line of the header
sAppDate := "2026-12-19"

; Hash algorithms (same set and engines as ChecksumSidecars / ArchiveRepacker).
oAlgorithms := Map(
    "CRC32", {iHexLength: 8, sEngine: "crc32", sCngId: "", iCodeOp: 0, iRate: 0, sExtension: "sfv", sDisplay: "CRC-32 (.sfv)"},
    "MD5", {iHexLength: 32, sEngine: "cng", sCngId: "MD5", iCodeOp: 0, iRate: 0, sExtension: "md5", sDisplay: "MD5"},
    "SHA1", {iHexLength: 40, sEngine: "cng", sCngId: "SHA1", iCodeOp: 0, iRate: 0, sExtension: "sha1", sDisplay: "SHA-1"},
    "SHA256", {iHexLength: 64, sEngine: "cng", sCngId: "SHA256", iCodeOp: 0, iRate: 0, sExtension: "sha256", sDisplay: "SHA-256"},
    "SHA512", {iHexLength: 128, sEngine: "cng", sCngId: "SHA512", iCodeOp: 0, iRate: 0, sExtension: "sha512", sDisplay: "SHA-512"},
    "SHA3-256", {iHexLength: 64, sEngine: "code", sCngId: "", iCodeOp: 7, iRate: 136, sExtension: "sha3-256", sDisplay: "SHA3-256"},
    "SHA3-512", {iHexLength: 128, sEngine: "code", sCngId: "", iCodeOp: 7, iRate: 72, sExtension: "sha3-512", sDisplay: "SHA3-512"},
    "BLAKE3", {iHexLength: 64, sEngine: "code", sCngId: "", iCodeOp: 0, iRate: 0, sExtension: "blake3", sDisplay: "BLAKE3"},
    "XXH3", {iHexLength: 16, sEngine: "code", sCngId: "", iCodeOp: 3, iRate: 0, sExtension: "xxh3", sDisplay: "XXH3-64"},
    "XXH128", {iHexLength: 32, sEngine: "code", sCngId: "", iCodeOp: 3, iRate: 0, sExtension: "xxh128", sDisplay: "XXH3-128"}
)
aAlgorithmOrder := ["CRC32", "MD5", "SHA1", "SHA256", "SHA512", "SHA3-256", "SHA3-512", "BLAKE3", "XXH3", "XXH128"]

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
        "appTitle", ["Mbox Browser", "Navegador de mbox"],
        "lblFile", ["Mbox file:", "Arquivo mbox:"],
        "btnOpen", ["&Open", "&Abrir"],
        "btnCancel", ["&Cancel", "&Cancelar"],
        "lblColumns", ["Columns:", "Colunas:"],
        "colSender", ["Sender", "Remetente"],
        "colRecipient", ["Recipient", "Destinatário"],
        "colSubject", ["Subject", "Assunto"],
        "colDate", ["Date", "Data"],
        "colSize", ["Size", "Tamanho"],
        "colDelivered", ["Delivered to", "Entregue para"],
        "colLabels", ["Labels", "Labels"],
        "btnSummary", ["Write &summary", "Gravar &sumário"],
        "btnChecksum", ["Write chec&ksum sidecar", "Gravar sidecar de chec&ksum"],
        "btnDates", ["Set file &dates", "Ajustar &datas dos arquivos"],
        "btnExport", ["&Export .eml…", "&Exportar .eml…"],
        "unitsBinary", ["Binary: KiB, MiB, GiB", "Binário: KiB, MiB, GiB"],
        "unitsSI", ["SI: kB, MB, GB", "SI: kB, MB, GB"],
        "numbersEU", ["1.234,56 (EU)", "1.234,56 (UE)"],
        "numbersUS", ["1,234.56 (US)", "1,234.56 (EUA)"],
        "versionCopied", ["copied", "copiado"],
        "tipChecksum", ["Algorithm of the checksum sidecar", "Algoritmo do sidecar de checksum"],
        "tipDates", ["Created = oldest e-mail, modified = newest e-mail, on the mbox, the index, the summary and the sidecar",
            "Criação = e-mail mais antigo, modificação = mais novo, no mbox, no índice, no sumário e no sidecar"],
        "rootName", ["All mail", "Todos os e-mails"],
        "groupGmail", ["Gmail organization", "Organização do Gmail"],
        "groupCategories", ["Automatically categorized", "Categorizados automaticamente"],
        "noLabel", ["(no label)", "(sem label)"],
        "nodeText", ["{1}  ({2} · {3})", "{1}  ({2} · {3})"],
        "rootText", ["{1}  ({2} · {3} folders · {4})", "{1}  ({2} · {3} pastas · {4})"],
        "emails", ["{1} e-mails", "{1} e-mails"],
        "email1", ["1 e-mail", "1 e-mail"],
        "stReady", ["Open an .mbox file (… button, or drag it onto the window).", "Abra um arquivo .mbox (botão …, ou arraste-o para a janela)."],
        "stNode", ["{1}: {2} directly · {3} direct subfolders · {4} · newest {5} · oldest {6}",
            "{1}: {2} diretamente · {3} subpastas diretas · {4} · mais novo {5} · mais antigo {6}"],
        "stRoot", ["{1}: {2} · {3} folders and subfolders · {4} · newest {5} · oldest {6}",
            "{1}: {2} · {3} pastas e subpastas · {4} · mais novo {5} · mais antigo {6}"],
        "stIndexing", ["Indexing… {1}% · {2} of {3} · {4} · {5} elapsed · {6}/s · {7} e-mails/s · about {8} left · {9}",
            "Indexando… {1}% · {2} de {3} · {4} · {5} decorridos · {6}/s · {7} e-mails/s · faltam cerca de {8} · {9}"],
        "stJoining", ["Joining the parts of the index…", "Juntando as partes do índice…"],
        "stIndexed", ["Index written in {1}: {2} · {3}/s · {4} e-mails/s · {5}.", "Índice gravado em {1}: {2} · {3}/s · {4} e-mails/s · {5}."],
        "jobs1", ["1 job", "1 job"],
        "jobsN", ["{1} jobs", "{1} jobs"],
        "stIndexTemp", [" The mbox folder cannot be written: the index is in {1}.", " A pasta do mbox não aceita gravação: o índice está em {1}."],
        "stStageCheck", ["Checking the index…", "Conferindo o índice…"],
        "stStageOpen", ["Opening the index…", "Abrindo o índice…"],
        "stStageTotals", ["Reading the totals…", "Lendo os totais…"],
        "stStageFolders", ["Reading the folders (e-mails per label)…", "Lendo as pastas (e-mails por label)…"],
        "stStageNoLabel", ["Counting e-mails without a label…", "Contando e-mails sem label…"],
        "stStageSort", ["Sorting the folders…", "Ordenando as pastas…"],
        "stStageTree", ["Building the folder tree…", "Montando a árvore de pastas…"],
        "stStageList", ["Loading the e-mail list…", "Carregando a lista de e-mails…"],
        "stLoaded", ["Index loaded: {1}.", "Índice carregado: {1}."],
        "stCanceled", ["Cancelled.", "Cancelado."],
        "stHashing", ["Checksum {1}… {2}%", "Checksum {1}… {2}%"],
        "stSummary", ["Summary written: {1}", "Sumário gravado: {1}"],
        "stChecksum", ["Checksum sidecar written: {1}", "Sidecar de checksum gravado: {1}"],
        "stDates", ["Dates set on {1} file(s): created {2}, modified {3}.", "Datas ajustadas em {1} arquivo(s): criação {2}, modificação {3}."],
        "stExporting", ["Exporting {1} of {2}…", "Exportando {1} de {2}…"],
        "stExported", ["{1} e-mail(s) exported to {2}.", "{1} e-mail(s) exportado(s) para {2}."],
        "stFormat", ["Numbers: {1} · sizes: {2}", "Números: {1} · tamanhos: {2}"],
        "stLanguage", ["Language: English", "Idioma: português"],
        "pickFile", ["Choose an mbox file", "Escolha um arquivo mbox"],
        "pickFilter", ["Mbox files (*.mbox; *.mbx; *.mbs)", "Arquivos mbox (*.mbox; *.mbx; *.mbs)"],
        "pickExport", ["Folder for the .eml files", "Pasta para os arquivos .eml"],
        "errNoFile", ["The file does not exist:`n{1}", "O arquivo não existe:`n{1}"],
        "errNotMbox", ["This is not an mbox file (it does not start with a `"From `" line):`n{1}",
            "Este não é um arquivo mbox (não começa com uma linha `"From `"):`n{1}"],
        "errNoSqlite", ["SQLite was not found (winsqlite3.dll comes with Windows 10 and later). Put a 64-bit sqlite3.dll next to the script.",
            "O SQLite não foi encontrado (o winsqlite3.dll vem com o Windows 10 e posteriores). Coloque um sqlite3.dll de 64 bits junto ao script."],
        "errIndex", ["The index could not be written:`n{1}", "O índice não pôde ser gravado:`n{1}"],
        "errRead", ["The file could not be read:`n{1}", "O arquivo não pôde ser lido:`n{1}"],
        "errWrite", ["The file could not be written:`n{1}`n`n{2}", "O arquivo não pôde ser gravado:`n{1}`n`n{2}"],
        "errDates", ["The dates could not be set on:`n{1}", "Não foi possível ajustar as datas de:`n{1}"],
        "errNoDates", ["No e-mail has a readable date.", "Nenhum e-mail tem data legível."],
        "errAlgorithm", ["{1} is not available on this computer.", "{1} não está disponível neste computador."],
        "errExport", ["{1} e-mail(s) could not be exported:", "{1} e-mail(s) não puderam ser exportados:"],
        "askRebuild", ["The index next to this mbox does not match it (the mbox changed, or the index is from another file or version):`n{1}`n`nBuild the index again (the old one is replaced)?",
            "O índice junto a este mbox não corresponde a ele (o mbox mudou, ou o índice é de outro arquivo ou versão):`n{1}`n`nRefazer o índice (o antigo é substituído)?"],
        "askOverwrite", ["This file already exists:`n{1}`n`nReplace it?", "Este arquivo já existe:`n{1}`n`nSubstituí-lo?"],
        "askExportAll", ["No e-mail is selected. Export all {1} e-mails of `"{2}`"?", "Nenhum e-mail está selecionado. Exportar todos os {1} e-mails de `"{2}`"?"],
        "menuExport", ["&Export selected as .eml…", "&Exportar selecionados como .eml…"],
        "menuCopy", ["&Copy selected rows", "&Copiar linhas selecionadas"],
        "menuSelectAll", ["Select &all", "Selecionar &todos"],
        "sumTitle", ["{1} {2} — summary of an mbox file", "{1} {2} — sumário de um arquivo mbox"],
        "sumFile", ["File: {1}", "Arquivo: {1}"],
        "sumSize", ["File size: {1} ({2} bytes)", "Tamanho do arquivo: {1} ({2} bytes)"],
        "sumGenerated", ["Written: {1} (local time of this computer, UTC{2})", "Gravado: {1} (hora local deste computador, UTC{2})"],
        "sumNote1", ["Each folder is a Gmail label (a label `"A/B`" is subfolder B inside A). The numbers of a folder count only",
            "Cada pasta é um label do Gmail (um label `"A/B`" é a subpasta B dentro de A). Os números de uma pasta contam só"],
        "sumNote2", ["the e-mails that carry that label itself, not those of its subfolders; only the first line (all mail) counts everything.",
            "os e-mails com aquele label mesmo, não os das subpastas; só a primeira linha (todos os e-mails) conta tudo."],
        "sumNote3", ["Sizes are the bytes of the e-mails as stored in the mbox. Dates in local time.",
            "Tamanhos são os bytes dos e-mails como estão no mbox. Datas na hora local."],
        "sumRoot", ["{1} — {2} · {3} folders and subfolders · {4} ({5} bytes)", "{1} — {2} · {3} pastas e subpastas · {4} ({5} bytes)"],
        "sumNode", ["{1} — {2} · {3}", "{1} — {2} · {3}"],
        "sumDates", [" · oldest {1} · newest {2}", " · mais antigo {1} · mais novo {2}"],
        "sumNewest", ["Newest e-mail: {1}", "E-mail mais novo: {1}"],
        "sumOldest", ["Oldest e-mail: {1}", "E-mail mais antigo: {1}"],
        "sumNoDate", ["E-mails without a readable date: {1}", "E-mails sem data legível: {1}"]
    )

    ; Returns the text of psKey in the current language with {1}, {2}... filled in.
    static fsText(psKey, paParams*) {
        sText := CLang.oText[psKey][CLang.sLang = "pt" ? 2 : 1]
        for iIndex, xParam in paParams
            sText := StrReplace(sText, "{" iIndex "}", xParam)
        return sText
    }

    ; "1 e-mail" / "1.234 e-mails".
    static fsEmails(piCount) => piCount = 1 ? CLang.fsText("email1") : CLang.fsText("emails", CFormat.fsNumber(piCount))
}

; ===========================================================================
;  CFormat — numbers, sizes, dates
; ===========================================================================
class CFormat {
    static sUnits := "binary"     ; "binary" (KiB, base 1024) or "si" (kB, base 1000)
    static sNumbers := "eu"       ; "eu" (1.234,56) or "us" (1,234.56)
    static oZone := ""            ; DYNAMIC_TIME_ZONE_INFORMATION of this computer

    ; Number with the chosen separators and piDecimals digits after the decimal mark.
    static fsNumber(pfValue, piDecimals := 0) {
        sPlain := Format("{:." piDecimals "f}", pfValue)
        sSign := ""
        if SubStr(sPlain, 1, 1) = "-"
            sSign := "-", sPlain := SubStr(sPlain, 2)
        iPoint := InStr(sPlain, ".")
        sInteger := iPoint ? SubStr(sPlain, 1, iPoint - 1) : sPlain
        sFraction := iPoint ? SubStr(sPlain, iPoint + 1) : ""
        lUs := CFormat.sNumbers = "us"
        sGrouped := ""
        while StrLen(sInteger) > 3 {
            sGrouped := (lUs ? "," : ".") SubStr(sInteger, -3) sGrouped
            sInteger := SubStr(sInteger, 1, StrLen(sInteger) - 3)
        }
        return sSign sInteger sGrouped (sFraction != "" ? (lUs ? "." : ",") sFraction : "")
    }

    ; Byte count in multiples (binary KiB/MiB… or SI kB/MB…), about 3 significant digits.
    static fsBytes(piBytes) {
        lSi := CFormat.sUnits = "si"
        iBase := lSi ? 1000 : 1024
        aNames := lSi ? ["B", "kB", "MB", "GB", "TB", "PB"] : ["B", "KiB", "MiB", "GiB", "TiB", "PiB"]
        if piBytes < iBase
            return CFormat.fsNumber(piBytes) " B"
        fScaled := piBytes, iUnit := 1
        while fScaled >= iBase && iUnit < aNames.Length
            fScaled /= iBase, iUnit++
        return CFormat.fsNumber(fScaled, fScaled < 10 ? 2 : fScaled < 100 ? 1 : 0) " " aNames[iUnit]
    }

    ; SYSTEMTIME (local, with the daylight saving rules of that date) of a UTC time in Unix seconds.
    static foLocalSystemTime(piUtc) {
        if !IsObject(CFormat.oZone) {
            CFormat.oZone := Buffer(432, 0)
            DllCall("GetDynamicTimeZoneInformation", "Ptr", CFormat.oZone)
        }
        oFileTime := Buffer(8), oUtc := Buffer(16, 0), oLocal := Buffer(16, 0)
        NumPut("Int64", (piUtc + 11644473600) * 10000000, oFileTime)
        DllCall("FileTimeToSystemTime", "Ptr", oFileTime, "Ptr", oUtc)
        if !DllCall("SystemTimeToTzSpecificLocalTimeEx", "Ptr", CFormat.oZone, "Ptr", oUtc, "Ptr", oLocal)
            return oUtc
        return oLocal
    }

    ; "YYYY-MM-DD HH:MM:SS" in local time ("" for an unknown date).
    static fsLocal(pxUtc) {
        if pxUtc = ""
            return ""
        oTime := CFormat.foLocalSystemTime(pxUtc)
        return Format("{:04}-{:02}-{:02} {:02}:{:02}:{:02}", NumGet(oTime, 0, "UShort"), NumGet(oTime, 2, "UShort")
            , NumGet(oTime, 6, "UShort"), NumGet(oTime, 8, "UShort"), NumGet(oTime, 10, "UShort"), NumGet(oTime, 12, "UShort"))
    }

    ; "YYYYMMDD_HHMMSS" in local time, for file names.
    static fsStamp(pxUtc) {
        if pxUtc = ""
            return "00000000_000000"
        oTime := CFormat.foLocalSystemTime(pxUtc)
        return Format("{:04}{:02}{:02}_{:02}{:02}{:02}", NumGet(oTime, 0, "UShort"), NumGet(oTime, 2, "UShort")
            , NumGet(oTime, 6, "UShort"), NumGet(oTime, 8, "UShort"), NumGet(oTime, 10, "UShort"), NumGet(oTime, 12, "UShort"))
    }

    ; Current offset of local time from UTC, "-03:00".
    static fsZoneNow() {
        iMinutes := DateDiff(A_Now, A_NowUTC, "Minutes")
        iMinutes := Round(iMinutes / 15) * 15
        return (iMinutes < 0 ? "-" : "+") Format("{:02}:{:02}", Abs(iMinutes) // 60, Mod(Abs(iMinutes), 60))
    }

    ; Unix seconds -> FILETIME (100 ns since 1601).
    static fiFileTime(piUtc) => (piUtc + 11644473600) * 10000000
}

; ===========================================================================
;  CFiles — paths and small file helpers
; ===========================================================================
class CFiles {
    ; "C:\a" -> "\\?\C:\a", "\\srv\share\a" -> "\\?\UNC\srv\share\a".
    static fsLongPath(psPath) {
        if SubStr(psPath, 1, 4) = "\\?\"
            return psPath
        if SubStr(psPath, 1, 2) = "\\"
            return "\\?\UNC\" SubStr(psPath, 3)
        return "\\?\" psPath
    }

    ; Path without the "\\?\" prefix.
    static fsPlain(psPath) {
        if SubStr(psPath, 1, 8) = "\\?\UNC\"
            return "\\" SubStr(psPath, 9)
        if SubStr(psPath, 1, 4) = "\\?\"
            return SubStr(psPath, 5)
        return psPath
    }

    ; Full path of a file typed or dropped by the user ("" when it is not an existing file).
    static fsNormalizeFile(psPath) {
        sPath := CFiles.fsPlain(Trim(psPath, " `t`""))
        if sPath = ""
            return ""
        oBuf := Buffer(65536 * 2, 0)
        if DllCall("GetFullPathNameW", "WStr", sPath, "UInt", 65536, "Ptr", oBuf, "Ptr", 0, "UInt")
            sPath := StrGet(oBuf, "UTF-16")
        sAttr := FileExist(CFiles.fsLongPath(sPath))
        return sAttr != "" && !InStr(sAttr, "D") ? sPath : ""
    }

    static flExists(psPath) => FileExist(CFiles.fsLongPath(psPath)) != ""

    ; File size in bytes (-1 when missing).
    static fiSize(psPath) {
        oData := Buffer(36, 0)   ; WIN32_FILE_ATTRIBUTE_DATA
        if !DllCall("GetFileAttributesExW", "Str", CFiles.fsLongPath(psPath), "Int", 0, "Ptr", oData)
            return -1
        return (NumGet(oData, 28, "UInt") << 32) | NumGet(oData, 32, "UInt")
    }

    ; Sets the created and modified dates (FILETIME values; 0 = leave as is). Returns "" or the error text.
    static fsSetTimes(psPath, piCreated, piModified) {
        ; FILE_WRITE_ATTRIBUTES, share read/write/delete, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS
        hFile := DllCall("CreateFileW", "Str", CFiles.fsLongPath(psPath), "UInt", 0x100, "UInt", 7, "Ptr", 0, "UInt", 3
            , "UInt", 0x02000000, "Ptr", 0, "Ptr")
        if hFile = -1
            return OSError(A_LastError).Message
        oCreated := Buffer(8), oModified := Buffer(8)
        NumPut("Int64", piCreated, oCreated), NumPut("Int64", piModified, oModified)
        lOk := DllCall("SetFileTime", "Ptr", hFile, "Ptr", piCreated ? oCreated : 0, "Ptr", 0, "Ptr", piModified ? oModified : 0)
        iError := A_LastError
        DllCall("CloseHandle", "Ptr", hFile)
        return lOk ? "" : OSError(iError).Message
    }

    ; Deletes a file if it exists (no error when it does not).
    static fDelete(psPath) {
        try FileDelete(CFiles.fsLongPath(psPath))
    }

    ; Moves a file over another (replacing it). Returns "" or the error text.
    static fsMoveReplace(psFrom, psTo) {
        if DllCall("MoveFileExW", "Str", CFiles.fsLongPath(psFrom), "Str", CFiles.fsLongPath(psTo), "UInt", 0x3)   ; REPLACE_EXISTING | COPY_ALLOWED
            return ""
        return OSError(A_LastError).Message
    }

    ; Writes a text file (UTF-8, with or without BOM). Returns "" or the error text.
    static fsWriteText(psPath, psText, plBom) {
        try {
            oFile := FileOpen(CFiles.fsLongPath(psPath), "w", plBom ? "UTF-8" : "UTF-8-RAW")
            oFile.Write(psText)
            oFile.Close()
            return ""
        } catch as oErr
            return oErr.Message
    }

    ; True when a new file can be created in the folder of psPath.
    static flFolderWritable(psPath) {
        SplitPath(psPath, , &sDir)
        sProbe := sDir "\~mboxbrowser-" A_TickCount ".tmp"
        try {
            FileAppend("", CFiles.fsLongPath(sProbe))
            FileDelete(CFiles.fsLongPath(sProbe))
            return true
        }
        return false
    }

    static fsName(psPath) {
        SplitPath(psPath, &sName)
        return sName
    }

    static fsDir(psPath) {
        SplitPath(psPath, , &sDir)
        return sDir
    }
}

; ===========================================================================
;  CSqlite — SQLite through winsqlite3.dll (Windows 10+) or a sqlite3.dll next to the script
; ===========================================================================
class CSqlite {
    static hDll := 0, sDllName := "", oProcs := Map()
    hDb := 0

    ; Loads SQLite; false when no SQLite library is found.
    static flLoad() {
        if CSqlite.hDll
            return true
        for sName in [A_ScriptDir "\sqlite3.dll", "winsqlite3.dll", "sqlite3.dll"] {
            if (hDll := DllCall("LoadLibraryW", "Str", sName, "Ptr")) {
                if !DllCall("GetProcAddress", "Ptr", hDll, "AStr", "sqlite3_open_v2", "Ptr")
                    continue
                CSqlite.hDll := hDll, CSqlite.sDllName := sName
                return true
            }
        }
        return false
    }

    ; Address of an exported SQLite function.
    static fp(psName) {
        if !CSqlite.oProcs.Has(psName) {
            pProc := DllCall("GetProcAddress", "Ptr", CSqlite.hDll, "AStr", psName, "Ptr")
            if !pProc
                throw Error("SQLite: " psName " not found in " CSqlite.sDllName)
            CSqlite.oProcs[psName] := pProc
        }
        return CSqlite.oProcs[psName]
    }

    ; UTF-8 zero-terminated copy of a string.
    static foUtf8(psText) {
        oBuf := Buffer(StrPut(psText, "UTF-8"))
        StrPut(psText, oBuf, "UTF-8")
        return oBuf
    }

    ; Opens a database. plReadOnly: true = read only (the file is not touched), false = read/write, created if missing.
    __New(psPath, plReadOnly) {
        sPath := StrLen(psPath) < 248 ? psPath : CFiles.fsLongPath(psPath)
        hDb := 0
        iResult := DllCall(CSqlite.fp("sqlite3_open_v2"), "Ptr", CSqlite.foUtf8(sPath), "Ptr*", &hDb, "Int", plReadOnly ? 0x1 : 0x6, "Ptr", 0, "Int")
        this.hDb := hDb
        if iResult {
            sMessage := this.fsError()
            this.fClose()
            throw Error(sMessage)
        }
    }

    fsError() => this.hDb ? StrGet(DllCall(CSqlite.fp("sqlite3_errmsg16"), "Ptr", this.hDb, "Ptr"), "UTF-16") : "SQLite"

    ; Runs one or more statements without results.
    fExec(psSql) {
        pError := 0
        if DllCall(CSqlite.fp("sqlite3_exec"), "Ptr", this.hDb, "Ptr", CSqlite.foUtf8(psSql), "Ptr", 0, "Ptr", 0, "Ptr*", &pError, "Int") {
            sMessage := pError ? StrGet(pError, "UTF-8") : this.fsError()
            if pError
                DllCall(CSqlite.fp("sqlite3_free"), "Ptr", pError)
            throw Error(sMessage)
        }
    }

    foPrepare(psSql) => CSqliteStmt(this, psSql)

    ; First column of the first row of a query, as text ("" when there is no row).
    fsValue(psSql) {
        oStmt := this.foPrepare(psSql)
        try return oStmt.flStep() ? oStmt.fsText(0) : ""
        finally oStmt.fFinalize()
    }

    fClose() {
        if this.hDb
            DllCall(CSqlite.fp("sqlite3_close_v2"), "Ptr", this.hDb, "Int")
        this.hDb := 0
    }

    __Delete() => this.fClose()
}

class CSqliteStmt {
    hStmt := 0, oDb := ""

    __New(poDb, psSql) {
        hStmt := 0
        this.oDb := poDb
        if DllCall(CSqlite.fp("sqlite3_prepare16_v2"), "Ptr", poDb.hDb, "Str", psSql, "Int", -1, "Ptr*", &hStmt, "Ptr", 0, "Int")
            throw Error(poDb.fsError())
        this.hStmt := hStmt
    }

    ; Binds a value to the 1-based parameter piIndex: integers as INTEGER, "" as NULL when plNull, else TEXT.
    fBind(piIndex, pxValue, plNull := false) {
        if pxValue is Integer
            iResult := DllCall(CSqlite.fp("sqlite3_bind_int64"), "Ptr", this.hStmt, "Int", piIndex, "Int64", pxValue, "Int")
        else if plNull && pxValue = ""
            iResult := DllCall(CSqlite.fp("sqlite3_bind_null"), "Ptr", this.hStmt, "Int", piIndex, "Int")
        else
            iResult := DllCall(CSqlite.fp("sqlite3_bind_text16"), "Ptr", this.hStmt, "Int", piIndex, "Str", pxValue
                , "Int", StrLen(pxValue) * 2, "Ptr", -1, "Int")   ; -1 = SQLITE_TRANSIENT (SQLite copies the text)
        if iResult
            throw Error(this.oDb.fsError())
    }

    ; Next row: true while there is one.
    flStep() {
        iResult := DllCall(CSqlite.fp("sqlite3_step"), "Ptr", this.hStmt, "Int")
        if iResult = 100      ; SQLITE_ROW
            return true
        if iResult = 101      ; SQLITE_DONE
            return false
        throw Error(this.oDb.fsError())
    }

    fiInt(piColumn) => DllCall(CSqlite.fp("sqlite3_column_int64"), "Ptr", this.hStmt, "Int", piColumn, "Int64")

    ; Integer column, or "" when NULL.
    fxInt(piColumn) => this.flNull(piColumn) ? "" : this.fiInt(piColumn)

    fsText(piColumn) {
        pText := DllCall(CSqlite.fp("sqlite3_column_text16"), "Ptr", this.hStmt, "Int", piColumn, "Ptr")
        return pText ? StrGet(pText, "UTF-16") : ""
    }

    flNull(piColumn) => DllCall(CSqlite.fp("sqlite3_column_type"), "Ptr", this.hStmt, "Int", piColumn, "Int") = 5

    fReset() {
        DllCall(CSqlite.fp("sqlite3_reset"), "Ptr", this.hStmt, "Int")
        DllCall(CSqlite.fp("sqlite3_clear_bindings"), "Ptr", this.hStmt, "Int")
    }

    fFinalize() {
        if this.hStmt
            DllCall(CSqlite.fp("sqlite3_finalize"), "Ptr", this.hStmt, "Int")
        this.hStmt := 0
    }

    __Delete() => this.fFinalize()
}

; ===========================================================================
;  CMailText — header decoding, dates, labels
; ===========================================================================
class CMailText {
    static oMonths := CMailText.foMonths()
    static oZones := CMailText.foZones()
    static oCodePages := CMailText.foCodePages()

    static foMonths() {
        oMap := Map(), oMap.CaseSense := false
        for iIndex, sName in ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
            oMap[sName] := iIndex
        ; Portuguese/Spanish/French/German abbreviations seen in badly made Date headers
        for sName, iMonth in Map("fev", 2, "abr", 4, "mai", 5, "ago", 8, "set", 9, "out", 10, "dez", 12, "ene", 1, "dic", 12, "okt", 10, "mrz", 3, "avr", 4, "aoû", 8)
            oMap[sName] := iMonth
        return oMap
    }

    ; Named time zones (minutes east of UTC).
    static foZones() {
        oMap := Map(), oMap.CaseSense := false
        for sName, iMinutes in Map("UT", 0, "UTC", 0, "GMT", 0, "Z", 0, "WET", 0, "EST", -300, "EDT", -240, "CST", -360, "CDT", -300
            , "MST", -420, "MDT", -360, "PST", -480, "PDT", -420, "AKST", -540, "AKDT", -480, "HST", -600, "BST", 60, "CET", 60
            , "CEST", 120, "MET", 60, "MEST", 120, "EET", 120, "EEST", 180, "MSK", 180, "JST", 540, "KST", 540, "BRT", -180, "BRST", -120)
            oMap[sName] := iMinutes
        return oMap
    }

    ; MIME charset names -> Windows code pages.
    static foCodePages() {
        oMap := Map(), oMap.CaseSense := false
        for sName, iCodePage in Map("utf-8", 65001, "utf8", 65001, "us-ascii", 20127, "ascii", 20127, "iso-8859-1", 28591, "latin1", 28591
            , "iso-8859-2", 28592, "iso-8859-3", 28593, "iso-8859-4", 28594, "iso-8859-5", 28595, "iso-8859-6", 28596
            , "iso-8859-7", 28597, "iso-8859-8", 28598, "iso-8859-8-i", 38598, "iso-8859-9", 28599, "iso-8859-13", 28603
            , "iso-8859-15", 28605, "windows-1250", 1250, "windows-1251", 1251, "windows-1252", 1252, "windows-1253", 1253
            , "windows-1254", 1254, "windows-1255", 1255, "windows-1256", 1256, "windows-1257", 1257, "windows-1258", 1258
            , "cp1252", 1252, "cp1251", 1251, "cp850", 850, "ibm850", 850, "cp437", 437, "koi8-r", 20866, "koi8-u", 21866
            , "shift_jis", 932, "shift-jis", 932, "sjis", 932, "cp932", 932, "euc-jp", 20932, "iso-2022-jp", 50220
            , "gb2312", 936, "gbk", 936, "cp936", 936, "gb18030", 54936, "big5", 950, "euc-kr", 51949, "ks_c_5601-1987", 949
            , "iso-2022-kr", 50225, "tis-620", 874, "windows-874", 874, "utf-16", 1200, "utf-16le", 1200, "utf-16be", 1201, "utf-7", 65000)
            oMap[sName] := iCodePage
        return oMap
    }

    ; Text of bytes held in a Latin-1 string (one character per byte) as UTF-8, or Windows-1252 when
    ; they are not valid UTF-8. Pure ASCII is returned as is.
    static fsRaw8(psText) {
        if !RegExMatch(psText, "[\x80-\xFF]")
            return psText
        oBuf := Buffer(StrLen(psText) + 1, 0)
        StrPut(psText, oBuf, "CP28591")
        sUtf8 := StrGet(oBuf, -StrLen(psText), "UTF-8")
        if !InStr(sUtf8, Chr(0xFFFD))
            return sUtf8
        return StrGet(oBuf, -StrLen(psText), "CP1252")
    }

    ; Text of a byte buffer in a MIME charset (UTF-8, then Windows-1252, when the charset is unknown).
    static fsDecodeBytes(poBuf, piSize, psCharset) {
        if piSize <= 0
            return ""
        sCharset := StrLower(psCharset)
        if (iStar := InStr(sCharset, "*"))   ; RFC 2231 language: "utf-8*pt"
            sCharset := SubStr(sCharset, 1, iStar - 1)
        if CMailText.oCodePages.Has(sCharset) {
            iCodePage := CMailText.oCodePages[sCharset]
            if iCodePage = 1200
                return StrGet(poBuf, piSize // 2, "UTF-16")
            if iCodePage != 65001 {
                try return StrGet(poBuf, -piSize, "CP" iCodePage)
            }
        }
        sText := StrGet(poBuf, -piSize, "UTF-8")
        if InStr(sText, Chr(0xFFFD)) && sCharset != "utf-8"
            sText := StrGet(poBuf, -piSize, "CP1252")
        return sText
    }

    ; Bytes of one encoded word's text (B = Base64, Q = quoted-printable-like). Returns a Buffer.
    static foWordBytes(psEncoding, psText) {
        if psEncoding = "B" || psEncoding = "b" {
            sText := RegExReplace(psText, "[^A-Za-z0-9+/]")
            while Mod(StrLen(sText), 4)
                sText .= "="
            iSize := 0
            if sText = "" || !DllCall("crypt32\CryptStringToBinaryW", "Str", sText, "UInt", 0, "UInt", 1, "Ptr", 0, "UInt*", &iSize, "Ptr", 0, "Ptr", 0)
                return Buffer(0)
            oBuf := Buffer(iSize, 0)
            DllCall("crypt32\CryptStringToBinaryW", "Str", sText, "UInt", 0, "UInt", 1, "Ptr", oBuf, "UInt*", &iSize, "Ptr", 0, "Ptr", 0)
            return oBuf
        }
        oBuf := Buffer(StrLen(psText) + 1, 0), iSize := 0, iPos := 1, iLength := StrLen(psText)
        while iPos <= iLength {
            sChar := SubStr(psText, iPos, 1)
            if sChar = "_"
                iByte := 0x20
            else if sChar = "=" && iPos + 2 <= iLength && RegExMatch(SubStr(psText, iPos + 1, 2), "^[0-9A-Fa-f]{2}$")
                iByte := Integer("0x" SubStr(psText, iPos + 1, 2)), iPos += 2
            else
                iByte := Ord(sChar) & 0xFF
            NumPut("UChar", iByte, oBuf, iSize++)
            iPos++
        }
        oOut := Buffer(iSize)
        if iSize
            DllCall("RtlMoveMemory", "Ptr", oOut, "Ptr", oBuf, "UPtr", iSize)
        return oOut
    }

    ; Decodes RFC 2047 encoded words ("=?UTF-8?B?...?="). Adjacent encoded words of the same charset are
    ; joined as bytes before decoding (a character may be split between them); the space between two
    ; encoded words is dropped.
    static fsDecodeWords(psText) {
        if !InStr(psText, "=?")
            return psText
        sOut := "", iPos := 1, sCharset := "", oPending := Buffer(0), lPrevious := false
        try {
            while (iFound := RegExMatch(psText, "=\?([^?\s]+)\?([BbQq])\?([^?]*)\?=", &oMatch, iPos)) {
                sBetween := SubStr(psText, iPos, iFound - iPos)
                lAdjacent := lPrevious && Trim(sBetween, " `t`r`n") = ""
                oBytes := CMailText.foWordBytes(oMatch[2], oMatch[3])
                if lAdjacent && StrLower(oMatch[1]) = sCharset {
                    oJoined := Buffer(oPending.Size + oBytes.Size)
                    if oPending.Size
                        DllCall("RtlMoveMemory", "Ptr", oJoined, "Ptr", oPending, "UPtr", oPending.Size)
                    if oBytes.Size
                        DllCall("RtlMoveMemory", "Ptr", oJoined.Ptr + oPending.Size, "Ptr", oBytes, "UPtr", oBytes.Size)
                    oPending := oJoined
                } else {
                    sOut .= CMailText.fsDecodeBytes(oPending, oPending.Size, sCharset)
                    if !lAdjacent
                        sOut .= sBetween
                    oPending := oBytes, sCharset := StrLower(oMatch[1])
                }
                iPos := iFound + oMatch.Len
                lPrevious := true
            }
        } catch
            return psText
        return sOut CMailText.fsDecodeBytes(oPending, oPending.Size, sCharset) SubStr(psText, iPos)
    }

    ; Header value as display text: raw 8-bit bytes decoded, encoded words decoded, white space collapsed.
    static fsHeaderText(psRaw) {
        sText := CMailText.fsDecodeWords(CMailText.fsRaw8(psRaw))
        try sText := RegExReplace(sText, "[\s\x00]+", " ")
        return Trim(sText)
    }

    ; Address header for display: like fsHeaderText, with the quotes around a display name removed.
    static fsAddressText(psRaw) {
        sText := CMailText.fsHeaderText(psRaw)
        try sText := RegExReplace(sText, '(^|,\s*)"([^"]*)"\s*<', "$1$2 <")
        return sText
    }

    ; Labels of an X-Gmail-Labels value: comma separated, a label with a comma is quoted.
    static faLabels(psRaw) {
        ; Gmail encodes the whole list as one encoded word when a label has accents
        ; ("=?UTF-8?Q?Archived,Unread,10._Servi=C3=A7os/RegistroBR?="): decode first, then split
        aLabels := [], sCurrent := "", lQuoted := false
        sRaw := CMailText.fsDecodeWords(CMailText.fsRaw8(psRaw))
        loop parse sRaw {
            if A_LoopField = '"'
                lQuoted := !lQuoted
            else if A_LoopField = "," && !lQuoted
                CMailText.fAddLabel(aLabels, sCurrent), sCurrent := ""
            else
                sCurrent .= A_LoopField
        }
        CMailText.fAddLabel(aLabels, sCurrent)
        return aLabels
    }

    static fAddLabel(paLabels, psLabel) {
        sLabel := Trim(psLabel, " `t`r`n")
        if sLabel = ""
            return
        for sOld in paLabels
            if sOld == sLabel
                return
        paLabels.Push(sLabel)
    }

    ; UTC time (Unix seconds) of an e-mail date, or "" when it cannot be read. Understands RFC 5322
    ; ("Tue, 14 Nov 2023 10:00:00 -0800 (PST)", obsolete zones, 2-digit years, no seconds), the asctime
    ; form of mbox "From " lines ("Tue Nov 14 18:00:00 2023", optionally with a zone) and ISO 8601.
    static fxParseDate(psText) {
        sText := psText
        try {
            sText := RegExReplace(sText, "\([^)]*\)", " ")
            if RegExMatch(sText, "i)(\d{1,2})[\s\-]+([a-zé]{3})[a-zé]*\.?[\s\-,]+(\d{2,4})[\s,T]+(\d{1,2}):(\d{1,2})(?::(\d{1,2}))?(?:[.,]\d+)?\s*([+\-]\d{1,2}:?\d{2}|[a-z]{1,5}\b)?", &oMatch)
                return CMailText.fxUtc(oMatch[3], oMatch[2], oMatch[1], oMatch[4], oMatch[5], oMatch[6], oMatch[7])
            if RegExMatch(sText, "i)([a-z]{3})[a-z]*\s+(\d{1,2})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s+(?:([+\-]\d{4}|[a-z]{1,5})\s+)?(\d{4})", &oMatch)
                return CMailText.fxUtc(oMatch[7], oMatch[1], oMatch[2], oMatch[3], oMatch[4], oMatch[5], oMatch[6])
            if RegExMatch(sText, "i)(\d{4})-(\d{1,2})-(\d{1,2})[T\s]+(\d{1,2}):(\d{2})(?::(\d{2}))?(?:\.\d+)?\s*(Z|[+\-]\d{2}:?\d{2})?", &oMatch)
                return CMailText.fxUtc(oMatch[1], Integer(oMatch[2]), oMatch[3], oMatch[4], oMatch[5], oMatch[6], oMatch[7])
        }
        return ""
    }

    ; Unix seconds from date parts (month as name or number, zone as "+hhmm", "+hh:mm" or a name).
    static fxUtc(psYear, pxMonth, psDay, psHour, psMinute, psSecond, psZone) {
        iYear := Integer(psYear)
        if StrLen(psYear) <= 2
            iYear += iYear < 50 ? 2000 : 1900
        else if StrLen(psYear) = 3
            iYear += 1900
        if pxMonth is Integer
            iMonth := pxMonth
        else {
            sMonth := SubStr(pxMonth, 1, 3)
            if !CMailText.oMonths.Has(sMonth)
                return ""
            iMonth := CMailText.oMonths[sMonth]
        }
        iDay := Integer(psDay), iHour := Integer(psHour), iMinute := Integer(psMinute)
        iSecond := psSecond = "" ? 0 : Integer(psSecond)
        if iMonth < 1 || iMonth > 12 || iDay < 1 || iDay > 31 || iHour > 24 || iMinute > 59 || iSecond > 60 || iYear < 1970 || iYear > 2200
            return ""
        iZone := 0
        if psZone != "" {
            if RegExMatch(psZone, "^([+\-])(\d{1,2}):?(\d{2})$", &oZone)
                iZone := (oZone[1] = "-" ? -1 : 1) * (Integer(oZone[2]) * 60 + Integer(oZone[3]))
            else if CMailText.oZones.Has(psZone)
                iZone := CMailText.oZones[psZone]
        }
        ; days from 1970-01-01 (proleptic Gregorian)
        iY := iMonth <= 2 ? iYear - 1 : iYear
        iEra := (iY >= 0 ? iY : iY - 399) // 400
        iYoe := iY - iEra * 400
        iDoy := (153 * (iMonth + (iMonth > 2 ? -3 : 9)) + 2) // 5 + iDay - 1
        iDoe := iYoe * 365 + iYoe // 4 - iYoe // 100 + iDoy
        iDays := iEra * 146097 + iDoe - 719468
        return iDays * 86400 + iHour * 3600 + iMinute * 60 + Min(iSecond, 59) - iZone * 60
    }
}

; ===========================================================================
;  CMboxParser — reads an mbox from start to end in big blocks
; ===========================================================================
; Each block is turned into a Latin-1 string (one character per byte), so character positions are byte
; offsets and InStr finds the separators quickly. Message separator: a line "From <sender> <asctime date>"
; at the start of a line (the first line of the file, or after a line feed). Message = the bytes after
; that line up to the next separator, without the blank line that ends it in the mbox.
class CMboxParser {
    static iBlock := 8 * 1024 * 1024
    static iMaxHeader := 2 * 1024 * 1024

    ; Reads psPath and calls pfMessage(oMessage) for each e-mail and pfProgress(iBytesDone, iTotal, iCount)
    ; now and then (when it returns false, reading stops). Returns {lOk, lCanceled, sError, iCount}.
    ; oMessage: {iOffset, iSize, sFromLine, sHeader} (header block as Latin-1 text).
    ; piStart/piStop: only the e-mails whose "From " line starts at an offset >= piStart and < piStop
    ; (0 = whole file). The last one is read to its end even past piStop; one cut by piStart belongs to
    ; the part before. So the file can be indexed by several processes at once, one part each.
    ; The big text is kept in a local variable and handed to helpers by reference: AutoHotkey copies a
    ; string passed by value, and copying 16 MB for each e-mail made 1.0.0 very slow.
    static foParse(psPath, pfMessage, pfProgress, piStart := 0, piStop := 0) {
        oResult := {lOk: false, lCanceled: false, sError: "", iCount: 0}
        try oFile := FileOpen(CFiles.fsLongPath(psPath), "r -w")
        catch as oErr {
            oResult.sError := oErr.Message
            return oResult
        }
        oBuf := Buffer(CMboxParser.iBlock), sText := "", lEof := false, iTotal := oFile.Length
        if piStop <= 0 || piStop > iTotal
            piStop := iTotal
        try {
            iBase := piStart > 0 ? piStart - 1 : 0
            if iBase > 0
                oFile.Seek(iBase, 0)
            CMboxParser.flMore(&sText, &iBase, &lEof, oFile, oBuf, iBase)
            if piStart <= 0 {
                if SubStr(sText, 1, 5) !== "From " {
                    oResult.sError := "notmbox"
                    return oResult
                }
                iSeparator := 0
            } else {
                iSeparator := CMboxParser.fiFindSeparator(&sText, &iBase, &lEof, oFile, oBuf, iBase, &iIgnored)
                if iSeparator < 0 || iSeparator >= piStop {
                    pfProgress(piStop - piStart, piStop - piStart, 0)
                    oResult.lOk := true
                    return oResult
                }
            }
            iLastProgress := 0
            loop {
                ; end of the "From " line
                loop {
                    iPos := iSeparator - iBase + 1
                    iLineEnd := InStr(sText, "`n", true, iPos)
                    if iLineEnd || !CMboxParser.flMore(&sText, &iBase, &lEof, oFile, oBuf, iSeparator)
                        break
                }
                if !iLineEnd
                    break   ; a "From " line at the very end, with nothing after it
                sFromLine := RTrim(SubStr(sText, iPos, iLineEnd - iPos), "`r")
                iContent := iBase + iLineEnd   ; offset of the first byte after the line feed
                ; header block: up to the first empty line
                loop {
                    iPos := iContent - iBase + 1
                    iHeaderEnd := CMboxParser.fiHeaderEnd(&sText, iPos)
                    if iHeaderEnd || StrLen(sText) - iPos > CMboxParser.iMaxHeader || !CMboxParser.flMore(&sText, &iBase, &lEof, oFile, oBuf, iSeparator)
                        break
                }
                iPos := iContent - iBase + 1
                sHeader := iHeaderEnd ? SubStr(sText, iPos, iHeaderEnd - iPos) : SubStr(sText, iPos, CMboxParser.iMaxHeader)
                iEnd := 0
                iNext := CMboxParser.fiFindSeparator(&sText, &iBase, &lEof, oFile, oBuf, iContent + StrLen(sHeader), &iEnd)
                oResult.iCount++
                pfMessage({iOffset: iContent, iSize: Max(0, iEnd - iContent), sFromLine: sFromLine, sHeader: sHeader})
                if iNext >= piStop
                    iNext := -1   ; the next e-mail belongs to the next part
                if A_TickCount - iLastProgress > 300 {
                    iLastProgress := A_TickCount
                    if !pfProgress((iNext < 0 ? piStop : iNext) - piStart, piStop - piStart, oResult.iCount) {
                        oResult.lCanceled := true
                        return oResult
                    }
                }
                if iNext < 0
                    break
                iSeparator := iNext
            }
            pfProgress(piStop - piStart, piStop - piStart, oResult.iCount)
            oResult.lOk := true
        } catch as oErr {
            oResult.sError := oErr.Message
        } finally
            oFile.Close()
        return oResult
    }

    ; Appends the next block to the text, first dropping everything before the file offset piKeep.
    ; Returns false at the end of the file.
    static flMore(&psText, &piBase, &plEof, poFile, poBuf, piKeep) {
        if plEof
            return false
        iCut := piKeep - piBase
        if iCut > 0
            psText := SubStr(psText, iCut + 1), piBase := piKeep
        iRead := poFile.RawRead(poBuf, poBuf.Size)
        if iRead <= 0 {
            plEof := true
            return false
        }
        ; a zero byte (seen in a real Takeout, inside an RTF body) ends the text for InStr, which then
        ; missed every "From " line after it in the block: each one becomes byte 1 (same length, so
        ; positions still equal file offsets; the .eml export reads the file itself, not this text)
        pNext := poBuf.Ptr, pStop := poBuf.Ptr + iRead
        while pNext < pStop && (pZero := DllCall("msvcrt\memchr", "Ptr", pNext, "Int", 0, "UPtr", pStop - pNext, "Ptr")) {
            NumPut("UChar", 1, pZero)
            pNext := pZero + 1
        }
        psText .= StrGet(poBuf, -iRead, "CP28591")
        if poFile.AtEOF
            plEof := true
        return true
    }

    ; Finds the next separator whose line feed is at a file offset >= piSearch, reading on as needed.
    ; Returns the offset of its "F" (-1 at the end of the file) and sets piEnd to the end of the e-mail
    ; before it (without the blank line that ends it).
    static fiFindSeparator(&psText, &piBase, &plEof, poFile, poBuf, piSearch, &piEnd) {
        iSearch := piSearch
        loop {
            iFound := InStr(psText, "`nFrom ", true, Max(1, iSearch - piBase + 1))
            iIncomplete := 0
            while iFound {
                iEol := InStr(psText, "`n", true, iFound + 1)
                if !iEol {
                    iIncomplete := iFound   ; the line goes on in the next block
                    break
                }
                if CMboxParser.flSeparatorLine(SubStr(psText, iFound + 1, Min(iEol - iFound - 1, 300)))
                    break
                iFound := InStr(psText, "`nFrom ", true, iFound + 1)
            }
            if iFound && !iIncomplete {
                piEnd := CMboxParser.fiTrimEnd(&psText, piBase, iFound)
                return piBase + iFound
            }
            ; not in this text: search on in the next block (a "\nFrom" cut at the end of the text is
            ; searched again; 4 bytes before are kept to drop the blank line at the end)
            iSearch := iIncomplete ? piBase + iIncomplete - 1 : Max(iSearch, piBase + StrLen(psText) - 6)
            if !CMboxParser.flMore(&psText, &piBase, &plEof, poFile, poBuf, Max(piBase, iSearch - 4)) {
                piEnd := CMboxParser.fiTrimEnd(&psText, piBase, StrLen(psText) + 1)
                return -1
            }
        }
    }

    ; Position of the line feed that ends the header block (before the empty line), or 0 when not found.
    ; The line ending (LF or CR LF) is taken from the first header line, so only one pattern is searched.
    static fiHeaderEnd(&psText, piPos) {
        if SubStr(psText, piPos, 1) = "`n" || SubStr(psText, piPos, 2) = "`r`n"
            return piPos   ; no header at all
        iLf := InStr(psText, "`n", true, piPos)
        if !iLf
            return 0
        if SubStr(psText, iLf - 1, 1) = "`r"
            return InStr(psText, "`n`r`n", true, piPos)
        return InStr(psText, "`n`n", true, piPos)
    }

    ; A "From " line that starts a message: "From <sender> [Day] Mon DD HH:MM..." (asctime date).
    static flSeparatorLine(psLine) {
        try return RegExMatch(psLine, "^From \S*\s+(?:[A-Za-z]{3},?\s+)?[A-Za-z]{3}\s+\d{1,2}\s+\d{1,2}:\d\d") = 1
        return false
    }

    ; Offset where a message ends: piLf is the position (in the text) of the line feed before the next
    ; separator, or one past the end of the text at the end of the file. The blank line that ends a
    ; message in the mbox is not part of it.
    static fiTrimEnd(&psText, piBase, piLf) {
        iLength := StrLen(psText)
        if piLf > iLength {
            ; end of file: drop one empty line at the very end
            if SubStr(psText, -2) = "`n`n"
                iEnd := iLength
            else if SubStr(psText, -4) = "`r`n`r`n"
                iEnd := iLength - 1
            else
                iEnd := iLength + 1
            return piBase + iEnd - 1
        }
        ; piLf is the "\n" just before "From ": the message's bytes end with it
        iEnd := piLf + 1
        if SubStr(psText, piLf - 1, 1) = "`n"
            iEnd := piLf                       ; "...\n\nFrom": drop the blank line
        else if SubStr(psText, piLf - 3, 4) = "`r`n`r`n"
            iEnd := piLf - 1                   ; "...\r\n\r\nFrom"
        return piBase + iEnd - 1
    }

    ; Fields of an e-mail from its header block (Latin-1 text) and its "From " line.
    ; Returns {sSender, sRecipient, sSubject, sMessageId, sDelivered, sForwarded, aLabels, xUtc, sDateRaw, sDateSource}.
    static foHeaders(psHeader, psFromLine) {
        oMail := {sSender: "", sRecipient: "", sSubject: "", sMessageId: "", sDelivered: "", sForwarded: "", aLabels: []
            , xUtc: "", sDateRaw: "", sDateSource: ""}
        sHeader := StrReplace(psHeader, "`r")
        try sHeader := RegExReplace(sHeader, "\n[ \t]+", " ")   ; unfold continuation lines
        sDate := "", sReceived := "", lSender := false, lRecipient := false, lSubject := false, lLabels := false, lId := false
        aDelivered := [], aForwarded := []
        loop parse sHeader, "`n" {
            iColon := InStr(A_LoopField, ":")
            if iColon < 2
                continue
            sName := StrLower(Trim(SubStr(A_LoopField, 1, iColon - 1)))
            sValue := Trim(SubStr(A_LoopField, iColon + 1), " `t")
            switch sName {
                case "date":
                    if sDate = ""
                        sDate := sValue
                case "from":
                    if !lSender
                        oMail.sSender := CMailText.fsAddressText(sValue), lSender := true
                case "to":
                    if !lRecipient
                        oMail.sRecipient := CMailText.fsAddressText(sValue), lRecipient := true
                case "subject":
                    if !lSubject
                        oMail.sSubject := CMailText.fsHeaderText(sValue), lSubject := true
                case "message-id":
                    if !lId
                        oMail.sMessageId := CMailText.fsHeaderText(sValue), lId := true
                case "x-gmail-labels":
                    if !lLabels
                        oMail.aLabels := CMailText.faLabels(sValue), lLabels := true
                case "delivered-to":
                    CMboxParser.fAddUnique(aDelivered, CMailText.fsAddressText(sValue))
                case "x-forwarded-to":
                    for sPart in StrSplit(sValue, ",")
                        CMboxParser.fAddUnique(aForwarded, CMailText.fsAddressText(sPart))
                case "received":
                    if sReceived = ""
                        sReceived := sValue   ; the first (topmost) is the newest hop
            }
        }
        oMail.sDelivered := CMboxParser.fsJoin(aDelivered, ", ")
        oMail.sForwarded := CMboxParser.fsJoin(aForwarded, ", ")
        ; date: Date header, then the newest Received header, then the "From " line
        if sDate != "" && (xUtc := CMailText.fxParseDate(CMailText.fsRaw8(sDate))) != ""
            oMail.xUtc := xUtc, oMail.sDateRaw := CMailText.fsRaw8(sDate), oMail.sDateSource := "Date"
        else if sReceived != "" && (iSemicolon := InStr(sReceived, ";", , -1)) && (xUtc := CMailText.fxParseDate(SubStr(sReceived, iSemicolon + 1))) != ""
            oMail.xUtc := xUtc, oMail.sDateRaw := Trim(SubStr(sReceived, iSemicolon + 1)), oMail.sDateSource := "Received"
        else if (iSpace := InStr(psFromLine, " ", , 6)) && (xUtc := CMailText.fxParseDate(SubStr(psFromLine, iSpace + 1))) != ""
            oMail.xUtc := xUtc, oMail.sDateRaw := Trim(SubStr(psFromLine, iSpace + 1)), oMail.sDateSource := "From"
        else
            oMail.sDateRaw := CMailText.fsRaw8(sDate)
        return oMail
    }

    static fAddUnique(paList, psValue) {
        if psValue = ""
            return
        for sOld in paList
            if sOld = psValue
                return
        paList.Push(psValue)
    }

    static fsJoin(paList, psSeparator) {
        sOut := ""
        for sItem in paList
            sOut .= (A_Index > 1 ? psSeparator : "") sItem
        return sOut
    }
}

; ===========================================================================
;  CMboxIndex — the SQLite index next to the mbox
; ===========================================================================
; Tables:
;   meta(key, value)           schema, app, mbox_name, mbox_size, mbox_sample, created, messages
;   msg(id, offset, size, utc, date_source, date_raw, sender, recipient, subject, delivered_to,
;       forwarded_to, labels, message_id)
;       offset/size: bytes of the e-mail in the mbox (after its "From " line, without the blank line
;       that ends it); utc: Unix seconds used to sort (NULL when no date could be read); date_raw:
;       the date text as it is in the e-mail; labels: the e-mail's labels, one per line.
;   label(id, name)            full label names ("Parent/Child")
;   msg_label(label_id, msg_id)
class CMboxIndex {
    static iSchema := 2   ; 2 (1.1.1): labels decoded before being split; an index of schema 1 is built again
    oDb := "", sDbPath := "", sMboxPath := ""
    oRoot := "", oNoLabel := "", oNodes := "", iFolders := 0
    oRowStmt := "", oRowCache := ""

    static fsDbPath(psMbox) => psMbox ".db"

    ; Fingerprint of the mbox: SHA-256 of its size and of its first and last 64 KiB.
    static fsSample(psMbox) {
        iSize := CFiles.fiSize(psMbox)
        oFile := FileOpen(CFiles.fsLongPath(psMbox), "r -w")
        try {
            iPart := 65536
            oBuf := Buffer(8 + 2 * iPart, 0)
            NumPut("Int64", iSize, oBuf, 0)
            iFirst := oFile.RawRead(oBuf.Ptr + 8, iPart)
            iLast := 0
            if iSize > iPart {
                oFile.Seek(Max(iPart, iSize - iPart), 0)
                iLast := oFile.RawRead(oBuf.Ptr + 8 + iFirst, iPart)
            }
        } finally
            oFile.Close()
        oHasher := foHasherStart(oAlgorithms["SHA256"])
        flHasherUpdate(oHasher, oBuf, 8 + iFirst + iLast)
        return fsHasherFinish(oHasher)
    }

    ; "" when the index at psDb was made from this mbox (same schema, size and fingerprint),
    ; else a short reason.
    static fsCheck(psDb, psMbox) {
        try {
            oDb := CSqlite(psDb, true)
            try {
                if oDb.fsValue("SELECT value FROM meta WHERE key = 'schema'") != String(CMboxIndex.iSchema)
                    return "schema"
                if oDb.fsValue("SELECT value FROM meta WHERE key = 'mbox_size'") != String(CFiles.fiSize(psMbox))
                    return "size"
                if oDb.fsValue("SELECT value FROM meta WHERE key = 'mbox_sample'") != CMboxIndex.fsSample(psMbox)
                    return "content"
            } finally
                oDb.fClose()
        } catch as oErr
            return oErr.Message
        return ""
    }

    ; Reads the whole mbox and writes the index at psDb (through "<psDb>.tmp", moved over psDb at the end).
    ;   pfProgress(iBytesDone, iTotal, iCount) - called now and then; false = cancel.
    ; Returns {lOk, lCanceled, sError, iCount}.
    ;   piStart/piStop/plPart - index only one part of the mbox (see CMboxParser.foParse); a part index
    ;   has no meta rows and no date index (CMboxIndex.foBuildParallel joins the parts).
    static foBuild(psMbox, psDb, pfProgress, piStart := 0, piStop := 0, plPart := false) {
        sTemp := psDb ".tmp"
        CFiles.fDelete(sTemp)
        oResult := {lOk: false, lCanceled: false, sError: "", iCount: 0}
        try {
            oDb := CSqlite(sTemp, false)
        } catch as oErr {
            oResult.sError := oErr.Message
            return oResult
        }
        oState := {iId: 0, oLabels: Map(), iLabelId: 0}
        try {
            CMboxIndex.fCreateSchema(oDb)
            oInsertMsg := oDb.foPrepare("INSERT INTO msg(id, offset, size, utc, date_source, date_raw, sender, recipient, subject, delivered_to, forwarded_to, labels, message_id)"
                . " VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)")
            oInsertLabel := oDb.foPrepare("INSERT INTO label(id, name) VALUES(?, ?)")
            oInsertLink := oDb.foPrepare("INSERT OR IGNORE INTO msg_label(label_id, msg_id) VALUES(?, ?)")

            fOnMessage(poMessage) {
                oMail := CMboxParser.foHeaders(poMessage.sHeader, poMessage.sFromLine)
                iId := ++oState.iId
                sLabels := ""
                for sLabel in oMail.aLabels
                    sLabels .= (A_Index > 1 ? "`n" : "") sLabel
                for iColumn, xValue in [iId, poMessage.iOffset, poMessage.iSize, oMail.xUtc, oMail.sDateSource, oMail.sDateRaw
                    , oMail.sSender, oMail.sRecipient, oMail.sSubject, oMail.sDelivered, oMail.sForwarded, sLabels, oMail.sMessageId]
                    oInsertMsg.fBind(iColumn, xValue, iColumn = 4)
                oInsertMsg.flStep()
                oInsertMsg.fReset()
                for sLabel in oMail.aLabels {
                    if !oState.oLabels.Has(sLabel) {
                        oState.oLabels[sLabel] := ++oState.iLabelId
                        oInsertLabel.fBind(1, oState.iLabelId), oInsertLabel.fBind(2, sLabel)
                        oInsertLabel.flStep(), oInsertLabel.fReset()
                    }
                    oInsertLink.fBind(1, oState.oLabels[sLabel]), oInsertLink.fBind(2, iId)
                    oInsertLink.flStep(), oInsertLink.fReset()
                }
            }

            oParse := CMboxParser.foParse(psMbox, fOnMessage, pfProgress, piStart, piStop)
            oInsertMsg.fFinalize(), oInsertLabel.fFinalize(), oInsertLink.fFinalize()
            oResult.lCanceled := oParse.lCanceled, oResult.iCount := oParse.iCount
            if !oParse.lOk {
                oResult.sError := oParse.sError
                oDb.fClose()
                CFiles.fDelete(sTemp)
                return oResult
            }
            if plPart
                oDb.fExec("COMMIT")
            else
                CMboxIndex.fFinish(oDb, psMbox, oParse.iCount, 1)
            oDb.fClose()
            if (sError := CFiles.fsMoveReplace(sTemp, psDb)) != "" {
                CFiles.fDelete(sTemp)
                oResult.sError := sError
                return oResult
            }
            oResult.lOk := true
        } catch as oErr {
            oResult.sError := oErr.Message
            try oDb.fClose()
            CFiles.fDelete(sTemp)
        }
        return oResult
    }

    ; Fast settings for writing a new index, the tables, and an open transaction.
    static fCreateSchema(poDb) {
        poDb.fExec("PRAGMA page_size = 4096; PRAGMA journal_mode = OFF; PRAGMA synchronous = OFF; PRAGMA temp_store = MEMORY; PRAGMA cache_size = -65536;")
        poDb.fExec("CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);"
            . "CREATE TABLE msg(id INTEGER PRIMARY KEY, offset INTEGER NOT NULL, size INTEGER NOT NULL, utc INTEGER, date_source TEXT, date_raw TEXT,"
            . " sender TEXT, recipient TEXT, subject TEXT, delivered_to TEXT, forwarded_to TEXT, labels TEXT, message_id TEXT);"
            . "CREATE TABLE label(id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);"
            . "CREATE TABLE msg_label(label_id INTEGER NOT NULL, msg_id INTEGER NOT NULL, PRIMARY KEY(label_id, msg_id)) WITHOUT ROWID;")
        poDb.fExec("BEGIN")
    }

    ; Meta rows, date index and commit of a finished index.
    static fFinish(poDb, psMbox, piCount, piJobs) {
        oMeta := poDb.foPrepare("INSERT INTO meta(key, value) VALUES(?, ?)")
        for sKey, sValue in Map("schema", String(CMboxIndex.iSchema), "app", sAppName " " sAppVersion, "mbox_name", CFiles.fsName(psMbox)
            , "mbox_size", String(CFiles.fiSize(psMbox)), "mbox_sample", CMboxIndex.fsSample(psMbox)
            , "created", FormatTime(A_NowUTC, "yyyy-MM-ddTHH:mm:ssZ"), "messages", String(piCount), "jobs", String(piJobs)) {
            oMeta.fBind(1, sKey), oMeta.fBind(2, sValue), oMeta.flStep(), oMeta.fReset()
        }
        oMeta.fFinalize()
        poDb.fExec("CREATE INDEX msg_utc ON msg(utc); COMMIT;")
    }

    ; Indexes the mbox with piJobs processes at once: the file is cut in piJobs equal parts, each process
    ; (this script with /indexpart) writes "<psDb>.part<N>" for the e-mails whose "From " line starts in
    ; its part (an e-mail cut by a boundary is finished by the process of the part before), then the
    ; parts are joined into psDb in file order. Progress files "<part>.progress" hold "bytes count";
    ; "<part>.done" holds "ok count" or "error <text>".
    ;   pfProgress(iBytesDone, iTotal, iCount) - summed over all processes; false = cancel.
    ; Returns {lOk, lCanceled, sError, iCount}.
    static foBuildParallel(psMbox, psDb, piJobs, pfProgress) {
        oResult := {lOk: false, lCanceled: false, sError: "", iCount: 0}
        iTotal := CFiles.fiSize(psMbox)
        aParts := []
        loop piJobs {
            iStart := (A_Index - 1) * iTotal // piJobs
            iStop := A_Index = piJobs ? iTotal : A_Index * iTotal // piJobs
            sPart := psDb ".part" A_Index
            for sSuffix in ["", ".tmp", ".progress", ".done"]
                CFiles.fDelete(sPart sSuffix)
            sArgs := "/indexpart " CMboxIndex.fsQuote(psMbox) " " iStart " " iStop " " CMboxIndex.fsQuote(sPart)
            sCommand := A_IsCompiled ? CMboxIndex.fsQuote(A_ScriptFullPath) " " sArgs
                : CMboxIndex.fsQuote(A_AhkPath) " " CMboxIndex.fsQuote(A_ScriptFullPath) " " sArgs
            iPid := 0
            try Run(sCommand, , "Hide", &iPid)
            catch as oErr {
                CMboxIndex.fStopParts(aParts)
                oResult.sError := oErr.Message
                return oResult
            }
            aParts.Push({sPath: sPart, iPid: iPid, iStart: iStart, iStop: iStop, iBytes: 0, iCount: 0, lDone: false, sStatus: ""})
        }
        ; wait, summing the progress of the parts
        loop {
            iBytes := 0, iCount := 0, lAllDone := true
            for oPart in aParts {
                if !oPart.lDone {
                    try {
                        aValues := StrSplit(Trim(FileRead(CFiles.fsLongPath(oPart.sPath ".progress"))), " ")
                        if aValues.Length = 2
                            oPart.iBytes := Integer(aValues[1]), oPart.iCount := Integer(aValues[2])
                    }
                    if CFiles.flExists(oPart.sPath ".done") {
                        try oPart.sStatus := Trim(FileRead(CFiles.fsLongPath(oPart.sPath ".done"), "UTF-8"))
                        oPart.lDone := true
                    } else if !ProcessExist(oPart.iPid) {
                        Sleep(200)   ; the process may have just written its .done file
                        try oPart.sStatus := Trim(FileRead(CFiles.fsLongPath(oPart.sPath ".done"), "UTF-8"))
                        if oPart.sStatus = ""
                            oPart.sStatus := "error the indexing process ended without a result"
                        oPart.lDone := true
                    }
                }
                lAllDone := lAllDone && oPart.lDone
                iBytes += oPart.lDone && SubStr(oPart.sStatus, 1, 2) = "ok" ? oPart.iStop - oPart.iStart : oPart.iBytes
                iCount += oPart.iCount
            }
            for oPart in aParts
                if oPart.lDone && SubStr(oPart.sStatus, 1, 2) != "ok" {
                    CMboxIndex.fStopParts(aParts)
                    oResult.sError := SubStr(oPart.sStatus, 7)
                    return oResult
                }
            if !pfProgress(iBytes, iTotal, iCount) {
                CMboxIndex.fStopParts(aParts)
                oResult.lCanceled := true
                return oResult
            }
            if lAllDone
                break
            Sleep(250)
        }
        ; join the parts in file order
        sTemp := psDb ".tmp"
        CFiles.fDelete(sTemp)
        try {
            oDb := CSqlite(sTemp, false)
            CMboxIndex.fCreateSchema(oDb)
            oDb.fExec("COMMIT")   ; ATTACH and DETACH cannot run inside a transaction
            iOffset := 0
            for oPart in aParts {
                oDb.fExec("ATTACH DATABASE '" StrReplace(StrLen(oPart.sPath) < 248 ? oPart.sPath : CFiles.fsLongPath(oPart.sPath), "'", "''") "' AS part")
                oDb.fExec("BEGIN; INSERT INTO msg SELECT id + " iOffset ", offset, size, utc, date_source, date_raw, sender, recipient, subject, delivered_to,"
                    . " forwarded_to, labels, message_id FROM part.msg ORDER BY id;"
                    . "INSERT OR IGNORE INTO label(name) SELECT name FROM part.label ORDER BY id;"
                    . "INSERT OR IGNORE INTO msg_label(label_id, msg_id) SELECT l.id, pl.msg_id + " iOffset
                    . " FROM part.msg_label pl JOIN part.label p ON p.id = pl.label_id JOIN label l ON l.name = p.name;")
                iOffset += Integer(oDb.fsValue("SELECT COUNT(*) FROM part.msg"))
                oDb.fExec("COMMIT; DETACH DATABASE part")
            }
            oDb.fExec("BEGIN")
            CMboxIndex.fFinish(oDb, psMbox, iOffset, piJobs)
            oDb.fClose()
            oResult.iCount := iOffset
        } catch as oErr {
            try oDb.fClose()
            CFiles.fDelete(sTemp)
            CMboxIndex.fStopParts(aParts)
            oResult.sError := oErr.Message
            return oResult
        }
        CMboxIndex.fStopParts(aParts)   ; removes the part files
        if (sError := CFiles.fsMoveReplace(sTemp, psDb)) != "" {
            CFiles.fDelete(sTemp)
            oResult.sError := sError
            return oResult
        }
        oResult.lOk := true
        return oResult
    }

    ; Ends the indexing processes still running and deletes the part files.
    static fStopParts(paParts) {
        for oPart in paParts
            if ProcessExist(oPart.iPid)
                ProcessClose(oPart.iPid)
        for oPart in paParts {
            ProcessWaitClose(oPart.iPid, 3)
            for sSuffix in ["", ".tmp", ".progress", ".done"]
                CFiles.fDelete(oPart.sPath sSuffix)
        }
    }

    static fsQuote(psText) => '"' psText '"'

    ; Opens an index (read only: the file is not changed) and loads the folder tree.
    ;   pfStage(sKey) - optional, called before each loading step (CLang key of the step).
    __New(psMbox, psDb, pfStage := "") {
        this.sMboxPath := psMbox, this.sDbPath := psDb, this.fnStage := pfStage
        this.fStage("stStageOpen")
        this.oDb := CSqlite(psDb, true)
        this.oRowStmt := this.oDb.foPrepare("SELECT sender, recipient, subject, utc, size, delivered_to, forwarded_to, labels, offset, date_raw FROM msg WHERE id = ?")
        this.oRowCache := Map()
        this.fLoadTree()
    }

    fClose() {
        if IsObject(this.oRowStmt)
            this.oRowStmt.fFinalize()
        if IsObject(this.oDb)
            this.oDb.fClose()
        this.oRowStmt := "", this.oDb := ""
    }

    ; Folder tree: root (all mail), one node per label path part, "(no label)" when needed.
    ; Node: {sLeaf, sFull, iLabelId, iCount, iBytes, xMin, xMax, aChildren, oParent, lRoot, lNoLabel, hItem}
    fStage(psKey) {
        if HasMethod(this.fnStage)
            this.fnStage.Call(psKey)
    }

    fLoadTree() {
        this.fStage("stStageTotals")
        oStmt := this.oDb.foPrepare("SELECT COUNT(*), COALESCE(SUM(size), 0), MIN(utc), MAX(utc), SUM(utc IS NULL) FROM msg")
        oStmt.flStep()
        this.oRoot := CMboxIndex.foNode("", "", 0, oStmt.fiInt(0), oStmt.fiInt(1), oStmt.fxInt(2), oStmt.fxInt(3))
        this.oRoot.lRoot := true, this.oRoot.iNoDate := oStmt.fxInt(4) = "" ? 0 : oStmt.fiInt(4)
        oStmt.fFinalize()
        this.oNodes := Map()
        this.fStage("stStageFolders")
        oStmt := this.oDb.foPrepare("SELECT l.id, l.name, COUNT(m.id), COALESCE(SUM(m.size), 0), MIN(m.utc), MAX(m.utc)"
            . " FROM label l LEFT JOIN msg_label ml ON ml.label_id = l.id LEFT JOIN msg m ON m.id = ml.msg_id GROUP BY l.id")
        while oStmt.flStep() {
            oNode := this.foLabelNode(oStmt.fsText(1))
            if !IsObject(oNode)
                continue
            oNode.iLabelId := oStmt.fiInt(0), oNode.iCount := oStmt.fiInt(2), oNode.iBytes := oStmt.fiInt(3)
            oNode.xMin := oStmt.fxInt(4), oNode.xMax := oStmt.fxInt(5)
        }
        oStmt.fFinalize()
        this.iFolders := this.oNodes.Count
        ; the labels column is empty exactly when the e-mail has no msg_label row; reading it needs no join
        ; (NOT EXISTS on msg_label had no index on msg_id: one full table scan per e-mail)
        this.fStage("stStageNoLabel")
        oStmt := this.oDb.foPrepare("SELECT COUNT(*), COALESCE(SUM(size), 0), MIN(utc), MAX(utc) FROM msg m"
            . " WHERE COALESCE(m.labels, '') = ''")
        oStmt.flStep()
        this.oNoLabel := ""
        if oStmt.fiInt(0) {
            this.oNoLabel := CMboxIndex.foNode("", "", 0, oStmt.fiInt(0), oStmt.fiInt(1), oStmt.fxInt(2), oStmt.fxInt(3))
            this.oNoLabel.lNoLabel := true, this.oNoLabel.oParent := this.oRoot
        }
        oStmt.fFinalize()
        this.fStage("stStageSort")
        CMboxIndex.fSortChildren(this.oRoot)
        if IsObject(this.oNoLabel)
            this.oRoot.aChildren.Push(this.oNoLabel)
    }

    static foNode(psLeaf, psFull, piLabelId, piCount, piBytes, pxMin, pxMax) {
        return {sLeaf: psLeaf, sFull: psFull, iLabelId: piLabelId, iCount: piCount, iBytes: piBytes, xMin: pxMin, xMax: pxMax
            , aChildren: [], oParent: "", lRoot: false, lNoLabel: false, hItem: 0, iNoDate: 0, sGroup: ""}
    }

    ; Labels Gmail (or an IMAP mail program) sets by itself are kept apart from the user's labels:
    ;   All mail
    ;     Inbox, Starred, Sent        (stay at the top)
    ;     Gmail organization          Important, Chat, Archived, Opened, Unread, Spam…
    ;       Automatically categorized   "Category Updates" shown as "Updates", …
    ;       IMAP_NonJunk, IMAP_Junk…    (keywords of IMAP programs, in a row after the group)
    ;     the user's labels
    static aGmailNames := ["Important", "Importante", "Drafts", "Rascunhos"
        , "Chat", "Chats", "Archived", "Arquivados", "Opened", "Aberto", "Unread", "Não lidos", "Spam", "Trash", "Lixeira"]
    static aCategoryPrefixes := ["Category ", "Categoria "]

    ; Node of a label: inside its group folder when Gmail sets it by itself, else at its path.
    foLabelNode(psName) {
        if InStr(psName, "/")
            return this.foPath(psName)
        for sName in CMboxIndex.aGmailNames
            if psName = sName
                return this.foGroupChild(this.foGroup("Gmail", this.oRoot, 50), psName, psName, 0)
        for sPrefix in CMboxIndex.aCategoryPrefixes
            if StrLen(psName) > StrLen(sPrefix) && SubStr(psName, 1, StrLen(sPrefix)) = sPrefix
                return this.foGroupChild(this.foGroup("Categories", this.foGroup("Gmail", this.oRoot, 50), 100)
                    , psName, SubStr(psName, StrLen(sPrefix) + 1), 0)
        if StrLen(psName) > 5 && SubStr(psName, 1, 5) = "IMAP_"
            return this.foGroupChild(this.foGroup("Gmail", this.oRoot, 50), psName, psName, 150)
        return this.foPath(psName)
    }

    ; Group folder (no label of its own; CLang "group<Key>"), created inside poParent the first time.
    foGroup(psKey, poParent, piRank) {
        sKey := Chr(1) psKey   ; cannot clash with a label path
        if !this.oNodes.Has(sKey) {
            oFolder := CMboxIndex.foNode(psKey, sKey, 0, 0, 0, "", "")
            oFolder.sGroup := psKey, oFolder.iRank := piRank, oFolder.oParent := poParent
            poParent.aChildren.Push(oFolder)
            this.oNodes[sKey] := oFolder
        }
        return this.oNodes[sKey]
    }

    ; Label node inside a group folder; piRank 0 = sorted like any label (Gmail's own ones in Gmail's order).
    foGroupChild(poFolder, psName, psLeaf, piRank) {
        oNode := CMboxIndex.foNode(psLeaf, psName, 0, 0, 0, "", "")
        oNode.oParent := poFolder
        if piRank
            oNode.iRank := piRank
        poFolder.aChildren.Push(oNode)
        this.oNodes[poFolder.sFull "/" psName] := oNode
        return oNode
    }

    ; Node of a full label name, creating the nodes of its path ("A/B/C": A, A/B, A/B/C).
    foPath(psName) {
        oParent := this.oRoot, sFull := "", oNode := ""
        for sPart in StrSplit(psName, "/") {
            if sPart = ""
                continue
            sFull .= (sFull = "" ? "" : "/") sPart
            if !this.oNodes.Has(sFull) {
                oNode := CMboxIndex.foNode(sPart, sFull, 0, 0, 0, "", "")
                oNode.oParent := oParent
                oParent.aChildren.Push(oNode)
                this.oNodes[sFull] := oNode
            }
            oParent := oNode := this.oNodes[sFull]
        }
        return oNode
    }

    ; Sorts children: Gmail's system labels first (in Gmail's order), then the others by name.
    static fSortChildren(poNode) {
        static aSystem := ["Inbox", "Caixa de entrada", "Starred", "Com estrela", "Important", "Importante", "Sent", "Enviados", "Drafts", "Rascunhos"
            , "Chat", "Chats", "Archived", "Arquivados", "Opened", "Aberto", "Unread", "Não lidos", "Spam", "Trash", "Lixeira"]
        static oRank := ""
        if !IsObject(oRank) {
            oRank := Map(), oRank.CaseSense := false
            for iIndex, sName in aSystem
                oRank[sName] := iIndex
        }
        aChildren := poNode.aChildren
        aKeys := []
        for oChild in aChildren {
            iRank := oChild.HasOwnProp("iRank") ? oChild.iRank : oRank.Has(oChild.sLeaf) ? oRank[oChild.sLeaf] : SubStr(oChild.sLeaf, 1, 9) = "Category " || SubStr(oChild.sLeaf, 1, 10) = "Categoria " ? 100 : 200
            aKeys.Push(Format("{:03}", iRank) "`t" (CMboxIndex.flStartsWithSymbol(oChild.sLeaf) ? 1 : 0) "`t"
                . CMboxIndex.fsNaturalKey(StrLower(oChild.sLeaf)) "`t" A_Index)
        }
        sList := ""
        for sKey in aKeys
            sList .= sKey "`n"
        sList := Sort(RTrim(sList, "`n"), "CL")   ; CL = locale order (keys are already lowered)
        aSorted := []
        if sList != ""
            for sLine in StrSplit(sList, "`n")
                aSorted.Push(aChildren[Integer(SubStr(sLine, InStr(sLine, "`t", , -1) + 1))])
        poNode.aChildren := aSorted
        for oChild in aSorted
            CMboxIndex.fSortChildren(oChild)
    }

    ; Sort key that orders numbers by value, like Gmail and Explorer ("9. X" before "10. X"):
    ; every run of digits is padded with zeros to 12 digits (longer runs are left as they are).
    static fsNaturalKey(psText) {
        sKey := "", sDigits := ""
        loop parse psText {
            if IsDigit(A_LoopField) && Ord(A_LoopField) < 128 {
                sDigits .= A_LoopField
                continue
            }
            if sDigits != ""
                sKey .= CMboxIndex.fsPadDigits(sDigits), sDigits := ""
            sKey .= A_LoopField
        }
        return sKey (sDigits != "" ? CMboxIndex.fsPadDigits(sDigits) : "")
    }

    ; True when a name starts with a graphic character beyond ASCII (arrows, emoji, symbols…), not with a
    ; letter or a digit of any script: Gmail lists such labels after all the others.
    static flStartsWithSymbol(psName) {
        if psName = ""
            return false
        sFirst := SubStr(psName, 1, 1)
        if Ord(sFirst) < 128
            return false
        return !IsAlpha(sFirst) && !IsDigit(sFirst)
    }

    static fsPadDigits(psDigits) => StrLen(psDigits) >= 12 ? psDigits : SubStr("000000000000" psDigits, -12)

    ; Ids of the e-mails of a node, sorted (psColumn: sender, recipient, subject, date, size, delivered, labels).
    faIds(poNode, psColumn, plDescending) {
        static oOrder := Map("sender", "m.sender COLLATE NOCASE", "recipient", "m.recipient COLLATE NOCASE", "subject", "m.subject COLLATE NOCASE"
            , "date", "m.utc", "size", "m.size", "delivered", "(COALESCE(m.delivered_to, '') || ' ' || COALESCE(m.forwarded_to, '')) COLLATE NOCASE"
            , "labels", "m.labels COLLATE NOCASE")
        sOrder := " ORDER BY " oOrder[psColumn] (plDescending ? " DESC" : " ASC") ", m.id" (plDescending ? " DESC" : " ASC")
        if poNode.lRoot
            sQuery := "SELECT m.id AS id FROM msg m" sOrder
        else if poNode.lNoLabel
            sQuery := "SELECT m.id AS id FROM msg m WHERE COALESCE(m.labels, '') = ''" sOrder
        else if poNode.iLabelId
            sQuery := "SELECT m.id AS id FROM msg m JOIN msg_label ml ON ml.msg_id = m.id WHERE ml.label_id = " poNode.iLabelId sOrder
        else
            return []
        sIds := this.oDb.fsValue("SELECT group_concat(id) FROM (" sQuery ")")
        return sIds = "" ? [] : StrSplit(sIds, ",")
    }

    ; Fields of one e-mail (cached): {sSender, sRecipient, sSubject, xUtc, iSize, sDelivered, sForwarded, sLabels, iOffset, sDateRaw, sDate}
    foRow(piId) {
        if this.oRowCache.Has(piId)
            return this.oRowCache[piId]
        if this.oRowCache.Count > 3000
            this.oRowCache := Map()
        oStmt := this.oRowStmt
        oStmt.fBind(1, Integer(piId))
        oRow := {sSender: "", sRecipient: "", sSubject: "", xUtc: "", iSize: 0, sDelivered: "", sForwarded: "", sLabels: "", iOffset: 0, sDateRaw: "", sDate: ""}
        if oStmt.flStep() {
            oRow.sSender := oStmt.fsText(0), oRow.sRecipient := oStmt.fsText(1), oRow.sSubject := oStmt.fsText(2)
            oRow.xUtc := oStmt.fxInt(3), oRow.iSize := oStmt.fiInt(4), oRow.sDelivered := oStmt.fsText(5)
            oRow.sForwarded := oStmt.fsText(6), oRow.sLabels := oStmt.fsText(7), oRow.iOffset := oStmt.fiInt(8)
            oRow.sDateRaw := oStmt.fsText(9)
            oRow.sDate := CFormat.fsLocal(oRow.xUtc)
        }
        oStmt.fReset()
        this.oRowCache[piId] := oRow
        return oRow
    }

    ; Display name of a node in the current language.
    static fsNodeName(poNode) => poNode.lRoot ? CLang.fsText("rootName") : poNode.lNoLabel ? CLang.fsText("noLabel")
        : poNode.sGroup != "" ? CLang.fsText("group" poNode.sGroup) : poNode.sLeaf

    ; Label text of a node, as stored in the e-mails ("" for the root and "(no label)").
    static fsNodeLabel(poNode) => poNode.lRoot || poNode.lNoLabel ? "" : poNode.sFull
}

; ===========================================================================
;  CSummary — <name>.mbox.summary.txt
; ===========================================================================
class CSummary {
    static fsPath(psMbox) => psMbox ".summary.txt"

    ; The summary text in the current language.
    static fsText(poIndex) {
        oRoot := poIndex.oRoot
        iSize := CFiles.fiSize(poIndex.sMboxPath)
        sText := CLang.fsText("sumTitle", sAppName, sAppVersion) "`r`n"
        sText .= CLang.fsText("sumFile", poIndex.sMboxPath) "`r`n"
        sText .= CLang.fsText("sumSize", CFormat.fsBytes(iSize), CFormat.fsNumber(iSize)) "`r`n"
        sText .= CLang.fsText("sumGenerated", FormatTime(A_Now, "yyyy-MM-dd HH:mm:ss"), CFormat.fsZoneNow()) "`r`n`r`n"
        sText .= CLang.fsText("sumNote1") "`r`n" CLang.fsText("sumNote2") "`r`n" CLang.fsText("sumNote3") "`r`n`r`n"
        sText .= CLang.fsText("sumRoot", CMboxIndex.fsNodeName(oRoot), CLang.fsEmails(oRoot.iCount), CFormat.fsNumber(poIndex.iFolders)
            , CFormat.fsBytes(oRoot.iBytes), CFormat.fsNumber(oRoot.iBytes)) CSummary.fsDates(oRoot) "`r`n"
        for oChild in oRoot.aChildren
            sText .= CSummary.fsBranch(oChild, "", A_Index = oRoot.aChildren.Length)
        sText .= "`r`n" CLang.fsText("sumNewest", oRoot.xMax = "" ? "-" : CFormat.fsLocal(oRoot.xMax)) "`r`n"
        sText .= CLang.fsText("sumOldest", oRoot.xMin = "" ? "-" : CFormat.fsLocal(oRoot.xMin)) "`r`n"
        if oRoot.iNoDate
            sText .= CLang.fsText("sumNoDate", CFormat.fsNumber(oRoot.iNoDate)) "`r`n"
        return sText
    }

    ; One node and its subtree as tree lines ("├── ", "└── ", "│   ").
    static fsBranch(poNode, psIndent, plLast) {
        sLine := psIndent (plLast ? "└── " : "├── ") CLang.fsText("sumNode", CMboxIndex.fsNodeName(poNode)
            , CLang.fsEmails(poNode.iCount), CFormat.fsBytes(poNode.iBytes)) CSummary.fsDates(poNode) "`r`n"
        sIndent := psIndent (plLast ? "    " : "│   ")
        for oChild in poNode.aChildren
            sLine .= CSummary.fsBranch(oChild, sIndent, A_Index = poNode.aChildren.Length)
        return sLine
    }

    static fsDates(poNode) => poNode.xMin = "" ? "" : CLang.fsText("sumDates", CFormat.fsLocal(poNode.xMin), CFormat.fsLocal(poNode.xMax))

    ; Writes the summary (UTF-8 with BOM). Returns "" or the error text.
    static fsWrite(poIndex) => CFiles.fsWriteText(CSummary.fsPath(poIndex.sMboxPath), CSummary.fsText(poIndex), true)
}

; ===========================================================================
;  CChecksum — one sidecar listing the mbox, its index and its summary
; ===========================================================================
class CChecksum {
    static lCancel := false

    static fsPath(psMbox, psAlgorithm) => psMbox "." oAlgorithms[psAlgorithm].sExtension

    ; Hex digest of a file ("" with psError = "canceled", "unsupported" or a message).
    ;   pfProgress(sName, iPercent)
    static fsHashFile(psPath, psAlgorithm, pfProgress, &psError) {
        static oChunk := Buffer(4 * 1024 * 1024)
        psError := ""
        if !(oHasher := foHasherStart(oAlgorithms[psAlgorithm])) {
            psError := "unsupported"
            return ""
        }
        try {
            oFile := FileOpen(CFiles.fsLongPath(psPath), "r -w")
        } catch as oErr {
            fHasherFree(oHasher)
            psError := oErr.Message
            return ""
        }
        try {
            iTotal := oFile.Length, iDone := 0, iLast := 0, sName := CFiles.fsName(psPath)
            loop {
                if CChecksum.lCancel {
                    psError := "canceled"
                    return ""
                }
                iRead := oFile.RawRead(oChunk, oChunk.Size)
                if iRead <= 0
                    break
                flHasherUpdate(oHasher, oChunk, iRead)
                iDone += iRead
                if A_TickCount - iLast > 250 {
                    iLast := A_TickCount
                    pfProgress(sName, iTotal ? Floor(iDone * 100 / iTotal) : 100)
                }
            }
            return fsHasherFinish(oHasher)
        } finally {
            oFile.Close()
            fHasherFree(oHasher)
        }
    }

    ; Writes the sidecar for the files in paFiles (full paths, same folder). Returns "" or the error text
    ; ("canceled" when cancelled).
    static fsWrite(psSidecar, psAlgorithm, paFiles, pfProgress) {
        CChecksum.lCancel := false
        sText := ""
        for sPath in paFiles {
            sHash := CChecksum.fsHashFile(sPath, psAlgorithm, pfProgress, &sError)
            if sHash = ""
                return sError = "unsupported" ? CLang.fsText("errAlgorithm", oAlgorithms[psAlgorithm].sDisplay) : sError
            sName := CFiles.fsName(sPath)
            if psAlgorithm = "CRC32"
                sText .= sName " " StrUpper(sHash) "`n"            ; SFV
            else
                sText .= (psAlgorithm = "XXH3" ? "XXH3_" : "") sHash "  " sName "`n"   ; GNU / xxhsum
        }
        return CFiles.fsWriteText(psSidecar, sText, false)
    }
}

; ===========================================================================
;  CEmlExport — e-mails as .eml files
; ===========================================================================
class CEmlExport {
    static sForbidden := '<>:"/\|?*'
    static oLookalike := Map('<', '＜', '>', '＞', ':', '：', '"', '＂', '/', '⧸', '\', '⧹', '|', '｜', '?', '？', '*', '＊')
    static lCancel := false

    ; "YYYYMMDD_HHMMSS Subject" with forbidden characters made legal (look-alikes), no control
    ; characters and no dot or space at the end.
    static fsBaseName(poRow) {
        sSubject := ""
        loop parse poRow.sSubject {
            iCode := Ord(A_LoopField)
            if iCode < 0x20 || iCode = 0x7F
                sSubject .= " "
            else if InStr(CEmlExport.sForbidden, A_LoopField, true)
                sSubject .= CEmlExport.oLookalike[A_LoopField]
            else
                sSubject .= A_LoopField
        }
        sSubject := Trim(sSubject)
        while InStr(sSubject, "  ")
            sSubject := StrReplace(sSubject, "  ", " ")
        if StrLen(sSubject) > 150
            sSubject := SubStr(sSubject, 1, 150)
        ; do not leave half of a surrogate pair at the cut
        if StrLen(sSubject) && (Ord(SubStr(sSubject, -1)) & 0xFC00) = 0xD800
            sSubject := SubStr(sSubject, 1, -1)
        sSubject := RTrim(sSubject, " .")
        sName := CFormat.fsStamp(poRow.xUtc)
        return sSubject = "" ? sName : sName " " sSubject
    }

    ; Exports the e-mails paIds of poIndex to psFolder. pfProgress(iDone, iTotal).
    ; Returns {iDone, aFailed (texts), lCanceled}.
    static foExport(poIndex, paIds, psFolder, pfProgress) {
        CEmlExport.lCancel := false
        oResult := {iDone: 0, aFailed: [], lCanceled: false}
        try oMbox := FileOpen(CFiles.fsLongPath(poIndex.sMboxPath), "r -w")
        catch as oErr {
            oResult.aFailed.Push(oErr.Message)
            return oResult
        }
        oUsed := Map(), oUsed.CaseSense := false
        iLast := 0
        try {
            for iIndex, sId in paIds {
                if CEmlExport.lCancel {
                    oResult.lCanceled := true
                    break
                }
                if A_TickCount - iLast > 200 {
                    iLast := A_TickCount
                    pfProgress(iIndex, paIds.Length)
                }
                oRow := poIndex.foRow(sId)
                sBase := CEmlExport.fsBaseName(oRow)
                sPath := psFolder "\" sBase ".eml", iNumber := 1
                while oUsed.Has(sPath) || CFiles.flExists(sPath) {
                    iNumber += 1
                    sPath := psFolder "\" sBase " (" iNumber ").eml"
                }
                oUsed[sPath] := true
                sError := CEmlExport.fsWriteOne(oMbox, oRow, sPath)
                if sError != ""
                    oResult.aFailed.Push(CFiles.fsName(sPath) ": " sError)
                else
                    oResult.iDone++
            }
        } finally
            oMbox.Close()
        return oResult
    }

    ; Writes one e-mail: its bytes from the mbox with ">From " unescaped (one ">" removed from lines
    ; matching ^>+From ). Created and modified dates = the e-mail's date. Returns "" or the error text.
    static fsWriteOne(poMbox, poRow, psPath) {
        try {
            iSize := poRow.iSize
            oBuf := Buffer(Max(iSize, 1))
            poMbox.Seek(poRow.iOffset, 0)
            if poMbox.RawRead(oBuf, iSize) != iSize
                return "read error"
            sText := StrGet(oBuf, -iSize, "CP28591")
            oOut := FileOpen(CFiles.fsLongPath(psPath), "w", "UTF-8-RAW")
            try {
                iStart := 0, iPos := 1   ; iStart: 0-based offset of the next byte to write
                if SubStr(sText, 1, 1) = ">" && RegExMatch(SubStr(sText, 1, 64), "^>+From ")
                    iStart := 1
                while (iFound := InStr(sText, "`n>", true, iPos)) {
                    sAfter := SubStr(sText, iFound + 1, 40)
                    if RegExMatch(sAfter, "^>+From ") {
                        ; write up to and including the "\n" (0-based offset iFound - 1), skip the ">"
                        oOut.RawWrite(oBuf.Ptr + iStart, iFound - iStart)
                        iStart := iFound + 1
                    }
                    iPos := iFound + 1
                }
                if iSize > iStart
                    oOut.RawWrite(oBuf.Ptr + iStart, iSize - iStart)
            } finally
                oOut.Close()
            if poRow.xUtc != ""
                CFiles.fsSetTimes(psPath, CFormat.fiFileTime(poRow.xUtc), CFormat.fiFileTime(poRow.xUtc))
            return ""
        } catch as oErr
            return oErr.Message
    }
}

; ===========================================================================
;  CSettings — MboxBrowser.ini next to the script
; ===========================================================================
class CSettings {
    static sPath := A_ScriptDir "\MboxBrowser.ini"

    static fsRead(psKey, psDefault) {
        try return IniRead(CSettings.sPath, "Settings", psKey, psDefault)
        return psDefault
    }

    static fWrite(psKey, psValue) {
        try IniWrite(psValue, CSettings.sPath, "Settings", psKey)
    }
}

; ===========================================================================
;  CMainWindow — the window
; ===========================================================================
class CMainWindow {
    static oGui := "", oLblFile := "", oEdFile := "", oBtnBrowse := "", oBtnOpen := "", oLblColumns := "", aChecks := []
    static oTree := "", oLv := "", oBtnSummary := "", oBtnChecksum := "", oBtnDates := "", oBtnExport := "", oBtnCancel := ""
    static oDdlJobs := "", iIndexStart := 0, iIndexJobs := 1
    static oDdlChecksum := "", oDdlUnits := "", oDdlNumbers := "", oDdlLang := "", oSb := ""
    static oIndex := "", sMbox := "", oNode := "", aIds := [], oNodeOfItem := Map()
    static sSortColumn := "date", lSortDescending := true, lBusy := false, lCancel := false
    static aColumnKeys := ["sender", "recipient", "subject", "date", "size", "delivered", "labels"]
    static aColumnTitles := ["colSender", "colRecipient", "colSubject", "colDate", "colSize", "colDelivered", "colLabels"]
    static aColumnWidths := [230, 230, 420, 135, 80, 230, 420]

    static fCreate(psFile) {
        if !A_IsCompiled && FileExist(A_ScriptDir "\MboxBrowser.ico")
            TraySetIcon(A_ScriptDir "\MboxBrowser.ico")
        oGui := Gui("+Resize +MinSize1320x560", CLang.fsText("appTitle"))
        CMainWindow.oGui := oGui
        oGui.SetFont("s9", "Segoe UI")
        oGui.OnEvent("Size", (poGui, piMinMax, piWidth, piHeight) => (CMainWindow.fOnSize(piMinMax, piWidth, piHeight), fScheduleRepaint(poGui.Hwnd)))
        oGui.OnEvent("Close", (*) => ExitApp())
        oGui.OnEvent("DropFiles", (poGui, poCtrl, paFiles, *) => CMainWindow.fOpenFile(paFiles[1]))

        CMainWindow.oLblFile := oGui.Add("Text", "x10 y14 w90")
        CMainWindow.oEdFile := oGui.Add("Edit", "x100 y10 w800 h23 -Multi", psFile)
        CMainWindow.oBtnBrowse := oGui.Add("Button", "x906 y9 w36 h25", "…")
        CMainWindow.oBtnBrowse.OnEvent("Click", (*) => CMainWindow.fOnBrowse())
        CMainWindow.oBtnOpen := oGui.Add("Button", "x948 y9 w100 h25 Default")
        CMainWindow.oBtnOpen.OnEvent("Click", (*) => CMainWindow.fOpenFile(CMainWindow.oEdFile.Value))

        CMainWindow.oLblColumns := oGui.Add("Text", "x400 y46 w70")
        CMainWindow.aChecks := []
        loop CMainWindow.aColumnKeys.Length {
            oCheck := oGui.Add("CheckBox", "x+8 yp w110 Checked")
            oCheck.OnEvent("Click", CMainWindow.fOnColumnCheck.Bind(CMainWindow, A_Index))
            CMainWindow.aChecks.Push(oCheck)
        }

        CMainWindow.oTree := oGui.Add("TreeView", "x10 y70 w360 h500")
        CMainWindow.oTree.OnEvent("ItemSelect", (poCtrl, phItem) => CMainWindow.fOnTreeSelect(phItem))

        ; virtual list (LVS_OWNERDATA): rows are asked for with LVN_GETDISPINFO, so folders with
        ; hundreds of thousands of e-mails show at once
        CMainWindow.oLv := oGui.Add("ListView", "x380 y70 w900 h500 +0x1000 NoSort +LV0x10000", ["1", "2", "3", "4", "5", "6", "7"])
        oLv := CMainWindow.oLv
        loop CMainWindow.aColumnKeys.Length
            oLv.ModifyCol(A_Index, CMainWindow.aColumnWidths[A_Index] (CMainWindow.aColumnKeys[A_Index] = "size" ? " Right" : ""))
        oLv.OnNotify(-177, (poCtrl, plParam) => CMainWindow.fOnGetDispInfo(plParam))   ; LVN_GETDISPINFOW
        oLv.OnNotify(-12, (poCtrl, plParam) => CMainWindow.fiOnCustomDraw(plParam))     ; NM_CUSTOMDRAW: stripes
        oLv.OnNotify(-155, (poCtrl, plParam) => CMainWindow.fOnListKey(plParam))        ; LVN_KEYDOWN: Ctrl+A
        oLv.OnEvent("ColClick", (poCtrl, piColumn) => CMainWindow.fOnColumnClick(piColumn))
        oLv.OnEvent("ContextMenu", (*) => CMainWindow.fShowListMenu())

        CMainWindow.oBtnSummary := oGui.Add("Button", "x10 y600 w150 h28")
        CMainWindow.oBtnSummary.OnEvent("Click", (*) => CMainWindow.fOnSummary())
        CMainWindow.oBtnChecksum := oGui.Add("Button", "x+6 yp w190 h28")
        CMainWindow.oBtnChecksum.OnEvent("Click", (*) => CMainWindow.fOnChecksum())
        CMainWindow.oBtnDates := oGui.Add("Button", "x+6 yp w180 h28")
        CMainWindow.oBtnDates.OnEvent("Click", (*) => CMainWindow.fOnDates())
        CMainWindow.oBtnExport := oGui.Add("Button", "x+6 yp w120 h28")
        CMainWindow.oBtnExport.OnEvent("Click", (*) => CMainWindow.fOnExport())
        CMainWindow.oBtnCancel := oGui.Add("Button", "x+6 yp w90 h28 Disabled")
        CMainWindow.oBtnCancel.OnEvent("Click", (*) => CMainWindow.fOnCancel())

        ; footer, right to left: language, number format, byte units, checksum algorithm, indexing jobs
        CMainWindow.oDdlJobs := oGui.Add("DropDownList", "x600 y602 w80", ["-"])
        CMainWindow.oDdlJobs.OnEvent("Change", (*) => CSettings.fWrite("IndexJobs", CMainWindow.oDdlJobs.Value))
        aAlgorithmNames := []
        for sKey in aAlgorithmOrder
            aAlgorithmNames.Push(oAlgorithms[sKey].sDisplay)
        CMainWindow.oDdlChecksum := oGui.Add("DropDownList", "x700 y602 w120", aAlgorithmNames)
        CMainWindow.oDdlChecksum.OnEvent("Change", (*) => CSettings.fWrite("ChecksumAlgorithm", CMainWindow.fsAlgorithm()))
        CMainWindow.oDdlUnits := oGui.Add("DropDownList", "x+6 yp w160", ["-", "-"])
        CMainWindow.oDdlUnits.OnEvent("Change", (*) => CMainWindow.fOnFormat())
        CMainWindow.oDdlNumbers := oGui.Add("DropDownList", "x+6 yp w115", ["-", "-"])
        CMainWindow.oDdlNumbers.OnEvent("Change", (*) => CMainWindow.fOnFormat())
        CMainWindow.oDdlLang := oGui.Add("DropDownList", "x+6 yp w95", ["English", "Português"])
        CMainWindow.oDdlLang.OnEvent("Change", (*) => CMainWindow.fOnLanguage())

        CMainWindow.oSb := oGui.Add("StatusBar")

        ; settings
        sAlgorithm := CSettings.fsRead("ChecksumAlgorithm", "SHA256")
        iChoice := 4
        for iIndex, sKey in aAlgorithmOrder
            if sKey = sAlgorithm
                iChoice := iIndex
        CMainWindow.oDdlChecksum.Value := iChoice
        CMainWindow.oDdlLang.Value := CLang.sLang = "pt" ? 2 : 1
        CMainWindow.fApplyTexts()
        CMainWindow.oDdlUnits.Value := CFormat.sUnits = "si" ? 2 : 1
        CMainWindow.oDdlNumbers.Value := CFormat.sNumbers = "us" ? 2 : 1
        CMainWindow.fUpdateButtons()

        oGui.Show("w1320 h760 Hide")
        CStatusVersion.fSetup(CMainWindow.oSb)
        oGui.Show("Maximize")   ; always opens maximized; the layout follows any later size
        ; the first ShowWindow of a process may take the start-up show mode instead (seen when started
        ; from Explorer): maximize again, then lay out from the real client size
        if WinGetMinMax(oGui.Hwnd) != 1
            WinMaximize(oGui.Hwnd)
        CMainWindow.fRelayout()
        SetTimer(() => CMainWindow.fRelayout(), -200)
        CMainWindow.fSetStatus(CLang.fsText("stReady"))
    }

    ; Re-applies every text in the current language.
    static fApplyTexts() {
        CMainWindow.oGui.Title := CLang.fsText("appTitle") (CMainWindow.sMbox != "" ? " — " CFiles.fsName(CMainWindow.sMbox) : "")
        CMainWindow.oLblFile.Text := CLang.fsText("lblFile")
        CMainWindow.oBtnOpen.Text := CLang.fsText("btnOpen")
        CMainWindow.oLblColumns.Text := CLang.fsText("lblColumns")
        for iIndex, oCheck in CMainWindow.aChecks
            oCheck.Text := CLang.fsText(CMainWindow.aColumnTitles[iIndex])
        loop CMainWindow.aColumnKeys.Length
            CMainWindow.oLv.ModifyCol(A_Index, , CLang.fsText(CMainWindow.aColumnTitles[A_Index]))
        CMainWindow.fShowSortArrow()
        CMainWindow.oBtnSummary.Text := CLang.fsText("btnSummary")
        CMainWindow.oBtnChecksum.Text := CLang.fsText("btnChecksum")
        CMainWindow.oBtnDates.Text := CLang.fsText("btnDates")
        CMainWindow.oBtnExport.Text := CLang.fsText("btnExport")
        CMainWindow.oBtnCancel.Text := CLang.fsText("btnCancel")
        CMainWindow.fSetListItems(CMainWindow.oDdlUnits, ["unitsBinary", "unitsSI"])
        CMainWindow.fSetListItems(CMainWindow.oDdlNumbers, ["numbersEU", "numbersUS"])
        iJobs := CMainWindow.oDdlJobs.Value
        CMainWindow.oDdlJobs.Delete()
        aJobs := []
        loop 16
            aJobs.Push(A_Index = 1 ? CLang.fsText("jobs1") : CLang.fsText("jobsN", A_Index))
        CMainWindow.oDdlJobs.Add(aJobs)
        if !iJobs {   ; first time: from the INI, else up to 4 (never more than the processors)
            iCores := Integer(EnvGet("NUMBER_OF_PROCESSORS") || 1)
            iJobs := CSettings.fsRead("IndexJobs", "")
            iJobs := IsInteger(iJobs) && iJobs >= 1 && iJobs <= 16 ? Integer(iJobs) : Max(1, Min(4, iCores))
        }
        CMainWindow.oDdlJobs.Value := iJobs
        CMainWindow.fRefreshTreeTexts()
        if CMainWindow.oGui.Hwnd && DllCall("IsWindowVisible", "Ptr", CMainWindow.oGui.Hwnd)
            CMainWindow.fLayoutChecks()
    }

    ; Replaces the items of a drop-down list keeping the chosen position.
    static fSetListItems(poDdl, paKeys) {
        iValue := poDdl.Value
        poDdl.Delete()
        aTexts := []
        for sKey in paKeys
            aTexts.Push(CLang.fsText(sKey))
        poDdl.Add(aTexts)
        poDdl.Value := iValue ? iValue : 1
    }

    ; Lays the controls out for the current client size.
    static fRelayout() {
        if !WinExist(CMainWindow.oGui.Hwnd) || WinGetMinMax(CMainWindow.oGui.Hwnd) = -1
            return
        CMainWindow.oGui.GetClientPos(, , &iWidth, &iHeight)
        CMainWindow.fOnSize(WinGetMinMax(CMainWindow.oGui.Hwnd), iWidth, iHeight)
        ; repaint everything: moved lists left images of themselves where they were
        DllCall("RedrawWindow", "Ptr", CMainWindow.oGui.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x585)   ; INVALIDATE|ERASE|ALLCHILDREN|UPDATENOW|FRAME
    }

    static fOnSize(piMinMax, piWidth, piHeight) {
        if piMinMax = -1
            return
        CMainWindow.oSb.GetPos(, , , &iSbHeight)
        iTreeWidth := Round(Max(280, Min(520, piWidth * 0.24)))
        iListX := 10 + iTreeWidth + 8
        iButtonY := piHeight - iSbHeight - 36
        ; footer: buttons from the left, lists from the right; when they would overlap (narrow window),
        ; the buttons go one row up
        aButtons := [CMainWindow.oBtnSummary, CMainWindow.oBtnChecksum, CMainWindow.oBtnDates, CMainWindow.oBtnExport, CMainWindow.oBtnCancel]
        aLists := [CMainWindow.oDdlLang, CMainWindow.oDdlNumbers, CMainWindow.oDdlUnits, CMainWindow.oDdlChecksum, CMainWindow.oDdlJobs]
        iButtonsWidth := 0, iListsWidth := 0
        for oButton in aButtons {
            oButton.GetPos(, , &iWidth)
            iButtonsWidth += iWidth + 6
        }
        for oDdl in aLists {
            oDdl.GetPos(, , &iWidth)
            iListsWidth += iWidth + 6
        }
        iListY := iButtonY + 3
        if 10 + iButtonsWidth + 12 + iListsWidth > piWidth - 10
            iButtonY -= 34
        iTop := 70
        iListHeight := Max(100, iButtonY - 8 - iTop)
        CMainWindow.oEdFile.Move(100, 10, piWidth - 100 - 10 - 36 - 6 - 100 - 6)
        CMainWindow.oBtnBrowse.Move(piWidth - 10 - 100 - 6 - 36, 9)
        CMainWindow.oBtnOpen.Move(piWidth - 10 - 100, 9)
        CMainWindow.oTree.Move(10, iTop, iTreeWidth, iListHeight)
        CMainWindow.oLv.Move(iListX, iTop, piWidth - iListX - 10, iListHeight)
        iX := 10
        for oButton in aButtons {
            oButton.GetPos(, , &iWidth)
            oButton.Move(iX, iButtonY)
            iX += iWidth + 6
        }
        iX := piWidth - 10
        for oDdl in aLists {
            oDdl.GetPos(, , &iWidth)
            iX -= iWidth
            oDdl.Move(iX, iListY)
            iX -= 6
        }
        CMainWindow.fLayoutChecks()
        CStatusVersion.fLayout(CMainWindow.oSb, piWidth)
    }

    ; Column check boxes in a row above the list, each as wide as its text.
    static fLayoutChecks() {
        CMainWindow.oLv.GetPos(&iX)
        CMainWindow.oLblColumns.Move(iX, 46, CMainWindow.fiTextWidth(CMainWindow.oLblColumns.Text) + 8)
        iX += CMainWindow.fiTextWidth(CMainWindow.oLblColumns.Text) + 14
        for oCheck in CMainWindow.aChecks {
            iWidth := CMainWindow.fiTextWidth(oCheck.Text) + 26
            oCheck.Move(iX, 44, iWidth, 20)
            iX += iWidth + 10
        }
    }

    ; Width of a text in the window's font, in GUI units.
    static fiTextWidth(psText) {
        hWnd := CMainWindow.oLblFile.Hwnd
        hFont := SendMessage(0x31, 0, 0, hWnd)   ; WM_GETFONT
        hDC := DllCall("GetDC", "Ptr", hWnd, "Ptr")
        hOld := DllCall("SelectObject", "Ptr", hDC, "Ptr", hFont, "Ptr")
        oSize := Buffer(8, 0)
        DllCall("GetTextExtentPoint32W", "Ptr", hDC, "Str", psText, "Int", StrLen(psText), "Ptr", oSize)
        DllCall("SelectObject", "Ptr", hDC, "Ptr", hOld)
        DllCall("ReleaseDC", "Ptr", hWnd, "Ptr", hDC)
        return Round(NumGet(oSize, 0, "Int") * 96 / A_ScreenDPI)
    }

    static fSetStatus(psText) => CMainWindow.oSb.SetText(psText, 1)

    static fsAlgorithm() => aAlgorithmOrder[CMainWindow.oDdlChecksum.Value]

    ; ---------------------------------------------------------------- busy state
    static fSetBusy(plBusy) {
        CMainWindow.lBusy := plBusy
        if plBusy
            CMainWindow.lCancel := false
        for oCtrl in [CMainWindow.oEdFile, CMainWindow.oBtnBrowse, CMainWindow.oBtnOpen, CMainWindow.oDdlChecksum, CMainWindow.oDdlJobs, CMainWindow.oTree]
            oCtrl.Enabled := !plBusy
        CMainWindow.oBtnCancel.Enabled := plBusy
        if !plBusy
            CTaskbarProgress.fClear(CMainWindow.oGui.Hwnd)
        CMainWindow.fUpdateButtons()
    }

    ; Buttons are enabled only when they can run.
    static fUpdateButtons() {
        lReady := IsObject(CMainWindow.oIndex) && !CMainWindow.lBusy
        CMainWindow.oBtnSummary.Enabled := lReady
        CMainWindow.oBtnChecksum.Enabled := lReady
        CMainWindow.oBtnDates.Enabled := lReady && CMainWindow.oIndex.oRoot.xMin != ""
        CMainWindow.oBtnExport.Enabled := lReady && CMainWindow.aIds.Length > 0
    }

    static fOnCancel() {
        CMainWindow.lCancel := true
        CChecksum.lCancel := true
        CEmlExport.lCancel := true
    }

    ; ---------------------------------------------------------------- file
    static fOnBrowse() {
        CMainWindow.oGui.Opt("+OwnDialogs")
        sStart := CFiles.fsNormalizeFile(CMainWindow.oEdFile.Value)
        if sStart = "" {
            sDir := CFolderPicker.fsStartFolder(CFiles.fsDir(CFiles.fsPlain(Trim(CMainWindow.oEdFile.Value, " `t`""))))
            sStart := sDir != "" ? sDir "\" : CFolderPicker.sThisPcClsid
        }
        sFile := FileSelect(3, sStart, CLang.fsText("pickFile"), CLang.fsText("pickFilter"))
        if sFile != ""
            CMainWindow.fOpenFile(sFile)
    }

    ; Opens an mbox: uses its index when it matches, else reads the mbox and writes the index.
    static fOpenFile(psPath) {
        if CMainWindow.lBusy
            return
        CMainWindow.oGui.Opt("+OwnDialogs")
        sPath := CFiles.fsNormalizeFile(psPath)
        if sPath = "" {
            MsgBox(CLang.fsText("errNoFile", psPath), CLang.fsText("appTitle"), "Icon!")
            return
        }
        if !CSqlite.flLoad() {
            MsgBox(CLang.fsText("errNoSqlite"), CLang.fsText("appTitle"), "Icon!")
            return
        }
        if !CMainWindow.flLooksLikeMbox(sPath) {
            MsgBox(CLang.fsText("errNotMbox", sPath), CLang.fsText("appTitle"), "Icon!")
            return
        }
        CMainWindow.fCloseIndex()
        CLoadLog.fStart(sPath)
        CMainWindow.oEdFile.Value := sPath
        CMainWindow.sMbox := sPath
        CMainWindow.fApplyTexts()
        sDb := CMboxIndex.fsDbPath(sPath), sNote := ""
        if !CFiles.flExists(sDb) && !CFiles.flFolderWritable(sPath) {
            sDb := CMainWindow.fsTempDbPath(sPath)
            sNote := CLang.fsText("stIndexTemp", CFiles.fsDir(sDb))
        }
        lBuild := true
        if CFiles.flExists(sDb) {
            CMainWindow.fStage("stStageCheck")
            sReason := CMboxIndex.fsCheck(sDb, sPath)
            CLoadLog.fWrite("check result: " (sReason = "" ? "ok" : sReason))
            if sReason = ""
                lBuild := false
            else if MsgBox(CLang.fsText("askRebuild", sDb), CLang.fsText("appTitle"), "YesNo Icon?") != "Yes" {
                CMainWindow.sMbox := ""
                CMainWindow.fApplyTexts()
                return
            }
        }
        if lBuild {
            CMainWindow.fSetBusy(true)
            iJobs := CFiles.fiSize(sPath) < 32 * 1024 * 1024 ? 1 : CMainWindow.oDdlJobs.Value
            CMainWindow.iIndexStart := A_TickCount, CMainWindow.iIndexJobs := iJobs
            fProgress := (piDone, piTotal, piCount) => CMainWindow.flIndexProgress(piDone, piTotal, piCount)
            if iJobs > 1
                oResult := CMboxIndex.foBuildParallel(sPath, sDb, iJobs, fProgress)
            else
                oResult := CMboxIndex.foBuild(sPath, sDb, fProgress)
            CMainWindow.fSetBusy(false)
            CLoadLog.fWrite("index build: ok=" oResult.lOk " e-mails=" oResult.iCount " jobs=" iJobs (oResult.sError = "" ? "" : " error=" oResult.sError))
            if !oResult.lOk {
                CMainWindow.sMbox := ""
                CMainWindow.fApplyTexts()
                if oResult.lCanceled
                    CMainWindow.fSetStatus(CLang.fsText("stCanceled"))
                else
                    MsgBox(CLang.fsText(oResult.sError = "notmbox" ? "errNotMbox" : "errIndex", oResult.sError = "notmbox" ? sPath : oResult.sError)
                        , CLang.fsText("appTitle"), "Icon!")
                return
            }
        }
        try {
            CMainWindow.oIndex := CMboxIndex(sPath, sDb, (psKey) => CMainWindow.fStage(psKey))
        } catch as oErr {
            CLoadLog.fWrite("open failed: " oErr.Message)
            MsgBox(CLang.fsText("errIndex", oErr.Message), CLang.fsText("appTitle"), "Icon!")
            return
        }
        CSettings.fWrite("LastFile", sPath)
        CLoadLog.fWrite("e-mails=" CMainWindow.oIndex.oRoot.iCount " folders=" CMainWindow.oIndex.iFolders
            . " no-label=" (IsObject(CMainWindow.oIndex.oNoLabel) ? CMainWindow.oIndex.oNoLabel.iCount : 0))
        CMainWindow.fStage("stStageTree")
        CMainWindow.fFillTree()
        CLoadLog.fWrite("ready: " CMainWindow.aIds.Length " rows in the list")
        sDone := CLang.fsEmails(CMainWindow.oIndex.oRoot.iCount)
        if lBuild {
            fSeconds := Max(0.001, (A_TickCount - CMainWindow.iIndexStart) / 1000)
            CMainWindow.fSetStatus(CLang.fsText("stIndexed", CMainWindow.fsDuration(fSeconds), sDone
                , CFormat.fsBytes(Round(CFiles.fiSize(sPath) / fSeconds)), CFormat.fsNumber(CMainWindow.oIndex.oRoot.iCount / fSeconds, 1)
                , CMainWindow.fsJobs(CMainWindow.iIndexJobs)) sNote)
        } else
            CMainWindow.fSetStatus(CLang.fsText("stLoaded", sDone) sNote)
        SetTimer(() => IsObject(CMainWindow.oNode) ? CMainWindow.fShowNodeStatus() : "", -2500)
    }

    ; True when the file starts with "From ".
    static flLooksLikeMbox(psPath) {
        try {
            oFile := FileOpen(CFiles.fsLongPath(psPath), "r -w")
            oBuf := Buffer(5, 0)
            iRead := oFile.RawRead(oBuf, 5)
            oFile.Close()
            return iRead = 5 && StrGet(oBuf, 5, "CP28591") == "From "
        }
        return false
    }

    ; Index path in %TEMP% for an mbox whose folder cannot be written.
    static fsTempDbPath(psMbox) {
        oHasher := foHasherStart(oAlgorithms["SHA256"])
        oBuf := Buffer(StrPut(StrLower(psMbox), "UTF-16"))
        StrPut(StrLower(psMbox), oBuf, "UTF-16")
        flHasherUpdate(oHasher, oBuf, oBuf.Size)
        sDir := A_Temp "\MboxBrowser"
        try DirCreate(sDir)
        return sDir "\" SubStr(fsHasherFinish(oHasher), 1, 16) " " CFiles.fsName(psMbox) ".db"
    }

    ; Progress of the indexing; false cancels.
    ; Shows percent, bytes read, e-mails, elapsed time, rates and the estimated time left.
    static flIndexProgress(piDone, piTotal, piCount) {
        fSeconds := Max(0.001, (A_TickCount - CMainWindow.iIndexStart) / 1000)
        fRate := piDone / fSeconds
        sLeft := fRate > 0 && fSeconds >= 2 ? CMainWindow.fsDuration((piTotal - piDone) / fRate) : "?"
        if piTotal && piDone >= piTotal && CMainWindow.iIndexJobs > 1 {
            CMainWindow.fSetStatus(CLang.fsText("stJoining"))
            CTaskbarProgress.fBusy(CMainWindow.oGui.Hwnd)
        } else {
            CTaskbarProgress.fSet(CMainWindow.oGui.Hwnd, piDone, piTotal)
            CMainWindow.fSetStatus(CLang.fsText("stIndexing", piTotal ? Floor(piDone * 100 / piTotal) : 100, CFormat.fsBytes(piDone)
                , CFormat.fsBytes(piTotal), CLang.fsEmails(piCount), CMainWindow.fsDuration(fSeconds), CFormat.fsBytes(Round(fRate))
                , CFormat.fsNumber(piCount / fSeconds, 1), sLeft, CMainWindow.fsJobs(CMainWindow.iIndexJobs)))
        }
        Sleep(-1)
        return !CMainWindow.lCancel
    }

    ; "0:42", "12:05", "1:02:33".
    static fsDuration(pfSeconds) {
        iSeconds := Round(pfSeconds)
        if iSeconds >= 3600
            return Format("{}:{:02}:{:02}", iSeconds // 3600, Mod(iSeconds, 3600) // 60, Mod(iSeconds, 60))
        return Format("{}:{:02}", iSeconds // 60, Mod(iSeconds, 60))
    }

    static fsJobs(piJobs) => piJobs = 1 ? CLang.fsText("jobs1") : CLang.fsText("jobsN", piJobs)

    static fCloseIndex() {
        if IsObject(CMainWindow.oIndex)
            CMainWindow.oIndex.fClose()
        CMainWindow.oIndex := "", CMainWindow.oNode := "", CMainWindow.aIds := []
        CMainWindow.oNodeOfItem := Map()
        CMainWindow.oTree.Delete()
        SendMessage(0x102F, 0, 0, CMainWindow.oLv)   ; LVM_SETITEMCOUNT
        CMainWindow.fUpdateButtons()
    }

    ; ---------------------------------------------------------------- tree
    ; Shows a loading step in the status bar (painted at once) and writes it to the load log.
    static fStage(psKey) {
        CLoadLog.fWrite(psKey)
        CMainWindow.fSetStatus(CLang.fsText(psKey))
        DllCall("UpdateWindow", "Ptr", CMainWindow.oSb.Hwnd)
        Sleep(-1)
    }

    static fFillTree() {
        oTree := CMainWindow.oTree
        oTree.Opt("-Redraw")
        oTree.Delete()
        CMainWindow.oNodeOfItem := Map()
        oRoot := CMainWindow.oIndex.oRoot
        CMainWindow.fAddNode(oRoot, 0)
        oTree.Modify(oRoot.hItem, "Expand")
        oTree.Opt("+Redraw")
        CMainWindow.fStage("stStageList")
        oTree.Modify(oRoot.hItem, "Select Vis")
        CMainWindow.fOnTreeSelect(oRoot.hItem)
    }

    static fAddNode(poNode, phParent) {
        poNode.hItem := CMainWindow.oTree.Add(CMainWindow.fsNodeText(poNode), phParent)
        CMainWindow.oNodeOfItem[poNode.hItem] := poNode
        for oChild in poNode.aChildren
            CMainWindow.fAddNode(oChild, poNode.hItem)
    }

    static fsNodeText(poNode) {
        if poNode.lRoot
            return CLang.fsText("rootText", CMboxIndex.fsNodeName(poNode), CLang.fsEmails(poNode.iCount)
                , CFormat.fsNumber(CMainWindow.oIndex.iFolders), CFormat.fsBytes(poNode.iBytes))
        return CLang.fsText("nodeText", CMboxIndex.fsNodeName(poNode), CLang.fsEmails(poNode.iCount), CFormat.fsBytes(poNode.iBytes))
    }

    static fRefreshTreeTexts() {
        if !IsObject(CMainWindow.oIndex)
            return
        for hItem, oNode in CMainWindow.oNodeOfItem
            CMainWindow.oTree.Modify(hItem, , CMainWindow.fsNodeText(oNode))
    }

    static fOnTreeSelect(phItem) {
        if !phItem || !CMainWindow.oNodeOfItem.Has(phItem)
            return
        CMainWindow.oNode := CMainWindow.oNodeOfItem[phItem]
        CMainWindow.fLoadList()
        CMainWindow.fShowNodeStatus()
    }

    ; Status bar text of the selected node.
    static fShowNodeStatus() {
        oNode := CMainWindow.oNode
        if !IsObject(oNode)
            return
        sNewest := oNode.xMax = "" ? "-" : CFormat.fsLocal(oNode.xMax)
        sOldest := oNode.xMin = "" ? "-" : CFormat.fsLocal(oNode.xMin)
        if oNode.lRoot
            CMainWindow.fSetStatus(CLang.fsText("stRoot", CMboxIndex.fsNodeName(oNode), CLang.fsEmails(oNode.iCount)
                , CFormat.fsNumber(CMainWindow.oIndex.iFolders), CFormat.fsBytes(oNode.iBytes), sNewest, sOldest))
        else
            CMainWindow.fSetStatus(CLang.fsText("stNode", CMboxIndex.fsNodeName(oNode), CLang.fsEmails(oNode.iCount)
                , CFormat.fsNumber(oNode.aChildren.Length), CFormat.fsBytes(oNode.iBytes), sNewest, sOldest))
    }

    ; ---------------------------------------------------------------- list
    static fLoadList() {
        oLv := CMainWindow.oLv
        CMainWindow.aIds := IsObject(CMainWindow.oNode) ? CMainWindow.oIndex.faIds(CMainWindow.oNode, CMainWindow.sSortColumn, CMainWindow.lSortDescending) : []
        ; clear the selection, then the new number of rows
        CMainWindow.fSetItemState(-1, 0, 0x3)   ; LVIS_SELECTED | LVIS_FOCUSED off
        SendMessage(0x102F, CMainWindow.aIds.Length, 0, oLv)   ; LVM_SETITEMCOUNT (invalidates all)
        SendMessage(0x1013, 0, 0, oLv)   ; LVM_ENSUREVISIBLE row 0
        DllCall("InvalidateRect", "Ptr", oLv.Hwnd, "Ptr", 0, "Int", true)
        CMainWindow.fUpdateButtons()
    }

    ; LVM_SETITEMSTATE on one row (-1 = all rows).
    static fSetItemState(piRow, piState, piMask) {
        oItem := Buffer(88, 0)   ; LVITEMW
        NumPut("UInt", piState, oItem, 12), NumPut("UInt", piMask, oItem, 16)
        SendMessage(0x102B, piRow, oItem, CMainWindow.oLv)   ; LVM_SETITEMSTATE
    }

    ; Text of a cell (1-based row and column).
    static fsCell(piRow, piColumn) {
        oRow := CMainWindow.oIndex.foRow(CMainWindow.aIds[piRow])
        switch CMainWindow.aColumnKeys[piColumn] {
            case "sender": return oRow.sSender
            case "recipient": return oRow.sRecipient
            case "subject": return oRow.sSubject
            case "date": return oRow.sDate
            case "size": return CFormat.fsBytes(oRow.iSize)
            case "delivered": return oRow.sForwarded = "" ? oRow.sDelivered : oRow.sDelivered " → " oRow.sForwarded
            case "labels":
                sCurrent := CMboxIndex.fsNodeLabel(CMainWindow.oNode), sOut := ""
                for sLabel in StrSplit(oRow.sLabels, "`n")
                    if sLabel != "" && sLabel !== sCurrent
                        sOut .= (sOut = "" ? "" : ", ") sLabel
                return sOut
        }
        return ""
    }

    ; LVN_GETDISPINFOW: fills the text of the asked cell.
    static fOnGetDispInfo(plParam) {
        if !(NumGet(plParam, 24, "UInt") & 1)   ; LVIF_TEXT
            return
        iRow := NumGet(plParam, 28, "Int") + 1, iColumn := NumGet(plParam, 32, "Int") + 1
        pText := NumGet(plParam, 48, "Ptr"), iMax := NumGet(plParam, 56, "Int")
        if !pText || iMax < 1 || !IsObject(CMainWindow.oIndex) || iRow > CMainWindow.aIds.Length || iColumn > CMainWindow.aColumnKeys.Length
            return
        sText := StrReplace(StrReplace(CMainWindow.fsCell(iRow, iColumn), "`r", " "), "`n", " ")
        if StrLen(sText) >= iMax
            sText := SubStr(sText, 1, iMax - 1)
        StrPut(sText, pText, iMax, "UTF-16")
    }

    ; NM_CUSTOMDRAW: light stripes on every other row.
    static fiOnCustomDraw(plParam) {
        iStage := NumGet(plParam, 24, "UInt")
        if iStage = 0x1        ; CDDS_PREPAINT
            return 0x20        ; CDRF_NOTIFYITEMDRAW
        if iStage = 0x10001 {  ; CDDS_ITEMPREPAINT
            iRow := NumGet(plParam, 56, "UPtr")
            NumPut("UInt", Mod(iRow, 2) ? 0xF7F2EE : 0xFFFFFF, plParam, 84)   ; clrTextBk (BGR)
            return 0
        }
        return 0
    }

    static fOnListKey(plParam) {
        if NumGet(plParam, 24, "UShort") = 0x41 && GetKeyState("Ctrl")   ; Ctrl+A
            CMainWindow.fSetItemState(-1, 0x2, 0x2)
    }

    static fOnColumnClick(piColumn) {
        if !IsObject(CMainWindow.oIndex)
            return
        sKey := CMainWindow.aColumnKeys[piColumn]
        if sKey = CMainWindow.sSortColumn
            CMainWindow.lSortDescending := !CMainWindow.lSortDescending
        else
            CMainWindow.sSortColumn := sKey, CMainWindow.lSortDescending := sKey = "date" || sKey = "size"
        CMainWindow.fShowSortArrow()
        CMainWindow.fLoadList()
    }

    ; Sort arrow on the header of the sorted column.
    static fShowSortArrow() {
        hHeader := SendMessage(0x101F, 0, 0, CMainWindow.oLv)   ; LVM_GETHEADER
        oItem := Buffer(72, 0)   ; HDITEMW
        loop CMainWindow.aColumnKeys.Length {
            NumPut("UInt", 0x4, oItem, 0)   ; HDI_FORMAT
            SendMessage(0x120B, A_Index - 1, oItem, hHeader)   ; HDM_GETITEMW
            iFormat := NumGet(oItem, 28, "Int") & ~0x600
            if CMainWindow.aColumnKeys[A_Index] = CMainWindow.sSortColumn
                iFormat |= CMainWindow.lSortDescending ? 0x200 : 0x400   ; HDF_SORTDOWN / HDF_SORTUP
            NumPut("Int", iFormat, oItem, 28)
            SendMessage(0x120C, A_Index - 1, oItem, hHeader)   ; HDM_SETITEMW
        }
    }

    ; Column check box: hides (width 0) or shows the column again with its last width.
    static fOnColumnCheck(piColumn, poCheck, *) {
        oLv := CMainWindow.oLv
        if poCheck.Value {
            SendMessage(0x101E, piColumn - 1, CMainWindow.aColumnWidths[piColumn], oLv)   ; LVM_SETCOLUMNWIDTH
        } else {
            iWidth := SendMessage(0x101D, piColumn - 1, 0, oLv)   ; LVM_GETCOLUMNWIDTH
            if iWidth > 0
                CMainWindow.aColumnWidths[piColumn] := iWidth
            SendMessage(0x101E, piColumn - 1, 0, oLv)
        }
    }

    ; 1-based rows selected in the list.
    static faSelectedRows() {
        aRows := [], iRow := -1
        loop {
            iRow := SendMessage(0x100C, iRow, 0x2, CMainWindow.oLv)   ; LVM_GETNEXTITEM, LVNI_SELECTED
            if iRow = -1 || iRow = 0xFFFFFFFF || iRow >= CMainWindow.aIds.Length
                break
            aRows.Push(iRow + 1)
        }
        return aRows
    }

    static fShowListMenu() {
        if !IsObject(CMainWindow.oIndex) || CMainWindow.lBusy || !CMainWindow.aIds.Length
            return
        oMenu := Menu()
        oMenu.Add(CLang.fsText("menuExport"), (*) => CMainWindow.fOnExport())
        oMenu.Add(CLang.fsText("menuCopy"), (*) => CMainWindow.fCopyRows())
        oMenu.Add()
        oMenu.Add(CLang.fsText("menuSelectAll"), (*) => CMainWindow.fSetItemState(-1, 0x2, 0x2))
        if !CMainWindow.faSelectedRows().Length {
            oMenu.Disable(CLang.fsText("menuExport"))
            oMenu.Disable(CLang.fsText("menuCopy"))
        }
        oMenu.Show()
    }

    ; Copies the selected rows (visible columns, tab separated) to the clipboard.
    static fCopyRows() {
        sText := ""
        for iRow in CMainWindow.faSelectedRows() {
            sLine := ""
            loop CMainWindow.aColumnKeys.Length
                if CMainWindow.aChecks[A_Index].Value
                    sLine .= (sLine = "" ? "" : "`t") CMainWindow.fsCell(iRow, A_Index)
            sText .= sLine "`r`n"
        }
        A_Clipboard := sText
    }

    ; ---------------------------------------------------------------- footer
    static fOnFormat() {
        CFormat.sUnits := CMainWindow.oDdlUnits.Value = 2 ? "si" : "binary"
        CFormat.sNumbers := CMainWindow.oDdlNumbers.Value = 2 ? "us" : "eu"
        CSettings.fWrite("SizeUnits", CFormat.sUnits)
        CSettings.fWrite("NumberFormat", CFormat.sNumbers)
        CMainWindow.fRefreshTreeTexts()
        DllCall("InvalidateRect", "Ptr", CMainWindow.oLv.Hwnd, "Ptr", 0, "Int", true)
        CMainWindow.fSetStatus(CLang.fsText("stFormat", CFormat.fsNumber(1234567.89, 2), CFormat.fsBytes(1536000000)))
    }

    static fOnLanguage() {
        CLang.sLang := CMainWindow.oDdlLang.Value = 2 ? "pt" : "en"
        CSettings.fWrite("Language", CLang.sLang)
        CMainWindow.fApplyTexts()
        DllCall("InvalidateRect", "Ptr", CMainWindow.oLv.Hwnd, "Ptr", 0, "Int", true)
        CMainWindow.fSetStatus(CLang.fsText("stLanguage"))
    }

    ; ---------------------------------------------------------------- actions
    ; Asks before replacing an existing file. True = go on.
    static flMayWrite(psPath) {
        if !CFiles.flExists(psPath)
            return true
        return MsgBox(CLang.fsText("askOverwrite", psPath), CLang.fsText("appTitle"), "YesNo Icon?") = "Yes"
    }

    static fOnSummary() {
        CMainWindow.oGui.Opt("+OwnDialogs")
        sPath := CSummary.fsPath(CMainWindow.sMbox)
        if !CMainWindow.flMayWrite(sPath)
            return
        if (sError := CSummary.fsWrite(CMainWindow.oIndex)) != ""
            MsgBox(CLang.fsText("errWrite", sPath, sError), CLang.fsText("appTitle"), "Icon!")
        else
            CMainWindow.fSetStatus(CLang.fsText("stSummary", sPath))
    }

    ; True when the index lies next to the mbox (not in %TEMP%).
    static flIndexBeside() => CMainWindow.oIndex.sDbPath = CMboxIndex.fsDbPath(CMainWindow.sMbox)

    static fOnChecksum() {
        CMainWindow.oGui.Opt("+OwnDialogs")
        sAlgorithm := CMainWindow.fsAlgorithm()
        sSidecar := CChecksum.fsPath(CMainWindow.sMbox, sAlgorithm)
        if !CMainWindow.flMayWrite(sSidecar)
            return
        sSummary := CSummary.fsPath(CMainWindow.sMbox)
        if !CFiles.flExists(sSummary) {
            if (sError := CSummary.fsWrite(CMainWindow.oIndex)) != "" {
                MsgBox(CLang.fsText("errWrite", sSummary, sError), CLang.fsText("appTitle"), "Icon!")
                return
            }
        }
        aFiles := [CMainWindow.sMbox]
        if CMainWindow.flIndexBeside()
            aFiles.Push(CMainWindow.oIndex.sDbPath)
        aFiles.Push(sSummary)
        CMainWindow.fSetBusy(true)
        sError := CChecksum.fsWrite(sSidecar, sAlgorithm, aFiles, (psName, piPercent) => CMainWindow.fChecksumProgress(psName, piPercent))
        CMainWindow.fSetBusy(false)
        if sError = "canceled"
            CMainWindow.fSetStatus(CLang.fsText("stCanceled"))
        else if sError != ""
            MsgBox(CLang.fsText("errWrite", sSidecar, sError), CLang.fsText("appTitle"), "Icon!")
        else
            CMainWindow.fSetStatus(CLang.fsText("stChecksum", sSidecar))
    }

    static fChecksumProgress(psName, piPercent) {
        CMainWindow.fSetStatus(CLang.fsText("stHashing", psName, piPercent))
        CTaskbarProgress.fSet(CMainWindow.oGui.Hwnd, piPercent, 100)
        Sleep(-1)
    }

    ; Created = oldest e-mail, modified = newest e-mail on the mbox and its companion files.
    static fOnDates() {
        CMainWindow.oGui.Opt("+OwnDialogs")
        oRoot := CMainWindow.oIndex.oRoot
        if oRoot.xMin = "" {
            MsgBox(CLang.fsText("errNoDates"), CLang.fsText("appTitle"), "Icon!")
            return
        }
        aFiles := [CMainWindow.sMbox]
        if CMainWindow.flIndexBeside()
            aFiles.Push(CMainWindow.oIndex.sDbPath)
        aFiles.Push(CSummary.fsPath(CMainWindow.sMbox))
        for sKey in aAlgorithmOrder
            aFiles.Push(CChecksum.fsPath(CMainWindow.sMbox, sKey))
        iDone := 0, sFailed := ""
        for sPath in aFiles {
            if !CFiles.flExists(sPath)
                continue
            sError := CFiles.fsSetTimes(sPath, CFormat.fiFileTime(oRoot.xMin), CFormat.fiFileTime(oRoot.xMax))
            if sError = ""
                iDone++
            else
                sFailed .= sPath " — " sError "`n"
        }
        if sFailed != ""
            MsgBox(CLang.fsText("errDates", sFailed), CLang.fsText("appTitle"), "Icon!")
        CMainWindow.fSetStatus(CLang.fsText("stDates", iDone, CFormat.fsLocal(oRoot.xMin), CFormat.fsLocal(oRoot.xMax)))
    }

    static fOnExport() {
        CMainWindow.oGui.Opt("+OwnDialogs")
        if !CMainWindow.aIds.Length
            return
        aRows := CMainWindow.faSelectedRows()
        aIds := []
        if aRows.Length {
            for iRow in aRows
                aIds.Push(CMainWindow.aIds[iRow])
        } else {
            if MsgBox(CLang.fsText("askExportAll", CFormat.fsNumber(CMainWindow.aIds.Length), CMboxIndex.fsNodeName(CMainWindow.oNode))
                , CLang.fsText("appTitle"), "YesNo Icon?") != "Yes"
                return
            aIds := CMainWindow.aIds
        }
        sStart := CSettings.fsRead("LastExportFolder", CFiles.fsDir(CMainWindow.sMbox))
        sFolder := CFolderPicker.fsPick(CMainWindow.oGui, sStart, CLang.fsText("pickExport"))
        if sFolder = ""
            return
        sFolder := RTrim(sFolder, "\")
        CSettings.fWrite("LastExportFolder", sFolder)
        CMainWindow.fSetBusy(true)
        oResult := CEmlExport.foExport(CMainWindow.oIndex, aIds, sFolder, (piDone, piTotal) => CMainWindow.fExportProgress(piDone, piTotal))
        CMainWindow.fSetBusy(false)
        CMainWindow.fSetStatus(oResult.lCanceled ? CLang.fsText("stCanceled") " " CLang.fsText("stExported", oResult.iDone, sFolder)
            : CLang.fsText("stExported", oResult.iDone, sFolder))
        if oResult.aFailed.Length {
            sList := ""
            for sLine in oResult.aFailed {
                if A_Index > 20
                    break
                sList .= sLine "`n"
            }
            MsgBox(CLang.fsText("errExport", oResult.aFailed.Length) "`n`n" sList, CLang.fsText("appTitle"), "Icon!")
        }
    }

    static fExportProgress(piDone, piTotal) {
        CMainWindow.fSetStatus(CLang.fsText("stExporting", CFormat.fsNumber(piDone), CFormat.fsNumber(piTotal)))
        CTaskbarProgress.fSet(CMainWindow.oGui.Hwnd, piDone, piTotal)
        Sleep(-1)
    }
}

; ===========================================================================
;  CFolderPicker — the folder picker (copied from FileNameNormalizer 1.0.6)
; ===========================================================================
class CFolderPicker {
    static sThisPcClsid := "::{20D04FE0-3AEA-1069-A2D8-08002B30309D}"   ; "This PC" shell folder
    static iTries := 0, iShown := 0, sMode := "", oTarget := "", sThisPcName := ""

    ; Shows the folder picker, modal to poOwner.
    ;   psStart  - the folder in the field. When it exists, the picker opens with it
    ;              selected (visible inside its parent, not expanded); when it no longer
    ;              exists, with the nearest parent that still exists selected. When the
    ;              field is empty (or nothing of the path exists) it opens at "This PC",
    ;              expanded to show the drives.
    ;   psPrompt - text shown in the picker.
    ; Returns the chosen folder, or "" when cancelled.
    static fsPick(poOwner, psStart, psPrompt) {
        poOwner.Opt("+OwnDialogs")
        sStart := CFolderPicker.fsStartFolder(psStart)
        CFolderPicker.iTries := 0, CFolderPicker.iShown := 0
        if sStart = "" {
            CFolderPicker.sMode := "thispc"
            sStart := CFolderPicker.sThisPcClsid
        } else {
            CFolderPicker.sMode := "select"
            CFolderPicker.oTarget := Buffer(StrLen(sStart) * 2 + 2, 0)   ; kept alive for BFFM_SETSELECTIONW
            StrPut(sStart, CFolderPicker.oTarget, "UTF-16")
        }
        SetTimer(CFolderPicker.foTimer(), 100)   ; runs while the picker is open
        ; "*" = initial selection only: the tree root stays the Desktop
        sChosen := DirSelect("*" sStart, 3, psPrompt)
        CFolderPicker.fStopTimer()
        return sChosen
    }

    ; The folder the picker starts at: the one typed in the field or, when it does not
    ; exist (any more), its nearest parent that does. "\\?\" is removed and a path of
    ; 260 characters or more is shortened to the nearest parent below that, because the
    ; Windows folder picker cannot select such paths. Returns "" when nothing exists.
    static fsStartFolder(psPath) {
        sPath := Trim(psPath, " `t`"")
        if sPath = ""
            return ""
        if SubStr(sPath, 1, 8) = "\\?\UNC\"
            sPath := "\\" SubStr(sPath, 9)
        else if SubStr(sPath, 1, 4) = "\\?\"
            sPath := SubStr(sPath, 5)
        oBuf := Buffer(65536 * 2, 0)
        if DllCall("GetFullPathNameW", "WStr", sPath, "UInt", 65536, "Ptr", oBuf, "Ptr", 0, "UInt")
            sPath := StrGet(oBuf, "UTF-16")
        sPath := CFolderPicker.fsTidy(sPath)
        loop 1000 {
            if sPath = ""
                return ""
            if StrLen(sPath) < 260 && InStr(FileExist(CFiles.fsLongPath(sPath)), "D")
                return sPath
            SplitPath(sPath, , &sParent)
            sParent := CFolderPicker.fsTidy(sParent)
            if sParent = sPath || StrLen(sParent) >= StrLen(sPath)
                return ""   ; reached the root and it does not exist either
            sPath := sParent
        }
        return ""
    }

    ; No backslash at the end, except for a drive root ("C:\").
    static fsTidy(psPath) {
        sPath := RTrim(psPath, "\")
        if StrLen(sPath) = 2 && SubStr(sPath, 2, 1) = ":"
            sPath .= "\"
        return sPath
    }

    ; Timer while the picker is open (gives up after about 3 s).
    ;   "thispc": once "This PC" is the selected tree item, expands it so the drives
    ;             show at once.
    ;   "select": the Windows folder picker selects the start folder but leaves the tree
    ;             scrolled to the top (the Desktop), so the folder seems not to be
    ;             selected. Here the selected folder is collapsed and scrolled into view
    ;             with its parent at the top of the tree. While the selection has not
    ;             reached the folder yet (still on the Desktop), it is asked for again.
    static fOnTimer() {
        if CFolderPicker.sMode = "thispc" && CFolderPicker.sThisPcName = ""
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
        if !hItem
            return
        if CFolderPicker.sMode = "thispc" {
            if CFolderPicker.sThisPcName != "" && CFolderPicker.fsTreeItemText(hTree, hItem) != CFolderPicker.sThisPcName
                return   ; the picker has not selected "This PC" yet
            SendMessage(0x1102, 2, hItem, hTree)   ; TVM_EXPAND, TVE_EXPAND
            SendMessage(0x1114, 0, hItem, hTree)   ; TVM_ENSUREVISIBLE
            CFolderPicker.fStopTimer()
            return
        }
        if hItem = SendMessage(0x110A, 0, 0, hTree) {   ; TVGN_ROOT: still on the Desktop
            if Mod(CFolderPicker.iTries, 5) = 0
                SendMessage(0x467, 1, CFolderPicker.oTarget.Ptr, hDialog)   ; BFFM_SETSELECTIONW, by path
            return
        }
        SendMessage(0x1102, 1, hItem, hTree)   ; TVM_EXPAND, TVE_COLLAPSE: selected, not expanded
        hParent := SendMessage(0x110A, 3, hItem, hTree)   ; TVGN_PARENT
        if hParent
            SendMessage(0x110B, 5, hParent, hTree)   ; TVM_SELECTITEM, TVGN_FIRSTVISIBLE: parent at the top
        SendMessage(0x1114, 0, hItem, hTree)   ; TVM_ENSUREVISIBLE (parent with many subfolders)
        ; the tree may still be filling in: repeat on three ticks, then stop
        if ++CFolderPicker.iShown >= 3
            CFolderPicker.fStopTimer()
    }

    ; SetTimer needs the same function object to stop it: ObjBindMethod makes a
    ; new one each time, so the timer is kept in a static variable.
    static fStopTimer() => SetTimer(CFolderPicker.foTimer(), 0)

    static foTimer() {
        static oTimer := ObjBindMethod(CFolderPicker, "fOnTimer")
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
;  CTaskbarProgress — progress on the taskbar button
; ===========================================================================
class CTaskbarProgress {
    ; Progress shown on the window's taskbar button through ITaskbarList3 (Windows 7 and later).
    ; Any failure (no taskbar, Explorer restarting) is ignored: the status bar still shows the progress.
    static oList := ""

    static foList() {
        if !IsObject(CTaskbarProgress.oList) {
            try {
                oList := ComObject("{56FDF344-FD6D-11d0-958A-006097C9A090}", "{ea1afb91-9e28-4b86-90e9-9e9f8a5eefaf}")
                ComCall(3, oList)   ; HrInit
                CTaskbarProgress.oList := oList
            }
        }
        return CTaskbarProgress.oList
    }

    static fSet(phWnd, piDone, piTotal) {
        if !IsObject(oList := CTaskbarProgress.foList())
            return
        try {
            ComCall(10, oList, "Ptr", phWnd, "UInt", 2)   ; SetProgressState TBPF_NORMAL
            ComCall(9, oList, "Ptr", phWnd, "UInt64", Max(0, Min(piDone, piTotal)), "UInt64", Max(1, piTotal))   ; SetProgressValue
        }
    }

    static fBusy(phWnd) {
        if IsObject(oList := CTaskbarProgress.foList())
            try ComCall(10, oList, "Ptr", phWnd, "UInt", 1)   ; TBPF_INDETERMINATE
    }

    static fClear(phWnd) {
        if IsObject(oList := CTaskbarProgress.foList())
            try ComCall(10, oList, "Ptr", phWnd, "UInt", 0)   ; TBPF_NOPROGRESS
    }
}

; ===========================================================================
;  CStatusVersion — version number in the status bar (tooltip, click to copy)
; ===========================================================================
class CStatusVersion {
    static oSb := ""

    static fsInfo() => sAppName " " sAppVersion " — " sAppDate

    ; Hooks the status bar (call once, after the window is shown).
    static fSetup(poStatusBar) {
        CStatusVersion.oSb := poStatusBar
        poStatusBar.OnEvent("Click", (poCtrl, piPart) => CStatusVersion.fOnClick(piPart))
        OnMessage(0x200, (pwParam, plParam, piMsg, phWnd) => (phWnd = CStatusVersion.oSb.Hwnd ? CStatusVersion.fUpdateTip() : ""))   ; WM_MOUSEMOVE
    }

    ; Sizes the parts: messages, then the version (as wide as its text), then an empty part under
    ; the size grip (right-aligned text in the last part would end under the grip and show only "1.").
    ;   poStatusBar - the status bar; piWidth - client width in GUI units (as the Size event gives it).
    static fLayout(poStatusBar, piWidth) {
        CStatusVersion.oSb := poStatusBar
        fScale := A_ScreenDPI / 96
        iVersion := Round((CStatusVersion.fiTextWidth(sAppVersion) + 16) / fScale)
        iGrip := Round((DllCall("GetSystemMetrics", "Int", 2) + 4) / fScale)   ; SM_CXVSCROLL: the size grip
        poStatusBar.SetParts(Max(50, piWidth - iVersion - iGrip), iVersion)   ; 3rd part: empty, under the size grip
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

    ; True when the mouse pointer is over the version text itself (not elsewhere in the status bar, not
    ; over the size grip).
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

    ; Status bar click (button released over the bar, so a drag on the size grip never gets here): copies
    ; the version text when the click is over it.
    static fOnClick(piPart) {
        if (piPart != 2 || !CStatusVersion.flOverText())
            return
        A_Clipboard := CStatusVersion.fsInfo()
        ToolTip(CStatusVersion.fsInfo() "  ✓ " CLang.fsText("versionCopied"), , , 19)
    }
}


; ===========================================================================
;  Hash engine (copied from ArchiveRepacker 1.4.17: CNG, CRC-32, embedded BLAKE3/XXH3/SHA3 code)
; ===========================================================================

; Starts a hash computation and returns the hasher object {sEngine, hHashObject, iCrc, oState, iUpdateOp,
; iFinalOp, iDigestBytes}, or "" when the algorithm is not available on this computer.
;   poAlgorithm - oAlgorithms entry.
foHasherStart(poAlgorithm) {
    static oProviders := Map()
    oHasher := {sEngine: poAlgorithm.sEngine, hHashObject: 0, iCrc: 0, oState: "", iUpdateOp: 0, iFinalOp: 0, iDigestBytes: 0}
    if (poAlgorithm.sEngine = "crc32")
        return oHasher
    if (poAlgorithm.sEngine = "cng") {
        if !oProviders.Has(poAlgorithm.sCngId) {
            hProviderHandle := 0
            if DllCall("bcrypt\BCryptOpenAlgorithmProvider", "Ptr*", &hProviderHandle, "Str", poAlgorithm.sCngId, "Ptr", 0, "UInt", 0, "UInt")
                return ""
            oProviders[poAlgorithm.sCngId] := hProviderHandle
        }
        hHashObject := 0
        if DllCall("bcrypt\BCryptCreateHash", "Ptr", oProviders[poAlgorithm.sCngId], "Ptr*", &hHashObject, "Ptr", 0, "UInt", 0, "Ptr", 0, "UInt", 0, "UInt", 0, "UInt")
            return ""
        oHasher.hHashObject := hHashObject, oHasher.iDigestBytes := poAlgorithm.iHexLength // 2
        return oHasher
    }
    hCodeAddress := fhHashCode()
    if !hCodeAddress
        return ""
    oHasher.oState := Buffer(DllCall(hCodeAddress, "Int", 10, "Ptr", 0, "Ptr", 0, "Int64", 0, "Int64"), 0)
    iInitOp := poAlgorithm.iCodeOp
    oHasher.iUpdateOp := iInitOp + 1
    oHasher.iFinalOp := poAlgorithm.sExtension = "xxh128" ? iInitOp + 3 : iInitOp + 2
    oHasher.iDigestBytes := poAlgorithm.iHexLength // 2
    DllCall(hCodeAddress, "Int", iInitOp, "Ptr", oHasher.oState, "Ptr", 0, "Int64", poAlgorithm.iRate, "Int64")
    return oHasher
}

; Feeds a block of data to a hasher; returns false on a CNG failure.
;   poHasher - foHasherStart output; poData - Buffer; piByteCount - bytes to hash from its start.
flHasherUpdate(poHasher, poData, piByteCount) {
    if (poHasher.sEngine = "crc32") {
        poHasher.iCrc := DllCall("ntdll\RtlComputeCrc32", "UInt", poHasher.iCrc, "Ptr", poData, "Int", piByteCount, "UInt")
        return true
    }
    if (poHasher.sEngine = "cng")
        return !DllCall("bcrypt\BCryptHashData", "Ptr", poHasher.hHashObject, "Ptr", poData, "UInt", piByteCount, "UInt", 0, "UInt")
    DllCall(fhHashCode(), "Int", poHasher.iUpdateOp, "Ptr", poHasher.oState, "Ptr", poData, "Int64", piByteCount, "Int64")
    return true
}

; Finishes a hasher and returns the digest in lowercase hex ("" on a CNG failure).
;   poHasher - foHasherStart output.
fsHasherFinish(poHasher) {
    if (poHasher.sEngine = "crc32")
        return Format("{:08x}", poHasher.iCrc)
    oDigest := Buffer(poHasher.iDigestBytes, 0)
    if (poHasher.sEngine = "cng") {
        if DllCall("bcrypt\BCryptFinishHash", "Ptr", poHasher.hHashObject, "Ptr", oDigest, "UInt", oDigest.Size, "UInt", 0, "UInt")
            return ""
    } else
        DllCall(fhHashCode(), "Int", poHasher.iFinalOp, "Ptr", poHasher.oState, "Ptr", oDigest, "Int64", 0, "Int64")
    sHexDigest := ""
    loop oDigest.Size
        sHexDigest .= Format("{:02x}", NumGet(oDigest, A_Index - 1, "UChar"))
    return sHexDigest
}

; Releases a hasher's CNG object (embedded-code and CRC hashers hold no handle).
fHasherFree(poHasher) {
    if (poHasher.hHashObject)
        DllCall("bcrypt\BCryptDestroyHash", "Ptr", poHasher.hHashObject), poHasher.hHashObject := 0
}

; Returns the address of the embedded hash code (BLAKE3, XXH3-64/128, SHA3-256/512), loading it into
; executable memory on first use; 0 when that fails. Built from src\hashcore.c (see src\build.sh); entry
; point at offset 0: long long entry(int op, void *state, void *data, unsigned long long len).
fhHashCode() {
    static hCodeAddress := -1
    if (hCodeAddress != -1)
        return hCodeAddress
    hCodeAddress := 0
    sBase64 := fsHashCodeBase64()
    iByteCount := 0
    if !DllCall("crypt32\CryptStringToBinaryW", "Str", sBase64, "UInt", 0, "UInt", 1, "Ptr", 0, "UInt*", &iByteCount, "Ptr", 0, "Ptr", 0)
        return 0
    ; MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE; made executable (and read-only) after the copy
    hMemory := DllCall("VirtualAlloc", "Ptr", 0, "UPtr", iByteCount, "UInt", 0x3000, "UInt", 0x04, "Ptr")
    if !hMemory
        return 0
    iOldProtection := 0
    if (!DllCall("crypt32\CryptStringToBinaryW", "Str", sBase64, "UInt", 0, "UInt", 1, "Ptr", hMemory, "UInt*", &iByteCount, "Ptr", 0, "Ptr", 0)
        || !DllCall("VirtualProtect", "Ptr", hMemory, "UPtr", iByteCount, "UInt", 0x20, "UInt*", &iOldProtection)) {   ; PAGE_EXECUTE_READ
        DllCall("VirtualFree", "Ptr", hMemory, "UPtr", 0, "UInt", 0x8000)
        return 0
    }
    DllCall("FlushInstructionCache", "Ptr", DllCall("GetCurrentProcess", "Ptr"), "Ptr", hMemory, "UPtr", iByteCount)
    hCodeAddress := hMemory
    return hCodeAddress
}

; Returns the embedded hash code as Base64 text (hashcore.bin, built by src\build.sh; SHA-256 of the binary:
; 84fe3af4e6047768c5a9eeae6186847d3156a1dacdaa95da66100f5c4124a96a).
fsHashCodeBase64() {
    sBase64 := ""
    sBase64 .= "g/kKD4fJFQAAQVeJyUFWQVVNicVMjQUFPgAAQVRVV1ZTSInTSIHseAEAAEljFIgPKbQk0AAAAEwBwg8pvCTgAAAARA8phCTwAAAARA8pjCQAAQAARA8plCQQ"
    sBase64 .= "AQAARA8pnCQgAQAARA8ppCQwAQAARA8prCRAAQAARA8ptCRQAQAARA8pvCRgAQAA/+IPH0AASMeDwAAAAAAAAABmRQ/vwESJi8gAAADHg8wAAAAAAAAARA8R"
    sBase64 .= "A0QPEUMQRA8RQyBEDxFDMEQPEUNARA8RQ1BEDxFDYEQPEUNwRA8Rg4AAAABEDxGDkAAAAEQPEYOgAAAARA8Rg7AAAAC4AQAAAA8otCTQAAAADyi8JOAAAABE"
    sBase64 .= "DyiEJPAAAABEDyiMJAABAABEDyiUJBABAABEDyicJCABAABEDyikJDABAABEDyisJEABAABEDyi0JFABAABEDyi8JGABAABIgcR4AQAAW15fXUFcQV1BXkFf"
    sBase64 .= "ww8fgAAAAAC4OAcAAOuGZg8fhAAAAAAAZkQPbx23PgAAZkUP7+1mRA9vJbk+AADHQ3AAAAAASMdDIAAAAABIx0NoAAAAAEQPERtEDxFjEEQPEWsoRA8RazhE"
    sBase64 .= "DxFrSEQPEWtY6Sj///9MicpMie5Iid/o8h8AAOkV////Dx9EAACLa2xFMcnzD28r8w9vSxDzD29jKIXt8w9vUzhEi3NwDylsJDBBD5TBi0toSItTIA8pTCRA"
    sBase64 .= "8w9vc0jzD297WEWJyA8pZCRQQYPIAg8pVCRgDyl0JHAPKbwkgAAAAEWF9g+OVBMAAESJ8EyNfCRQTI1kJDBmD28t3j0AAEjB4AVmD28l4j0AAEiNLANIjUQD"
    sBase64 .= "4EGNXv9IicdJietIweMFTI20JJAAAABIKd9JKftBg+MgD4TTCwAASIk8JE2J8UyJ50yJ/ujRGQAA8w9vRVRIizwkMdLzD29dZEiD7SAPKWwkMGYPb4wkkAAA"
    sBase64 .= "AA8pRCRQuUAAAABBuAQAAABmD2+UJKAAAAAPKVwkYA8pTCRwDymUJIAAAAAPKWQkQEg57w+FZgsAAEG4DAAAAE2J8UyJ/kyJ5+hiGQAA8w9+hCSQAAAA8w9+"
    sBase64 .= "rCSYAAAA8w9+lCSgAAAA8w9+pCSoAAAA8w9+PWY9AABmD2/YZg9h3WYPb/JmD3DLTmYPb9hmD2H0Zg9h3WYPcPZOZkQPb8dmD2HZZg9vymYPYcxmD2HOZg9v"
    sBase64 .= "92ZED9vBZg9x0QhmD9vzZg9x0whmD9vPZkEPZ/BmD9vfZg9w9ghmD2fZZg9vyGYPctEQZg9y0BhmRA9wwwhmD2/dZg9y1RhmRA9vyWYPctMQZkQPYctmD2HL"
    sBase64 .= "Zg9v2mYPctMQZg9y0hhmRQ9wyU5mQQ9hyWZED2/MZkQPb9NmQQ9y0RBmD3LUGGYP289mRQ9h0WZBD2HZZkUPcNJOZkEPYdpmD9vfZg9ny2YPb9hmD2HFZg9h"
    sBase64 .= "3WYPb+pmD2HUZg9h7GZED3DLTmYPcMkIZkQPcNVOZkEPYcFmD2/mZkEPYdJmD9vHZg9g8WYP29dmQQ9v+GYPYOFmD2fCZg9w1k5mD2/MZg9wwAhmRA9vymZE"
    sBase64 .= "D2DAZg9g+GZFD3DATmYPYOdmD2DPZkEPYNBmD3DcTmZFD2DIZkEP1k0AZg9w6k5mQQ/WXQhmRQ/WTRBmQQ/WbRjpIPz//w8fhAAAAAAAZg9vHYg7AABmRA9v"
    sBase64 .= "LY87AABIx0NAAAAAAGZED281jjsAAEjHQ0gAAAAAZkQPbz2NOwAADxEbRA8RaxBEDxFzIEQPEXsw6c77//9mDx9EAABMAUtATYXJD4S7+///i0tITI2zkAAA"
    sBase64 .= "AL2xeTee8w9+HWQ7AACB+QAEAAAPhGABAAC4AAQAAEGJzynIS40MPkw5yEkPR8FMjVD/SYP6Bg+GDQMAAEmBx5AAAABNjWUBTo0EO02Jw00p40Ux5EmD+w4P"
    sBase64 .= "h6sJAABIicKD4gcPhIsAAABIg/oBdHJIg/oCdF5Ig/oDdEpIg/oEdDZIg/oFdCJIg/oGdA5BD7Z1AEG8AQAAAECIMUcPtkQlAEaIBCFJg8QBRw+2XCUARogc"
    sBase64 .= "IUmDxAFDD7Z8JQBCiDwhSYPEAUcPtnwlAEaIPCFJg8QBRw+2VCUARogUIUmDxAFDD7ZUJQBCiBQhSYPEAUw54HRkQw+2dCUAQog0IUcPtkQlAUaIRCEBRw+2"
    sBase64 .= "XCUCRohcIQJDD7Z8JQNCiHwhA0cPtnwlBEaIfCEERw+2VCUFRohUIQVDD7ZUJQZCiFQhBkMPtnQlB0KIdCEHSYPECEw54HWgDx9AAItLSEkBxQHBiUtISSnB"
    sBase64 .= "D4RE+v//gfkABAAAD4Wg/v//TImMJNgBAABMjSWROAAATI27kAQAAEyJrCTQAQAATYn1Dx+AAAAAAEyJ4kyJ7kiJ30mDxUDoRiEAAEmDxAhNOe915UyLA0iL"
    sBase64 .= "cwhIv+rFrIM00+vDSbrFgaD/+hNj60iLQxBMi2MYSb8XDd1Rt/DaSWYP1ltITInCSYnzTIuMJNgBAADzRA9vi1AEAABIweovScHrL0iJwfNED2+TYAQAAEkx"
    sBase64 .= "0Ewx3kjB6S9EDxFLUEkx+Ewx1kiLeyBIMchMD6/FTDH4TItTKEyLezBID6/1TIusJNABAABEDxFTYEi60xZVJinUaJ5JuysWvlh9R6H8SA+vxUi5j/i40XrQ"
    sBase64 .= "Mc7zRA9vm3AEAADzRA9vo4AEAABMiQNNieBIiXMISIn+ScHoL0jB7i9NMcRIiUMQTInQSDH3STHUSItTOEjB6C9MMd9MD6/lSTHCuAAEAABID6/9STHKRA8R"
    sBase64 .= "W3BJuEXLOo+VFgQoTA+v1UQPEaOAAAAATInxSL6v1/vKu0tAfkyJYxhNifxIiXsgSInXScHsL0jB7y9NMedMiVMoSDH6TTHHSDHyTA+v/UgPr9VJOcFJD0bB"
    sBase64 .= "TIl7MEUx/0yNUP9IiVM4SYP6Bg+H+vz//w8fgAAAAABFMeTpDf3//w8fhAAAAAAASI20JJAAAABIid/oACEAAEiLhCSQAAAASA/ISYlFAOk0+P//Dx9AAEiJ"
    sBase64 .= "30iNtCSQAAAA6NggAABIi4QkmAAAAEiLnCSgAAAAD7bID7bUSYnGSYnASMHhCEnB7hBJicRIicVICdFFD7b+ScHoGA+200jB4QhFD7bAScHsIEiJ30wJ+UUP"
    sBase64 .= "tuRIwe0oSYnDSMHhCEAPtu1IweIISIneTAnBSMHvEEmJ2kmJ2UjB4QhAD7b/ScHrMEjB7hhMCeFMiRwkSYnbSMHhCEAPtvZJwesgRA+2NCRJweooSAnpD7bv"
    sBase64 .= "RQ+220jB4QhICepFD7bSScHpMEjB4ghMCfFFD7bJSAn6SMHiCEgJ8kjB4ghMCdpIweIITAnSSA+kwQhIweIISIkMJEwJykgPpNoISIlUJAhmD28EJEEPEUUA"
    sBase64 .= "6Rv3//8PHwCLq8gAAABJie9NhckPhM0LAABEi7PMAAAARIn399+D5wMPhFkDAABEifFFD7ZVAEWJ80GDxgGD4QdBwesDSYPFAcHhA0nT4k4xFNtEibPMAAAA"
    sBase64 .= "QTnuD4QVBwAASYPpAQ+EhQAAAIP/AQ+EEgMAAIP/AnQ6RInxRQ+2RQBFifRBg8YBg+EHQcHsA0mDxQHB4QNJ0+BOMQTjRImzzAAAAEE57g+EyQYAAEmD6QF0"
    sBase64 .= "PUSJ8UEPtkUARInyQYPGAYPhB8HqA0mDxQHB4QNI0+BIMQTTRImzzAAAAEU5/g+EkAYAAEmD6QEPhZYCAABFMclIhe0PhK8GAADpHfb//w8fRAAAi4PIAAAA"
    sBase64 .= "i4vMAAAAvcgAAABBuQYAAABBuoAAAAApxYnOg+gBg+EHweEDiceD4AfB7gNJ0+HB7wONDMUAAAAATDEM80nT4kwxFPvR7UiJ3+isCgAAhe0PhLz1//9BietF"
    sBase64 .= "MfaD5QcPhP8AAABIg/0BD4TMAAAASIP9Ag+EowAAAEiD/QN0fkiD/QR0WUiD/QV0NEiD/QZ0Dk6LJPNBvgEAAABFiGUARYn3RInxQcHvA4PhB06LBPvB4QNJ"
    sBase64 .= "0+hHiEQ1AEmDxgFEifJEifHB6gOD4QdIiwTTweEDSNPoQ4hENQBJg8YBRIn2RInxwe4Dg+EHTIsM88HhA0nT6UeITDUASYPGAUSJ90SJ8cHvA4PhB0yLFPvB"
    sBase64 .= "4QNJ0+pHiFQ1AEmDxgFEifVEifHB7QOD4QdMiyTrweEDSdPsR4hkNQBJg8YBRYn3RInxQcHvA4PhB06LBPvB4QNJ0+hHiEQ1AEmDxgFNOfMPhK70//9EifJJ"
    sBase64 .= "jXYBTY1WAkSJ8cHqA4PhB0GJ8YPmB0iLBNPB4QNBwekDRInVwe0DTY1+A0GD4gdI0+iNDPUAAAAARYn4QYPnB0OIRDUASos8y0HB6ANJjUYEicaD4AdI0+9C"
    sBase64 .= "jQzVAAAAAMHuA0OIfDUBTIsk60mNfgVBifqD5wdJ0+xCjQz9AAAAAEHB6gNHiGQ1AkqLFMNNjWYGRYnnQYPkB0jT6o0MxQAAAABBwe8DQ4hUNQNMiwzzSY1W"
    sBase64 .= "B4nQg+IHSdPpjQz9AAAAAMHoA0eITDUESoss00jT7UKNDOUAAAAAQ4hsNQVOiwT7SdPojQzVAAAAAEeIRDUGSIs0w0jT7kOIdDUHSYPGCE058w+F8P7//+mZ"
    sBase64 .= "8///kEWF9g+EEwQAAESJ8UUPtl0ARIn2SY19AYPhB8HuA0mJ/cHhA0nT40GNTgFMMRzziYvMAAAARDn5D4SyAwAATY1R/02J0U2F0g+EHP3//0UPtkUAQYnM"
    sBase64 .= "g+EHQY1WAkHB7APB4QNJg8UBSdPgTjEE44mTzAAAAEQ5+g+EcgMAAEmD6QEPhOL8//8PtncBidCD4gdFjWYDwegDjQzVAAAAAEyNbwJI0+ZIMTTDRImjzAAA"
    sBase64 .= "AEU5/A+ENgMAAE2J0UmD6QIPhKP8//9FieNMjW8DQYPkBw+2fwJBwesDQo0M5QAAAABBg8YESNPnSjE820SJs8wAAABFOf4PhPMCAABNidFJg+kDD4X2/v//"
    sBase64 .= "6Vv8//+QTImsJNABAABIiftNifFMif5MiedIg+1A6PMNAABBuAQAAAAx0k2J8fMPb7WUAAAATIn+8w9vvaQAAAC5QAAAAGYPb4QkkAAAAEyJ5w8pbCQwZg9v"
    sBase64 .= "nCSgAAAADyl0JFAPKXwkYA8pRCRwDymcJIAAAAAPKWQkQOiVDQAA8w9vjYQAAADzD29VdDHSDylsJDC5QAAAAEG4BAAAAGYPb7QkkAAAAGYPb7wkoAAAAA8p"
    sBase64 .= "VCRQDylMJGAPKXQkcA8pvCSAAAAADylkJEBIOesPhTr///9Mi6wk0AEAAOm88///ZpBJg/oOD4Y9BgAASInGSIPm8EiNfvBIwe8ESIPHAYPnBw+EjQAAAEiD"
    sBase64 .= "/wF0ckiD/wJ0XEiD/wN0RkiD/wR0MEiD/wV0GkiD/wYPheQFAADzRw9vdCUARw8RNCBJg8QQ80cPb3wlAEcPETwgSYPEEPNDD29sJQBDDxEsIEmDxBDzQw9v"
    sBase64 .= "TCUAQw8RDCBJg8QQ80MPb2QlAEMPESQgSYPEEPNDD29UJQBDDxEUIEmDxBBJOfR0cPNDD290JQBDDxE0IPNDD298JRBDDxF8IBDzRw9vRCUgRw8RRCAg80MP"
    sBase64 .= "b0QlMEMPEUQgMPNHD29MJUBHDxFMIEDzRw9vVCVQRw8RVCBQ80cPb1wlYEcPEVwgYPNHD29kJXBHDxFkIHBJg+yASTn0dZBJjVQ1AEgB8Ukp8kg58A+EGfb/"
    sBase64 .= "/0mJwEkp8E2NWP9Jg/sGdiZJi3w1AEgB3kqJPD5NicdJg+f4TAH6TAH5TSn6QYPgBw+E4/X//w+2MkCIMU2F0g+E1PX//0QPtmIBRIhhAUmD+gEPhMH1//9E"
    sBase64 .= "D7ZCAkSIQQJJg/oCD4Su9f//RA+2WgNEiFkDSYP6Aw+Em/X//w+2egRAiHkESYP6BA+EifX//0QPtnoFRIh5BUmD+gUPhHb1//9ED7ZSBkkBxUSIUQaLS0gB"
    sBase64 .= "wYlLSEkpwQ+FbfX//+ms7///Dx9AAEiJ30yJjCTYAQAA6IAEAABMi4wk2AEAAMeDzAAAAAAAAABJg+kBD4RO+f//STnpD4LOAQAARYn6SYnoQcHqA0SJ0kWJ"
    sBase64 .= "00SJ0ESJVCQc0epBg+MBg+D+RIl8JCyJVCQkRY1y/02Jx0aNJNUAAAAARIlcJCiNNMUAAAAARIl0JCBNic5MiSQkTYnsQYnFSIlsJBBIid1IifNmDx+EAAAA"
    sBase64 .= "AABEi0wkHEWFyQ+EIgEAAIN8JCABD4ZHAwAATInnSPfXSI0MLzH/SIP5Dg+HgQEAAEiLNCRMjV74ScHrA0mDwwFBg+MHD4SFAAAASYP7AXRsSYP7AnRZSYP7"
    sBase64 .= "A3RGSYP7BHQzSYP7BXQgSYP7BnQNTYsMJEwxTQC/CAAAAEmLDDxIMUw9AEiDxwhNixQ8TDFUPQBIg8cITYsEPEwxRD0ASIPHCEmLFDxIMVQ9AEiDxwhJiwQ8"
    sBase64 .= "SDFEPQBIg8cISYs0PEgxdD0ASIPHCEg5PCR0Yk2LHDxMMVw9AE2LTDwITDFMPQhJi0w8EEgxTD0QTYtUPBhMMVQ9GE2LRDwgTDFEPSBJi1Q8KEgxVD0oSYtE"
    sBase64 .= "PDBIMUQ9MEmLdDw4SDF0PThIg8dASDk8JHWnZg8fhAAAAAAASInvTQH8TSn+6LICAABMi3wkEE05/g+DtP7//0SLfCQsSInrTYnlTYnxTYX2D4Sl7f//i7vM"
    sBase64 .= "AAAAS41sDQBmkIn5RQ+2dQBBifyDxwGD4QdBwewDSYPFAcHhA0nT5k4xNOOJu8wAAABEOf8PhM8BAABMOe11yuld7f//Dx9EAADzQQ9vBCTzD29tAESLVCQk"
    sBase64 .= "Zg/vxQ8RRQBBg/oBD4ZuAQAA80EPb0wkEPMPb2UQZg/vzA8RTRBBg/oCD4RQAQAA80EPb1QkIPMPb10gZg/v0w8RVSBBg/oDD4QyAQAA80EPb3QkMPMPb30w"
    sBase64 .= "Zg/v9w8RdTBBg/oED4QUAQAA80UPb0QkQPNED29NQGZFD+/BRA8RRUBBg/oFD4TzAAAA80UPb1QkUPNED29dUGZFD+/TRA8RVVBBg/oGD4TSAAAA80UPb2Qk"
    sBase64 .= "YPNED29tYGZFD+/lRA8RZWBBg/oHD4SxAAAA80UPb3QkcPNED299cGZFD+/3RA8RdXBBg/oID4SQAAAA80EPb4QkgAAAAPMPb62AAAAAZg/vxQ8RhYAAAABB"
    sBase64 .= "g/oJdG3zQQ9vjCSQAAAA8w9vpZAAAABmD+/MDxGNkAAAAEGD+gp0SvNBD2+UJKAAAADzD2+doAAAAGYP79MPEZWgAAAAQYP6C3Qn8w9vtbAAAADzQQ9vvCSw"
    sBase64 .= "AAAAZg/v9w8RtbAAAABmLg8fhAAAAAAARItEJChFhcAPhOL9//9EiepJiwQcSDFE1QDp0f3//5Ax/+nI/P//Zg8fhAAAAAAASInf6HgAAADHg8wAAAAAAAAA"
    sBase64 .= "TDntD4R96///Mf/p3v3///NFD29tAEG8EAAAAEUPESjpB/r//0yJ6jH26eb6//9Bg8kKTI18JFBMjWQkMEWJyEyNtCSQAAAA6VHt//9FMdJFMcCF7Q+Ewvv/"
    sBase64 .= "/+km6///McDDZi4PH4QAAAAAAJBBV0iJ+EFWQVVBVFVTSIHsoAAAAEiLdyhMi2dQSItXCEiLT3hIi1hYTIuAgAAAAEiJdCQgTItIEEyLH0iJFCRIi6+gAAAA"
    sBase64 .= "TItoOEiJXCRISIt/MEyJRCRoTIlMJAhMi5CoAAAASIl8JChMiWwkMEyLcGBIi3AYTItAIEyJpCSIAAAASYnMSIuYkAAAAEyLaEhMiXQkUEyLcHBMi7iIAAAA"
    sBase64 .= "SIl0JBBIi1BASIt4aEiJXCR4SIuwmAAAAEyJRCQYTIlsJEBMi4iwAAAATIl0JGBMiXwkcEyLuLgAAABIiVQkOEiLkMAAAABIiXwkWEiNPc0nAABIibQkgAAA"
    sBase64 .= "AEiNNY4nAABIibwkmAAAAEiNPV8nAAAPH4AAAAAASItMJCBIi5wkiAAAAEyLRCQoTIs0JEyLbCRITDHZSDHZTTHGSItcJGhMi0QkME0x7kyLbCQITDHhSTHe"
    sBase64 .= "SItcJFBIMelNMcVMi0QkcE0x1kkx3UiLXCQ4TTHFTItEJBBNMc1JMdhIi1wkWEkx2EiLXCR4STHYSItcJBhNMfhMiYQkkAAAAEyLRCRATDHDSYnYSItcJGBJ"
    sBase64 .= "MdhIi5wkgAAAAEkx2EyJ80kx0EjRw0wxw0kx20kx3EyJGEyLXCQgTIlgeEyLJCRJMdtMiVgoTIucJIgAAABJMdtIMetIi2wkKEiJmKAAAABMietMiVhQSNHD"
    sBase64 .= "TItcJEhIMctIMd1JMdtJMdxMiVhYTIlgCEiJaDBIi2wkaEyLnCSQAAAASDHdTDHTSdHATYnaSImogAAAAE0x6EjRwUnRwkiLbCRQTItsJDhMMdlNMfJMi3Qk"
    sBase64 .= "CEiJmKgAAABIi1wkMEwx1U0xxUyLXCRgTTHWSIloYEiLrCSAAAAATIlwEEyLdCRwTDHTSTHLSIlYOEiLXCR4SDHNTTHWTTHKTItMJBBMiWhATImQsAAAAEyL"
    sBase64 .= "VCRYTDHDTTHBTImwiAAAAE0xwk0x+EyLfCQYTIlIGEyJgLgAAABMi0QkQEkxz0yJUGhJMchIMdFMiXggMdJIiZiQAAAATIlASEyJWHBIiaiYAAAASImIwAAA"
    sBase64 .= "AA+2DBcPtlwXAkQPtlwXA0yNNMgPtgwWTI082E2LLkqNLNhJ08QPtkwWAU2JJkQPtmQXAUnTxQ+2TBYCTo0U4E2LCk2JKk2LB0QPtmwXBEnTwQ+2TBYDRA+2"
    sBase64 .= "VBcFTYkPTIt1AE6NJOhJ08APtkwWBE6NPNBMiUUASYscJEnTxg+2TBYFRA+2RBcGTYk0JE2LD0jTww+2TBYGTo0cwEQPtnQXB0mJH0mLK0nTwQ+2TBYHTo0s"
    sBase64 .= "8EiDwghNiQtNi2UASNPFSYltAEiD+hgPhTD///9Mi2AYTIsITItAEEiLUCBIi0gITYniSffRTItoMEyJw0mJ10n30kyLWEBJIclJIdJI99NJ99dJMdFMIzhI"
    sBase64 .= "i1BITCHjTTHnTIntTItgOEyLcChIMctNMcJMiXwkEEj31UyJeBhJiddMIeVI99FIiRwkSffXTDH1SIlYCEyJ400h90n31kyJVCQISPfTTSHuTTHfTIlQEE2J"
    sBase64 .= "2kwh20kx1kn30kwx60yLaFhMiUwkGEkh0kyJSCBNMeJIiWgoTItgYEyJ6kiJbCQgSPfSSIlcJChMIeJMieVIiVgwSPfVTIlUJDBMiVA4TIl8JDhMiXhATIl0"
    sBase64 .= "JEBMiXBITItwUEyLWGhMi0hwTDHyTIt4eE2Jykwh3UyJ20iJUFBJ99JMMe1I99NIiZQkiAAAAE0h8kn31kwhy0iJbCRITSHuTIuoiAAAAE0x2kwx400xzkyL"
    sBase64 .= "mJAAAABIiWhYTIl0JGBMi4iYAAAATInqTIlwcEyLsIAAAABMid1I99JIiVwkUEwh2kj31U2J9EiJWGBMictMMfJJ99RI99NMiVQkWE0h7EyJUGhNMfxMIc1M"
    sBase64 .= "IftJ99dMMdtNIfdMi7C4AAAATDHtTTHPSIlcJHhMIcFMi6jAAAAASImYkAAAAEiLmKgAAABNifFMibwkgAAAAEn30UyJuJgAAABMi7iwAAAATSHpSIlsJHBI"
    sBase64 .= "iaiIAAAASIndTYn6TTH5SPfVSIlUJGhJ99JIiZCAAAAATCH9TYnvTSHySIuQoAAAAEn310kx2kyJYHhIMdVJIddI99JIiaigAAAASCHaTTH3TImQqAAAAEwx"
    sBase64 .= "6kgzCEyLhCSYAAAASYnLTImIsAAAAEiNDSMjAABMibi4AAAASImQwAAAAEmDwAhNM1j4TIkYTImEJJgAAABJOcgPhZH6//9IgcSgAAAAW11BXEFdQV5BX8MP"
    sBase64 .= "H4AAAAAAQVdJifNIidCJykFWQVVBVEmJ/FVMic1TSI1fEEiB7MgAAABEi28cRIt3GItPDESLfxRIiVwkeEGLWwhEi08IRIlsJDxFi2sMi3cERIl0JEBFizNE"
    sBase64 .= "ixeJTCQ4icFEiXwkRIt/EEjB6CCJXCQIRIlsJChEiXQkUEWLewRFi2scQYtbGMdEJGQHAAAARYtzEESJfCRMRIlsJAxFi3sURYtrLIlcJBBEiXQkJEGLWyhF"
    sBase64 .= "i3MgRIl8JCxEiWwkFEWLeyRFi2s8iVwkWESJdCRUQYtbOEWLczBFi1s0SIlsJHBEiUQkSESJfCQwQb869U+lRIlsJDREi2wkUIlcJCC7Z+YJakSJdCQcQb5y"
    sBase64 .= "8248RIlcJBhBu4WuZ7tMiWQkaEWJ/EWNRD0Ai2wkTEUBwkSLRCQsRDHRQQHqi2wkEMHBEAHLMd/BzwxBAfpEMdHByQhEjSwLi1wkCEQx78HPB4l8JGCLfCRE"
    sBase64 .= "AfsB84t0JCgx2MHAEAHzi3QkQEaNPBhEMf9BiftBwcsMRAHbMdjByAhBAceJRCRci0QkJEUx+wHwQcHLB0EBwYtEJDhEMcrBwhBBAdZEMfbBzgxFAcFEi0Qk"
    sBase64 .= "PEEB8UKNfAUAi2wkSEQxygHHi0QkDMHKCDH9QQHWwcUQAceLRCRURDH2QQHswc4HRTHgQQHCi0QkMEHByAxFAdpEAccx/cHNCEEB7EQx1UEBwotEJFzBxRBF"
    sBase64 .= "MeBBAe5BwcgHRTHzQcHLDEUB2kQx1cHNCIlsJEhBAe6LbCRYRTHzAetBwcsHiWwkXAHzRIlcJEQx2cHBEEEBzEQx5kGJ84t0JBRBwcsMAfNCjTQbi1wkHDHx"
    sBase64 .= "QQHZwckIRQHBQQHMRDHIRTHjwcAQQcHLB0KNHChEi2wkGESJXCRAQTHYQcHIDEUB6USLbCRgRQHBRDHIwcgIAcNBMdhBwcgHRIlEJDxEi0QkIEQBx0aNBC9E"
    sBase64 .= "ie9EMcLBwhBGjRw6RIt8JDREMd/BzwxFAfhEi3wkEEWNLDhEMepEiWwkOESLbCQIi2wkKESLRCQMwcoIQQHTiWwkCItsJBhEMd9EiUQkKESLRCQkwc8HiWwk"
    sBase64 .= "DItsJCxEiUQkEESLRCQUiWwkFItsJByDbCRkAYlsJFiLbCQgiWwkGItsJDCJbCQci2wkNIlsJCB0QotsJFREiUQkMESLRCQoiWwkNItsJExEiUQkJESLRCRc"
    sBase64 .= "iWwkVItsJFBEiUQkKIlsJCxEiWwkUESJfCRM6YD9//9mkESLRCRESItsJHBFieVEiZQkgAAAAESLfCRITItkJGhEibQkqAAAAESJhCSUAAAARItEJEBEibwk"
    sBase64 .= "vAAAAESJhCSYAAAARItEJDyJtCSEAAAARImEJJwAAABEi0QkOImMJLAAAABEiYQkjAAAAEyNRTBEiawkrAAAAESJjCSIAAAAiYQktAAAAImcJKAAAACJlCS4"
    sBase64 .= "AAAARImcJKQAAACJvCSQAAAATTnEcwpMi0QkeEw5xXJlZg9vhCSgAAAAZg/vhCSAAAAAZg9vlCSwAAAAZg/vlCSQAAAADxFFAPNBD28MJGYP74wkoAAAAA8R"
    sBase64 .= "VRAPEU0g80EPb1wkEGYP75wksAAAAA8RXTBIgcTIAAAAW11BXEFdQV5BX8NBMdpEMd5FMfExz0SJVQBBMxwkiV0giXUERTNcJAREiU0IRItMJDhEiV0kRTN0"
    sBase64 .= "JAhFMelEiXUoRIt0JEBEiU0MRYtUJAyJfRBBMdZFMepEiVUsQTNMJBCJTTCLTCREMcGJTRRBM0QkFIlFNESJdRhBM1QkGIlVOItUJDxEMfqJVRxBi3QkHEQx"
    sBase64 .= "/ol1POld////Dx+AAAAAAEiF0g+ERwYAAEFXTI1fKEFWSYn+QVVBVFVIidVTSInzSIHsOAEAAItPaGYPH0QAAEWLZmxEieLB4gYByoH6AAQAAA+EBgQAAIP5"
    sBase64 .= "QA+ERwMAAL9AAAAAQYnIKc9LjQwDSDnvSA9H/UiNd/9Ig/4GD4YcAwAAS41UBihMjVMBRTHtSYnRTSnRSYP5Dg+HIAEAAEiJ+IPgBw+EggAAAEiD+AF0akiD"
    sBase64 .= "+AJ0V0iD+AN0REiD+AR0MUiD+AV0HkiD+AZ0Cw+2E0G9AQAAAIgRRg+2BCtGiAQpSYPFAUYPtiQrRogkKUmDxQFGD7Y8K0aIPClJg8UBRg+2FCtGiBQpSYPF"
    sBase64 .= "AUYPtgwrRogMKUmDxQFCD7Y0K0KINClJg8UBTDnvdGJCD7YEK0KIBClCD7ZUKwFCiFQpAUYPtkQrAkaIRCkCRg+2ZCsDRohkKQNGD7Z8KwRGiHwpBEYPtlQr"
    sBase64 .= "BUaIVCkFRg+2TCsGRohMKQZCD7Z0KwdCiHQpB0mDxQhMOe91oQ8fAEGLTmhIAfsB+UGJTmhIKf0PhZr+//9IgcQ4AQAAW11BXEFdQV5BX8MPH4QAAAAAAEiD"
    sBase64 .= "/g4PhosEAABJifhJg+DwTY1g8EnB7ARJg8QBQYPkBw+EhwAAAEmD/AF0bUmD/AJ0WEmD/AN0Q0mD/AR0LkmD/AV0GUmD/AYPhTQEAADzQg9vHCtCDxEcKkmD"
    sBase64 .= "xRDzQg9vJCtCDxEkKkmDxRDzQg9vBCtCDxEEKkmDxRDzQg9vDCtCDxEMKkmDxRDzQg9vNCtCDxE0KkmDxRDzRg9vBCtGDxEEKkmDxRBNOcV0b/NGD28MK0YP"
    sBase64 .= "EQwq80YPb1QrEEUPEVQVEPNGD29cKyBFDxFcFSDzRg9vZCswRQ8RZBUw80YPb2wrQEUPEWwVQPNGD290K1BFDxF0FVDzRg9vfCtgRQ8RfBVg80IPb2wrcEmD"
    sBase64 .= "7YBBDxFsFfBNOcV1kUqNBANMAcFMKcZMOccPhKD+//9Jif9NKcdNjVf/SYP6BnYiTosMA06JDAJMifpIg+L4SAHQSAHRSCnWQYPnBw+Ebv7//0QPtgBEiAFI"
    sBase64 .= "hfYPhF7+//9ED7ZgAUSIYQFIg/4BD4RL/v//RA+2aAJEiGkCSIP+Ag+EOP7//0QPtngDRIh5A0iD/gMPhCX+//9ED7ZQBESIUQRIg/4ED4QS/v//RA+2SAVE"
    sBase64 .= "iEkFSIP+BQ+E//3//w+2cAZAiHEG6fL9//9mkEUx7en4/P//80EPb24oRTHASYtWIEWF5PNBD29+OEEPlMBIjXQkMEyJ9/NBD29WSPNBD29eWLlAAAAATI1M"
    sBase64 .= "JHBMiVwkCEGDxAEPKWwkMA8pfCRADylUJFAPKVwkYOi+9v//v0AAAABmD29kJHBmD2+EJIAAAABIOf1Mi1wkCGYP78lFiWZsSA9G/UHHRmgAAAAARTHAQQ8R"
    sBase64 .= "JkyJ2UEPEUYQSI13/0EPEU4oQQ8RTjhBDxFOSEEPEU5Y6Rz8//9Ni24gRTHARYXk80EPb3YoQQ+UwPNFD29GOEyNTCRw80UPb05I80UPb1ZYQYPIAkyJ6kyJ"
    sBase64 .= "90iNdCQwuUAAAABMiVwkCA8pdCQwRA8pRCRARA8pTCRQRA8pVCRg6AL2//9NjU0BQYPlAUyLXCQID4SQAQAASI2EJPAAAABFi2ZwTIlMJBBMjawksAAAAEiJ"
    sBase64 .= "RCQIZkQPb1wkcGZED2+kJIAAAABIiVwkGEyJXCQoSIlsJCBEieVNifRNic4PH4QAAAAAAESNff9Mi0wkCLlAAAAAMdJNiftFiXwkcEG4BAAAAInrScHjBUyJ"
    sBase64 .= "7knR7kyJ/UQPKZwk0AAAAEuNfBx080QPb28Q80QPbzdIjT3zGAAARA8ppCTgAAAARA8ptCSwAAAARA8prCTAAAAA6DP1//9mRA9vnCTwAAAAZkQPb6QkAAEA"
    sBase64 .= "AEQPKVwkcEQPKaQkgAAAAEH2xgEPhGb///+J2kyLTCQQSItcJBhNieZIi2wkIEyLXCQov0AAAABJwecFZg/v/2ZED289lxgAAEg5/WYPby2cGAAAS41MPnBI"
    sBase64 .= "D0b9RA8RWQRFMcBEDxFhFEyJ2UGJVnBIjXf/TYlOIEnHRmgAAAAARQ8RPkEPEW4QQQ8RfihBDxF+OEEPEX5IQQ8RfljpN/r///MPbxNBvRAAAAAPERLpuvv/"
    sBase64 .= "/0iJ2EUxwOmQ/P//w0WLfnBmRA9vXCRwZkQPb6QkgAAAAEGNVwHpVP///5BIifhIiz5IMzpIidGJ+kjB7yDzD28ISA+v12ZID27CDxYGZg/UwQ8RAEyLRghM"
    sBase64 .= "i0kIDxLQZkkPfsJmSA9+100xwU0BwkWJy0nB6SBMiRBND6/LTAHPSIl4CEyLVhBMi0EQTTHQTANQGEyJwkWJwUyJUBhIweogSQ+v0UgDUBBIiVAQTIteGEiL"
    sBase64 .= "eRhMMd9JAdNIifpBifhMiVgQSMHqIEkPr9BMAdJIiVAYTItWIEyLSSBNMdFMA1AoTYnLRInPTIlQKEnB6yBMD6/fTANYIEyJWCBIi1YoTItBKEkx0EwB2k2J"
    sBase64 .= "wUWJw0iJUCBJwekgTQ+vy00B0UyJSChIi34wTItRMEkx+kgDeDhMidJFidBIiXg4SMHqIEkPr9BIA1AwSIlQMEiLdjhIi0k4SDHxSAHWQYnJSMHpIEiJcDBM"
    sBase64 .= "D6/JSQH5TIlIOMNmDx+EAAAAAABIi0YISIsWSDNHCEgzF0j34kgx0MNmZi4PH4QAAAAAAEFXSInxQVZJif5BVUFUVVNIgexYAQAASItHQEiJRCQYSD3wAAAA"
    sBase64 .= "D4bpBgAARItvSPMPbx/zD29XEPMPb08gSY11//MPb0cwRIlsJFBIifcPKZwk0AAAAEjB7wYPKZQk4AAAAA8pjCTwAAAADymEJAABAAAPhFwCAABMiWwkIA8S"
    sBase64 .= "4w8S6g8S8UiNBSIVAABIiXQkQA8S+GZJD37kTI08+EyJdCQwSY2WkAAAAGZJD37aTIk8JGZID37tZkkPftFmSA9+80iJTCRIZkkPfshmSQ9++2ZID37HZg8f"
    sBase64 .= "hAAAAAAATIsyTIsoTIt6CEiLcAhNMfVEielJwe0gTDH+SQ+vzUmJ9UnB7SBMAflBifdIi3AYTQ+v70yLehhJAcpMMf5NAfVMi3IQTQHsTItoEE0x9USJ6UnB"
    sBase64 .= "7SBJD6/NQYn1SMHuIEwPr+5Ii3AoTAH5TIt6KE0B9UyLciBJAclMAe1Mi2ggTDH+TTH1TInpRYntSMHpIEkPr81Mi2gwTAH5SYn3ifZJwe8gSQHITA+v/kiL"
    sBase64 .= "cDhNAfdMi3IwTAH7TIt6OE0x9UyJ6Uwx/kWJ7UjB6SBIg8JASIPACEkPr81MAflBifdIwe4gTA+v/kgBz00B900B+0g5BCQPhQX///9Mi2wkIEyJlCTQAAAA"
    sBase64 .= "TImkJNgAAABIi3QkQEyJjCTgAAAATIt0JDBIiawk6AAAAEiLTCRITImEJPAAAABIiZwk+AAAAEiJvCQAAQAATImcJAgBAABJg/0/D4emAAAASY1uUEG7PwAA"
    sBase64 .= "AEG5QAAAAEuNVC5QTInI80QPbwJIwegERA8phCQQAQAASIP4AQ+E1QIAAPNED29KEEQPKYwkIAEAAEiD+AIPhLwCAADzRA9vUiBEDymUJDABAABIg/gED4Wj"
    sBase64 .= "AgAA80QPb1owTI2EJBABAABEDymcJEABAABNhe10aUmNrpAAAABBuUAAAABMjbwkUAEAAOkuAwAASYP9QA+FZw4AAE+NRC5Q80UPbzjzQQ9vWBDzQQ9vUCDz"
    sBase64 .= "QQ9vSDBMjYQkEAEAAEQPKbwkEAEAAA8pnCQgAQAADymUJDABAAAPKYwkQAEAAEyJxkiNvCTQAAAASIlMJCBIjRXuEgAA6FD7//9Mi5wk2AAAAEyLjCTQAAAA"
    sBase64 .= "SL4s9yGtHN7UbUi46YOQl9tyQKRIi1wkGEyLlCToAAAATDHOTDHYTIuEJOAAAABIi6wk+AAAAEj35kiLTCQgSInGSInXSLikt7NnH8t55ki6TszA5XiCWtBM"
    sBase64 .= "McBMMdJI9+JIMcJIifhIi7wk8AAAAEgx8EiNNAJIuIfK64WxeTeeSLp090MkjuA1kEgPr9hIMepIuH3M/3IhuAhGSDH4SPfiSAHeSIucJAgBAABJidRIuruR"
    sBase64 .= "wwDLiNBlSTHESDHaSLjmgTomTDwoUkkB9EiLtCQAAQAASDHwSPfiSIkEJEiLBCRIiVQkCEgxwkqNBCJJvPl5N56RZ1YWSInCSMHqJUgxwkkPr9RIidBIwegg"
    sBase64 .= "SDHCSLi0WTHIn37J2UkxwUiJEUi4eHNk6sWsgzRJMcNMichIiVEQSffjSYnRSTHBSLhP69QnPa6ywkkPr0ZASSnBSLjT68PFgaD/+kkxwEi4E2PrFw3dUbdJ"
    sBase64 .= "McJMicBJ9+JIMcJIuPDaSdMWVSYpTY1EEf9IMfhIutRonisWvlh9SDHVSPflSInXSLrQMc5FyzqPlUgxx0gx00i4R6H8j/i40XpIMcZMAcdIifBI9+NIMcJI"
    sBase64 .= "AfpIidBIweglSDHQSQ+vxEiJwkjB6iBIMdBIiUEISIHEWAEAAFtdQVxBXUFeQV/DTInPTI2EJBABAABNidpIg+fwSAH9SY0UOEkp+kH2wQ8PhJAAAABJKftN"
    sBase64 .= "jWMBSYP7BnYnS40cLkyLXB9QTImcPBABAABMiedIg+f4SAH9SAH6SSn6QYPkB3RcRA+2fQBEiDpNhdJ0Tw+2RQGIQgFJg/oBdEJED7ZlAkSIYgJJg/oCdDMP"
    sBase64 .= "tl0DiFoDSYP6A3QmRA+2XQREiFoESYP6BHQXD7Z9BUCIegVJg/oFdAlED7ZVBkSIUgZJja6QAAAAT408CEiD/g4PhqwMAADzRA9vZQBMiehIwegERQ8RJ0iD"
    sBase64 .= "+AF0HPNED29tEEUPEW8QSIP4A3UL80QPb3UgRQ8RdyBMiepIg+LwSAHVSQHXSCnW9kQkUA8PhMn8//9JKdVNjWX/SYP8BnYyTYucFpAAAABIjZpQAQAASI08"
    sBase64 .= "HE2JXDnATYnpSYPh+EwBzU0Bz0wpzkGD5QcPhIr8//9ED7ZtAEWIL0iF9g+Eefz//0QPtlUBRYhXAUiD/gEPhGb8//8PtlUCQYhXAkiD/gIPhFT8//8PtkUD"
    sBase64 .= "QYhHA0iD/gMPhEL8//9ED7ZlBEWIZwRIg/4ED4Qv/P//RA+2XQVFiF8FSIP+BQ+EHPz//w+2dQZBiHcG6Q/8//9MjZeQAAAASIP4EA+GVAoAAEm4h8rrhbF5"
    sBase64 .= "N55MjXjwTA+vwEyJPCRIPYAAAAAPhzsCAABIjWj/TYn5SI0dWg4AAEjB7QWJ6EGJ78HgBEHB5wWJRCQgSJhNY+9NjRwCSSnBSY10HQBEiXwkQE0B0UyJ3+hV"
    sBase64 .= "+P//TInPSo10KxBOjSQA6ET4//9Ni0EITQMBTYsLTQNLCE2NPARNMeBJMcGF7Q+EKQEAAItEJCCLfCRASIs0JIPoEI1X4EiYTGPaTY0kAkgpxk2NLDJMiedJ"
    sBase64 .= "jTQb6Pb3//9KjXQbEEyJ70iJRCQw6OT3//9Ii3QkMEiNPDBJAfBMAchNi00ITQNNAEkB/00xyE2LDCRNA0wkCEkxwYP9AQ+EtwAAAItEJCCLVCRATIskJIPo"
    sBase64 .= "IIPqQEiYTGPaTY0sAkkpxEmNNBtNAdRMie/ohff//0qNdBsQTInnSIlEJCDoc/f//0iLdCQgSI08MEkB8EwByE2LDCRNA0wkCEkB/00xyE2LTQBNA00ISTHB"
    sBase64 .= "g/0CdEpIiywkSIneTInX6Db3//9Ig8YQTAHVSYnCSInv6CT3//9JjRwCTQHCTAHITItFAE2LjpAAAABMA0UISQHfTQOOmAAAAE0x0EkxwU+NLAhNif5Ju4fK"
    sBase64 .= "64WxeTeeSL5P69QnPa6ywk2J7EnB7iVND6/YSbhjrrLCd8rrhUnB7CVND6/ITTH+Sb/5eTeekWdWFk0x7E0Pr/dND6/nTQHLTInwTIniSMHoIEjB6iBJMcZJ"
    sBase64 .= "MdRIi1QkGEyJMUyJYRBID6/WSQHTTInfSMHvJUkx+00Pr99NidlJwekgTTHLSffbTIlZCOmt+///TIuvmAAAAEyLn5AAAABIicZIunwBgSz3Ia0cSInXSYue"
    sBase64 .= "qAAAAEjB7gRIuLj+bDkjpEu+TDHvTDHYSYuuoAAAAEj350gxwkmNhqAAAABKjTwCSImEJJgAAABIunJApKS3s2cfSLje1G3pg5CX20gx6Egx2kj34kiJRCQg"
    sBase64 .= "SItEJCBIMcJJjYawAAAATI0MOkmLlrAAAABJi764AAAASImEJIAAAABIuMt55k7MwOV4SDHQSImUJJAAAABIuoJa0H3M/3IhSIm8JIgAAABIMddI9+dIiUQk"
    sBase64 .= "IEiLRCQgSDHCSY2GwAAAAEqNPApJi5bAAAAASIlEJGhIuLgIRnT3QySOTYuOyAAAAEgx0EiJVCRgSLrgNZDmgTomTEyJTCRYSTHRSffhSIlEJCBIi0QkIEgx"
    sBase64 .= "wkmNhtAAAABMjQw6SYuW0AAAAEiJRCRASLg8KFK7kcMAy0mLvtgAAABIMdBIiVQkeEi6iNBlixtTLqNIiXwkcEgx10j350iJRCQgSItEJCBIMcJJjYbgAAAA"
    sBase64 .= "So08Ck2LjugAAABJi5bgAAAASImEJLgAAABIuHFkSJeiDflOSDHQTImMJMAAAABIiZQkyAAAAEi6OBnvRqnerNhJMdFJ9+FIiUQkIEiLRCQgSDHCSY2G8AAA"
    sBase64 .= "AEyNDDpJi5bwAAAASYu++AAAAEiJhCSgAAAASLio+nY/45w0P0gx0EiJlCSwAAAASLr53LvHxwtPHUiJvCSoAAAASDHXSPfnSIlEJCBIi0QkIEiJVCQoSDHC"
    sBase64 .= "SY2GAAEAAEqNPApJi5YAAQAASIlEJCBIuIpR4EvNtFkxTYuOCAEAAEgx0EiJVCRISLrIn37J2XhzZEyJTCRQSTHRSffhSIlEJDBIi0QkMEiJVCQ4SDHQSAH4"
    sBase64 .= "SYnEScHsJUkxxEi4+Xk3npFnVhZMD6/gTIngSMHoIEkxxEiD/ggPhLsBAABIuDkjpEu+fAGBSLos9yGtHN7UbUkzhhABAABJM5YYAQAASPfiSIlEJDBIi0Qk"
    sBase64 .= "MEiJVCQ4SDHCSQHUSIP+CQ+EdwEAAEi46YOQl9tyQKRIuqS3s2cfy3nmSTOGIAEAAEkzligBAABI9+JIiUQkMEiLRCQwSIlUJDhIMcJJAdRIg/4KD4QzAQAA"
    sBase64 .= "SLhOzMDleIJa0Ei6fcz/ciG4CEZJM4YwAQAASTOWOAEAAEj34kiJRCQwSItEJDBIiVQkOEgxwkkB1EiD/gsPhO8AAABIuHT3QySO4DWQSLrmgTomTDwoUkkz"
    sBase64 .= "hkABAABJM5ZIAQAASPfiSIlEJDBIi0QkMEiJVCQ4SDHCSQHUSIP+DA+EqwAAAEi4u5HDAMuI0GVIuosbUy6jcWRISTOGUAEAAEkzllgBAABI9+JIiUQkMEiL"
    sBase64 .= "RCQwSIlUJDhIMcJJAdRIg/4NdGtIuJeiDflOOBnvSLpGqd6s2Kj6dkkzhmABAABJM5ZoAQAASPfiSIlEJDBIi0QkMEiJVCQ4SDHCSQHUSIP+D3UrSLg/45w0"
    sBase64 .= "P/ncu0i6x8cLTx2KUeBJM4ZwAQAASTOWeAEAAEj34kgxwkkB1EyLDCRIjTUbCAAATQHrSAHrTQHRTInP6MPx//9Ig+53TInXTo08IEyLZCQY6K7x//9Ii7wk"
    sBase64 .= "mAAAAEiDxhBJAcBJwewF6Jbx//9Ii7wkgAAAAEiDxhBJMdhJMcPof/H//0iLfCRoSIPGEEkBwOhu8f//SItcJGBIi2wkWEiDxhBMi6wkkAAAAEiLvCSIAAAA"
    sBase64 .= "SQHDSAHdTAHvSTHoSTH7SIt8JEDoN/H//0iLvCS4AAAASIPGEEkBwOgj8f//SItcJHhIi5QkwAAAAEkBw0iLbCRwSIuEJMgAAABIi7wkoAAAAEgB3UgBwkwx"
    sBase64 .= "wkkx60iDxhBJidDo5vD//0iLfCQgSIPGEEkBwOjV8P//SIt0JEhIi3wkUEyLrCSoAAAASIuUJLAAAABOjRwYSLj5eTeekWdWFkgB/kkB1Uwxxk0x3UmJ8E2J"
    sBase64 .= "60nB6CVJweslSTHwTTHrTA+vwEwPr9hMicVMidtIwe0gSMHrIEkx6Ekx20mD/AQPhIMBAABJi54YAQAASYuuEAEAAEi4OSOkS758AYFIuiz3Ia0c3tRtSYu2"
    sBase64 .= "KAEAAEgx2kgx6EgB60j34kgxwki46YOQl9tyQKRKjTwCTYuGIAEAAEi6pLezZx/LeeZIMfJMMcBMAcZI9+JIMf5JifBIiQQkSIsEJEiJVCQISDHQTAHYSDHD"
    sBase64 .= "SYnbSYP8BQ+E9wAAAEmLvjgBAABJi64wAQAASLhOzMDleIJa0Ei6fcz/ciG4CEZJi55IAQAATYuGQAEAAEgx+kgx6EgB70j34kgxwki45oE6Jkw8KFJIjTQy"
    sBase64 .= "SDHYSLp090MkjuA1kEwxwkkB2Ej34kkx8EiJBCRIiwQkSIlUJAhIMdBMAdhIMcdJiftJg/wHdXJJi55YAQAASYu+UAEAAEi4u5HDAMuI0GVIuosbUy6jcWRI"
    sBase64 .= "SYuuaAEAAEgx+Egx2kgB30j34kgxwki4l6IN+U44Ge9KjTQCTYuGYAEAAEi6RqnerNio+nZIMepMMcBJAehI9+JJMfBIMdBMAdhIMcdJiftMi3QkGEyJz0iN"
    sBase64 .= "NQwFAADo0O7//0iDxhBPjWQy4E6NFABMiefou+7//02LBCRNA0QkCEwB2E2LGU0DWQhNMdBNidlJMcHpn/f//0G7PwAAAEG5QAAAAEuNbC5QTSnrTSnpSYP7"
    sBase64 .= "Dg+H4vD//0yNhCQQAQAATYnaTInC6e7z//9IhcAPhNcBAABIg3wkGAMPtq+QAAAAD4YqAQAASIN8JBgIRIu/kAAAAA+GzwEAAEiLXCQYTIuHkAAAAEi/uTlC"
    sBase64 .= "6ntzgmdJuTpSlgk7vFavSbuHyuuFsXk3nkmLdBr4TDHHSIn4SA/PSTHxSffhSQHZSDHCTAHKSblYPdaSdnkCwkgB+kkx8Ui/+Xk3npFnVhZIidBIweglSDHQ"
    sBase64 .= "SA+vx0iJwkjB6iBIMdBIukkjNjMAP5dZSIkBSInwSI1z/0wxwEjB5jZIMdBJ9+NMjQQGRInOuHbK64VID6/wTAHOSblP69QnPa6ywkgB1kiJ8EkPr/FID8hM"
    sBase64 .= "McBJ9+FJicBIidBMicJIAfBIweolTDHCSA+v10iJ1kjB7iBIMfJIiVEQSInCSMHqJUgx0EgPr8dIicJIweogSDHQSIlBCOl38v//MdLpm/P//0iJwkGJwEUP"
    sBase64 .= "tlwC/8HlEEjR6kHB4AgPtrQXkAAAAEQJxUi/T+vUJz2ussJBCetIvfl5N56xZ1YWweYYQQnzRInYQYHzm1onhw/IwcANTA+v3zWLICwwSA+vx02J2UnB6R1J"
    sBase64 .= "icZNMctJwe4dTA+v3Uwx8EgPr8VNid9Jwe8gSInDTTH7SMHrIEyJWRBIMdhMiRlIiUEI6dbx//9mD28FTgMAAEm6f0mNRiTDAWBMiVYQDxEG6bjx//9Ii1wk"
    sBase64 .= "GEWJ/knB5yBJuyXfmB5lHLKfSLqslMlNNCPwxEi/h8rrhbF5N55Bi0Qa/Em6otXsxXSxOsdJCcdIweAgTTHXTAnwTYn9TYn8SDHQScHEGEnBzQ9IjRSfTTHl"
    sBase64 .= "SPfiTTHvSb35eTeekWdWFk0Pr/tNifhJwegjSQHYTTHHTQ+v+0yJ/kjB7hxJMfdMiTlMjTxCTYn+TYn6ScHuA0nB6iVJMcZNMfpMifNND6/VSMHrI0kx3k0P"
    sBase64 .= "r/NNidRJwewgTTHiTInwTIlRCEjB6BxJMcZMiXEQ6d3w//9mLg8fhAAAAAAAZi4PH4QAAAAAAGYPH4QAAAAAAGDD//+ww///yMP//8DG//8Qx///gMr//6jK"
    sBase64 .= "//9wwv//wMv//8DM//9Qw///AAAAAAoHCxESAwUQCBUYBA8XEw0MAhQOFgkGAQAAAAAAAAAAAQMGCg8VHCQtNwIOGyk4CBkrPhInPRQsAAAAAAAAAAAAAAAA"
    sBase64 .= "AAAAAAAAAAAAAAAAAQAAAAAAAACCgAAAAAAAAIqAAAAAAACAAIAAgAAAAICLgAAAAAAAAAEAAIAAAAAAgYAAgAAAAIAJgAAAAAAAgIoAAAAAAAAAiAAAAAAA"
    sBase64 .= "AAAJgACAAAAAAAoAAIAAAAAAi4AAgAAAAACLAAAAAAAAgImAAAAAAACAA4AAAAAAAIACgAAAAAAAgIAAAAAAAACACoAAAAAAAAAKAACAAAAAgIGAAIAAAACA"
    sBase64 .= "gIAAAAAAAIABAACAAAAAAAiAAIAAAACAuP5sOSOkS758AYEs9yGtHN7UbemDkJfbckCkpLezZx/LeeZOzMDleIJa0H3M/3IhuAhGdPdDJI7gNZDmgTomTDwo"
    sBase64 .= "UruRwwDLiNBlixtTLqNxZEiXog35TjgZ70ap3qzYqPp2P+OcND/53LvHxwtPHYpR4EvNtFkxyJ9+ydl4c2TqxayDNNPrw8WBoP/6E2PrFw3dUbfw2knTFlUm"
    sBase64 .= "KdRonisWvlh9R6H8j/i40XrQMc5FyzqPlRYEKK/X+8q7S0B+Z+YJaoWuZ7ty8248OvVPpX9SDlGMaAWbq9mDHxnN4Ftn5glqha5nu3Lzbjw69U+lf1IOUYxo"
    sBase64 .= "BZur2YMfGc3gW8KU0zgFgAYt2JhHAdMGqpk9rrLCAAAAAIfK64WxeTeeT+vUJz2ussL5eTeesWdWFmOussJ3yuuFd8rrhQAAAADFZ1YWL+vUJ7F5N54AAAAA"
    sBase64 .= "/wD/AP8A/wAAAAAAAQAAAA=="
    return sBase64
}


; ===========================================================================
;  Load log (temporary, 1.1.1): steps of opening an mbox, with times
; ===========================================================================
; MboxBrowser-load.log beside the script (or in %TEMP%\MboxBrowser when that folder cannot be written).
; Each line is appended and the file closed at once, so after a hang the last line names the slow step.
class CLoadLog {
    static sPath := "", iStart := 0, iLast := 0

    static fStart(psMbox) {
        if CSettings.fsRead("LoadLog", "0") != "1"
            return   ; off unless MboxBrowser.ini has LoadLog=1 under [Settings] (1.2.0)
        if CLoadLog.sPath = "" {
            CLoadLog.sPath := A_ScriptDir "\MboxBrowser-load.log"
            if !CFiles.flFolderWritable(CLoadLog.sPath) {
                try DirCreate(A_Temp "\MboxBrowser")
                CLoadLog.sPath := A_Temp "\MboxBrowser\MboxBrowser-load.log"
            }
        }
        CLoadLog.iStart := CLoadLog.iLast := A_TickCount
        CLoadLog.fAppend("`r`n=== " FormatTime(, "yyyy-MM-dd HH:mm:ss") " " sAppName " " sAppVersion " | " psMbox
            . " | " CFormat.fsBytes(CFiles.fiSize(psMbox)) " | SQLite " CSqlite.sDllName)
    }

    static fWrite(psText) {
        if CLoadLog.sPath = ""
            return
        iNow := A_TickCount
        CLoadLog.fAppend(Format("{:8.3f} s (+{:7.3f} s)  {}", (iNow - CLoadLog.iStart) / 1000, (iNow - CLoadLog.iLast) / 1000, psText))
        CLoadLog.iLast := iNow
    }

    static fAppend(psLine) {
        try FileAppend(psLine "`r`n", CFiles.fsLongPath(CLoadLog.sPath), "UTF-8")
    }
}

; ===========================================================================
;  Open test (no window): MboxBrowser.ahk /opentest file.mbox report.txt
; ===========================================================================
; With a 4th argument (jobs), first builds the index again with that many jobs (replacing it).
; Opens the existing index of file.mbox (never changes it otherwise) the way the window does and
; writes the time of each step, the folder tree and the size of the root list. Exit code 0 = done.
fOpenTest(psMbox, psReport, piJobs := 0) {
    oLog := {sText: "", iStart: A_TickCount, iLast: A_TickCount}
    fMark(psText) {
        iNow := A_TickCount
        oLog.sText .= Format("{:8.3f} s (+{:7.3f} s)  {}`r`n", (iNow - oLog.iStart) / 1000, (iNow - oLog.iLast) / 1000, psText)
        oLog.iLast := iNow
    }
    try {
        if !CSqlite.flLoad()
            throw Error("no SQLite")
        sDb := CMboxIndex.fsDbPath(psMbox)
        if piJobs > 0 {
            CMainWindow.iIndexJobs := piJobs
            oBuild := piJobs > 1 ? CMboxIndex.foBuildParallel(psMbox, sDb, piJobs, (piDone, piTotal, piCount) => true)
                : CMboxIndex.foBuild(psMbox, sDb, (piDone, piTotal, piCount) => true)
            fMark("build jobs=" piJobs " ok=" oBuild.lOk " count=" oBuild.iCount " error=" oBuild.sError)
        }
        fMark("sqlite=" CSqlite.sDllName " mbox=" CFiles.fiSize(psMbox) " db=" CFiles.fiSize(sDb))
        oDb := CSqlite(sDb, true)
        fMark("integrity=" oDb.fsValue("PRAGMA quick_check") " msg=" oDb.fsValue("SELECT COUNT(*) FROM msg")
            . " label=" oDb.fsValue("SELECT COUNT(*) FROM label") " msg_label=" oDb.fsValue("SELECT COUNT(*) FROM msg_label")
            . " meta.messages=" oDb.fsValue("SELECT value FROM meta WHERE key = 'messages'"))
        oDb.fClose()
        fMark("check=[" CMboxIndex.fsCheck(sDb, psMbox) "]")
        oIndex := CMboxIndex(psMbox, sDb, (psKey) => fMark(psKey))
        fMark("loaded: e-mails=" oIndex.oRoot.iCount " folders=" oIndex.iFolders " no-label=" (IsObject(oIndex.oNoLabel) ? oIndex.oNoLabel.iCount : 0))
        aIds := oIndex.faIds(oIndex.oRoot, "date", true)
        fMark("root list ids=" aIds.Length)
        if aIds.Length
            fMark("first row: " oIndex.foRow(aIds[1]).sDate)
        for sNode, oNode in oIndex.oNodes
            if oNode.iLabelId
                oIndex.faIds(oNode, "date", true)
        fMark("lists of all " oIndex.oNodes.Count " folders")
        if IsObject(oIndex.oNoLabel)
            fMark("no-label list ids=" oIndex.faIds(oIndex.oNoLabel, "date", true).Length)
        oLog.sText .= "--- summary ---`r`n" CSummary.fsText(oIndex)
        oIndex.fClose()
        iExit := 0
    } catch as oErr {
        oLog.sText .= "ERROR " oErr.Message " (" oErr.What " line " oErr.Line ")`r`n"
        iExit := 1
    }
    CFiles.fsWriteText(psReport, oLog.sText, true)
    ExitApp(iExit)
}

; ===========================================================================
;  Self test (no window): MboxBrowser.ahk /selftest file.mbox report.txt
; ===========================================================================
; Builds the index next to the mbox (replacing it), writes the summary, a SHA-256 sidecar, exports every
; e-mail to "<file.mbox>-eml\" and writes a report with every e-mail's fields. Exit code 0 = done.
fSelfTest(psMbox, psReport, piJobs := 1) {
    sReport := ""
    try {
        if !CSqlite.flLoad()
            throw Error("no SQLite")
        sReport .= "sqlite=" CSqlite.sDllName "`r`n"
        sDb := CMboxIndex.fsDbPath(psMbox)
        CFiles.fDelete(sDb)
        iStart := A_TickCount
        CMainWindow.iIndexJobs := piJobs
        oBuild := piJobs > 1 ? CMboxIndex.foBuildParallel(psMbox, sDb, piJobs, (piDone, piTotal, piCount) => true)
            : CMboxIndex.foBuild(psMbox, sDb, (piDone, piTotal, piCount) => true)
        sReport .= "jobs=" piJobs " build ok=" oBuild.lOk " count=" oBuild.iCount " error=" oBuild.sError " ms=" (A_TickCount - iStart) "`r`n"
        sReport .= "check=[" CMboxIndex.fsCheck(sDb, psMbox) "]`r`n"
        oIndex := CMboxIndex(psMbox, sDb)
        sReport .= "folders=" oIndex.iFolders "`r`n"
        for sId in oIndex.faIds(oIndex.oRoot, "date", false) {
            oRow := oIndex.foRow(sId)
            sReport .= "#" sId " | " oRow.sDate " | utc=" oRow.xUtc " | raw=" oRow.sDateRaw " | size=" oRow.iSize " | off=" oRow.iOffset
                . " | from=" oRow.sSender " | to=" oRow.sRecipient " | subj=" oRow.sSubject " | deliv=" oRow.sDelivered " | fwd=" oRow.sForwarded
                . " | labels=" StrReplace(oRow.sLabels, "`n", ";") " | eml=" CEmlExport.fsBaseName(oRow) "`r`n"
        }
        for sNode, oNode in oIndex.oNodes
            sReport .= "node " sNode " ids=" fsJoinIds(oIndex.faIds(oNode, "subject", false)) "`r`n"
        if IsObject(oIndex.oNoLabel)
            sReport .= "nolabel ids=" fsJoinIds(oIndex.faIds(oIndex.oNoLabel, "date", true)) "`r`n"
        sReport .= "summary=[" CSummary.fsWrite(oIndex) "]`r`n"
        sSidecar := CChecksum.fsPath(psMbox, "SHA256")
        sReport .= "sidecar=[" CChecksum.fsWrite(sSidecar, "SHA256", [psMbox, sDb, CSummary.fsPath(psMbox)], (*) => 0) "]`r`n"
        sReport .= "blake3=[" CChecksum.fsWrite(CChecksum.fsPath(psMbox, "BLAKE3"), "BLAKE3", [psMbox], (*) => 0) "]`r`n"
        sEmlDir := psMbox "-eml"
        try DirCreate(CFiles.fsLongPath(sEmlDir))
        oExport := CEmlExport.foExport(oIndex, oIndex.faIds(oIndex.oRoot, "date", false), sEmlDir, (*) => 0)
        sReport .= "export done=" oExport.iDone " failed=" oExport.aFailed.Length "`r`n"
        for sLine in oExport.aFailed
            sReport .= "  " sLine "`r`n"
        oRoot := oIndex.oRoot
        sReport .= "dates=[" CFiles.fsSetTimes(sSidecar, CFormat.fiFileTime(oRoot.xMin), CFormat.fiFileTime(oRoot.xMax)) "]`r`n"
        oIndex.fClose()
        sReport .= "--- summary ---`r`n" FileRead(CFiles.fsLongPath(CSummary.fsPath(psMbox)), "UTF-8")
        CLang.sLang := "pt", CFormat.sNumbers := "eu"
        oIndex := CMboxIndex(psMbox, sDb)
        sReport .= "--- summary pt ---`r`n" CSummary.fsText(oIndex)
        oIndex.fClose()
        iExit := 0
    } catch as oErr {
        sReport .= "ERROR " oErr.Message " (" oErr.What " line " oErr.Line ")`r`n"
        iExit := 1
    }
    CFiles.fsWriteText(psReport, sReport, true)
    ExitApp(iExit)
}

; ===========================================================================
;  Indexing job (no window): MboxBrowser.ahk /indexpart file.mbox start stop part.db
; ===========================================================================
; Indexes the e-mails whose "From " line starts in [start, stop) into part.db; writes "bytes count" to
; part.db.progress now and then and "ok count" or "error <text>" to part.db.done at the end.
fIndexPart(psMbox, piStart, piStop, psPart) {
    if !CSqlite.flLoad() {
        CFiles.fsWriteText(psPart ".done", "error no SQLite", false)
        ExitApp(2)
    }
    fProgress(piDone, piTotal, piCount) {
        CFiles.fsWriteText(psPart ".progress", piDone " " piCount, false)
        return true
    }
    oResult := CMboxIndex.foBuild(psMbox, psPart, fProgress, piStart, piStop, true)
    CFiles.fsWriteText(psPart ".done", oResult.lOk ? "ok " oResult.iCount : "error " oResult.sError, false)
    ExitApp(oResult.lOk ? 0 : 1)
}

fsJoinIds(paIds) {
    sOut := ""
    for sId in paIds
        sOut .= (A_Index > 1 ? "," : "") sId
    return sOut
}

; ===========================================================================
;  Start (last line: every class above is initialized by now)
; ===========================================================================
; Command line: [file.mbox] opens it at once; /selftest file.mbox report.txt runs the self test;
; /opentest file.mbox report.txt [jobs] times the opening of an existing index (rebuilt first with jobs).
fStart() {
    CLang.sLang := CSettings.fsRead("Language", "en") = "pt" ? "pt" : "en"
    CFormat.sUnits := CSettings.fsRead("SizeUnits", "binary") = "si" ? "si" : "binary"
    CFormat.sNumbers := CSettings.fsRead("NumberFormat", "eu") = "us" ? "us" : "eu"
    if A_Args.Length >= 5 && A_Args[1] = "/indexpart" {
        fIndexPart(A_Args[2], Integer(A_Args[3]), Integer(A_Args[4]), A_Args[5])
        return
    }
    if A_Args.Length >= 3 && A_Args[1] = "/selftest" {
        CLang.sLang := "en", CFormat.sUnits := "binary", CFormat.sNumbers := "eu"
        fSelfTest(A_Args[2], A_Args[3], A_Args.Length >= 4 ? Integer(A_Args[4]) : 1)
        return
    }
    if A_Args.Length >= 3 && A_Args[1] = "/opentest" {
        CLang.sLang := "en", CFormat.sUnits := "binary", CFormat.sNumbers := "eu"
        fOpenTest(A_Args[2], A_Args[3], A_Args.Length >= 4 ? Integer(A_Args[4]) : 0)
        return
    }
    sArgFile := A_Args.Length ? CFiles.fsNormalizeFile(A_Args[1]) : ""
    sFile := sArgFile != "" ? sArgFile : CSettings.fsRead("LastFile", "")
    CMainWindow.fCreate(sFile)
    if sArgFile != ""
        CMainWindow.fOpenFile(sArgFile)
}

fStart()
