#Requires AutoHotkey v2.0
#SingleInstance Force
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon WeekFolderOrganizer.ico
; =============================================================================
;  WeekFolderOrganizer — turns date-named folders into week folders and groups
;  files and folders into week folders, straight from Explorer or the Desktop.
;
;  Version 1.0.13 — 2026-12-25
;    1.0.13: the tray icon is shown only for 1 minute after the start, from the
;            moment F1 is pressed in Explorer or on the Desktop until its last
;            window or message is closed, and for 30 seconds after that; the
;            rest of the time it is hidden. Starting the script again replaces
;            the running one and shows the icon for 1 minute. "Always show tray
;            icon" in the tray menu (off by default) turns the hiding off; it is
;            remembered in WeekFolderOrganizer.ini, next to the script.
;    1.0.12: "Start with Windows" in the tray menu: creates or deletes
;            a shortcut with a fixed name, WeekFolderOrganizer.lnk, in
;            the user's Startup folder. A shortcut to another version or
;            folder of this script is recognized; the item then shows
;            which one it starts and a click makes it start this one.
;    1.0.11: third option in the F1 window, "Custom folder name", after the
;            creation and modification dates: an edit box beside it, filled
;            with the current date and time (YYYYMMDD_HHMM, e.g.
;            20261214_1512; a plain name, no leading "_" as in week folders)
;            and free to change. Every item goes into that one folder, created
;            in the folder being viewed when it does not exist, through the
;            same long-path-safe move (Explorer's engine, or the direct move
;            for paths of 260 characters or more). Clicking or typing in the
;            box chooses the option.
;    1.0.10: always compiled on the AutoHotkey v2 Unicode 64-bit base:
;            ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;            own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;            default base can stay on a v1 base for v1 scripts; no need to
;            change it in the Ahk2Exe window before compiling this one.
;    1.0.9: with a mix of long and short paths, the long ones were not moved
;           after "Yes": the direct moves ran only when Explorer's part
;           reported nothing skipped or cancelled. The direct moves now run
;           first, always, and Explorer's part runs after them.
;    1.0.8: long paths. Explorer's move engine (IFileOperation) refuses paths
;           of 260 characters or more and stopped the whole move with
;           "(0x80070057) The parameter is incorrect". Before moving, every
;           item is checked: its path before and after the move and, for a
;           folder, the deepest path inside it. Items that fit still go
;           through Explorer; for the others the script asks, then moves
;           them directly (MoveFileExW on \\?\ paths): no Ctrl+Z for those,
;           folders that exist at the destination are merged, files that
;           exist there are not replaced and are listed at the end. Every
;           disk check, date read, folder creation and removal now uses
;           \\?\ paths (cFileApi), so long paths work everywhere.
;    1.0.7: own icon, WeekFolderOrganizer.ico (a folder with a calendar card whose week row is
;           highlighted): tray icon when the .ico is next to the script, embedded
;           by Ahk2Exe when compiling (;@Ahk2Exe-SetMainIcon). Drawn by
;           archive/make_icon.py.
;    1.0.6: names that start with a character such as the fullwidth "＜"
;           (U+FC00-U+FFFF) or end with one in U+F800-U+FBFF no longer stop
;           F1 with "PCRE execution error -10" (an AutoHotkey bug: its PCRE
;           checks the first and last character with the wrong mask). Such
;           names are tested without RegEx, and the new-name check no longer
;           uses RegEx at all.
;    1.0.5: fixed the date options: both could be checked at once (the colored
;           texts between them ended the radio group), and the list then
;           showed the weeks of the other date.
;    1.0.4: the date options show the date in ISO form (YYYY-MM-DD; oldest …
;           newest for several items) and the week with its year
;           (2025-w50), so dates a year apart no longer look close. A line
;           below tells which date is the more recent and by how much (years,
;           weeks, days); the more recent date is shown in royal blue, the
;           older one in old-blood red.
;    1.0.3: fixed the start: the "return" before the classes kept their static
;           variables (texts, month codes, COM ids) from being set, which
;           #Warn reported as "This line will never execute". The start call
;           is now the last line of the script.
;    1.0.2: functions and methods named f + return type + name (fsText,
;           foWeekOf, flMoveBatch; fName when nothing is returned), as in the
;           other scripts. No change in behaviour.
;    1.0.1: every variable and constant has a type prefix (sLang, sHotkeyName,
;           sIidShellItem, iSvsiSelect...) and nested functions an "f" prefix,
;           as in the other scripts. No change in behaviour.
;
;  Week folder name:
;    _YYYY-wWW_MM.DD~MM.DD   e.g. _2026-w47_NO.16~NO.22
;      YYYY  - ISO 8601 week-numbering year (see below).
;      WW    - ISO 8601 week number, two digits.
;      MM.DD - Monday and Sunday of the week; the month is a two-letter code:
;              JA FE MR AL MA JN JL AU SE OC NO DE.
;    ISO 8601 weeks start on Monday. Week 1 is the week that holds the first
;    Thursday of the year (the same as: the week that holds January 4, or the
;    first week with at least 4 of its days in the new year). So the days of
;    late December can belong to week 1 of the next year, and the days of
;    early January to week 52 or 53 of the year before; the folder takes the
;    year of the week, not of the day.
;
;  How it works:
;    * Runs in the background. Its tray icon is hidden while there is nothing to
;      do: it is shown for 1 minute after the script starts, while F1 is being
;      handled (its windows, messages and the move itself) and for 30 seconds
;      after that. To reach its menu at any other time, start the script again
;      (the "Start with Windows" shortcut will do) or press F1.
;      "Always show tray icon" in that menu keeps the icon there all the time.
;    * Press F1 (sHotkeyName below) while
;      the file list of an Explorer window, or the Desktop, has the focus.
;      Anywhere else F1 keeps its normal behaviour, including while a name is
;      being edited in Explorer. The selection is read through the Shell
;      (Shell.Application / the Desktop's shell view); the clipboard is never
;      used. With tabbed Explorer (Windows 11) the active tab is used.
;    * Part 1 — one selected folder whose whole name is a date:
;        optional leading "_", 4-digit year, month, day, separated by "-" or
;        "." or nothing, and nothing after the date. Examples: 2026-11-18,
;        _2026.11.18, 20261118, _20261118. The date must exist.
;      A small window shows the week folder name for that date, selected and
;      editable. On "Rename" the folder is moved to its own parent folder
;      under the new name through the Windows Shell (IFileOperation), exactly
;      as Explorer does it: when a folder with that name already exists there,
;      Explorer itself asks whether to merge them, and you answer.
;    * Part 2 — anything else (files, folders, several items):
;      The creation and modification dates of every selected item are read
;      and grouped by ISO week. A window shows both groupings (how many weeks,
;      how many items in each, and whether all items share the same day) and
;      preselects the date that groups better (fewer weeks; on a tie, the
;      larger group; on a tie, the modification date). You can switch.
;        - All items in one week: "Move" creates the week folder (when it does
;          not exist) in the folder being viewed and moves the items into it.
;        - Items in several weeks: the weeks are listed with their item counts
;          and you choose
;            Distribute: each item goes to the folder of its own week; or
;            Join: every item goes to the week selected in the list.
;      Folders that already have a week folder name are left out of the move.
;      Third option, "Custom folder name": every item goes into one folder
;      with the name typed beside it (filled with the current date and time,
;      YYYYMMDD_HHMM), created in the folder being viewed when needed.
;    * Every move or rename is one batched IFileOperation with Explorer's own
;      progress window, its own conflict questions (merge folders, replace
;      files) and an undo record, so Ctrl+Z in Explorer undoes it. Shell copy
;      hooks (e.g. Hardlink Shell Extension) run as they do for a move made
;      in Explorer. The script never answers Explorer's questions for you.
;      Week folders created by the script that stay empty (move cancelled) are
;      removed again.
;    * Long paths: Explorer cannot move an item whose path, or the path of
;      anything inside it, is 260 characters or more (before or after the
;      move). Such items are listed and, if you agree, moved directly by the
;      script (MoveFileExW with \\?\ paths, same volume): no progress window
;      and no Ctrl+Z for them; existing folders are merged, existing files
;      are kept and reported.
;
;  Settings (top of the script, no settings window; "Always show tray icon" is
;  in the tray menu and saved in WeekFolderOrganizer.ini, next to the script):
;    sLang       - interface language: "en" (English) or "pt" (Portuguese).
;    sHotkeyName - the key, in AutoHotkey syntax ("F1", "^F1"...).
;
;  Code layout (each class is self-contained, ready to move to a library):
;    cLang              - interface texts in English and Portuguese.
;    cWeekFormat        - dates, ISO weeks and week folder names.
;    cDateGrouping      - reads item dates and groups items by week.
;    cExplorerSelection - finds the Explorer tab / Desktop and its selection.
;    cFileApi           - disk calls on \\?\ paths (long paths) and direct moves.
;    cShellFileOp       - IFileOperation (Explorer's move engine) through COM.
;    cUi                - shared window helpers.
;    cRenameDialog      - the Part 1 window.
;    cMoveDialog        - the Part 2 window.
;    CStartup           - shortcut in the Startup folder.
;    CStartupMenu       - its item in the tray menu.
;    CTray              - shows the tray icon only when it is useful, and its
;                         "Always show tray icon" menu item.
;    cApp               - hotkey, tray icon and the flow of both parts.
; =============================================================================

; ---------------------------------------------------------------------------
;  Settings
; ---------------------------------------------------------------------------
sLang := "en"           ; interface language: "en" or "pt"
sHotkeyName := "F1"     ; key that starts the script in Explorer / on the Desktop

; The start call is at the end of the script: AutoHotkey v2 sets the static
; variables of each class when the startup code reaches the class, so every
; class must come before the start.

; ===========================================================================
;  cLang — interface texts
; ===========================================================================
class cLang {
    ; Every text: key => [English, Portuguese]. {1}, {2}... are placeholders.
    static mText := Map(
        "appTitle", ["Week Folder Organizer", "Organizador de pastas por semana"],
        "trayTip", ["Week Folder Organizer`nPress {1} in Explorer or on the Desktop",
            "Organizador de pastas por semana`nAperte {1} no Explorer ou na Área de Trabalho"],
        "trayAlways", ["&Always show tray icon", "&Manter ícone sempre visível"],
        "errSaveSetting", ["Could not save this choice; it is valid only until the script is closed:`n{1}`n`n{2}",
            "Não consegui salvar esta escolha; ela vale só até o script ser fechado:`n{1}`n`n{2}"],
        "noWindow", ["Could not read this Explorer window.", "Não consegui ler esta janela do Explorer."],
        "noSelection", ["Select one or more files or folders first.", "Selecione antes um ou mais arquivos ou pastas."],
        "noFileSystem", ["The selection has no files or folders on disk.", "A seleção não tem arquivos nem pastas do disco."],
        "noTargetDir", ["Could not find the folder where the week folder would be created (the items come from different folders).",
            "Não encontrei a pasta onde criar a pasta da semana (os itens vêm de pastas diferentes)."],
        "onlyWeekFolders", ["The selection only has week folders; there is nothing to group.",
            "A seleção só tem pastas de semana; não há nada para agrupar."],
        "errUnexpected", ["Unexpected error:`n{1}", "Erro inesperado:`n{1}"],
        "errCreateDir", ["Could not create the folder:`n{1}`n`n{2}", "Não consegui criar a pasta:`n{1}`n`n{2}"],
        "errFileInTheWay", ["A file (not a folder) already has this name:`n{1}", "Já existe um arquivo (não pasta) com este nome:`n{1}"],
        "errFileOp", ["Windows could not complete the operation:`n{1}", "O Windows não conseguiu concluir a operação:`n{1}"],
        "longIntro", ["{1} of {2} item(s) have a path too long for Explorer (260 characters or more, counting what is inside folders):`n{3}`nThe script can move them directly, without Explorer: no progress window and no Ctrl+Z for them. Folders that already exist at the destination are merged; files that already exist there are not replaced and are listed at the end.",
            "{1} de {2} item(s) têm caminho longo demais para o Explorer (260 caracteres ou mais, contando o que há dentro das pastas):`n{3}`nO script pode movê-los diretamente, sem o Explorer: sem janela de progresso e sem Ctrl+Z para eles. Pastas que já existem no destino são mescladas; arquivos que já existem lá não são substituídos e aparecem na lista no final."],
        "longChoiceSome", ["Yes: move them directly (the others go through Explorer as usual).`nNo: move only the others.`nCancel: move nothing.",
            "Sim: movê-los diretamente (os outros vão pelo Explorer, como sempre).`nNão: mover só os outros.`nCancelar: não mover nada."],
        "longChoiceAll", ["OK: move directly.`nCancel: move nothing.", "OK: mover diretamente.`nCancelar: não mover nada."],
        "moreItems", ["... and {1} more", "... e mais {1}"],
        "notMoved", ["These items were not moved:`n`n{1}", "Estes itens não foram movidos:`n`n{1}"],
        "badName", ["The name is empty or has a character that is not allowed (\ / : * ? `" < > |).",
            "O nome está vazio ou tem um caractere não permitido (\ / : * ? `" < > |)."],
        "renDateIs", ["The folder name is the date {1}.", "O nome da pasta é a data {1}."],
        "renWeekIs", ["ISO week {2} of {1}: Monday {3} to Sunday {4}.", "Semana ISO {2} de {1}: segunda {3} a domingo {4}."],
        "renNewName", ["New name:", "Novo nome:"],
        "renExists", ["A folder with this name already exists here. Explorer will ask whether to merge them.",
            "Já existe uma pasta com este nome aqui. O Explorer vai perguntar se quer mesclar."],
        "btnRename", ["&Rename", "&Renomear"],
        "btnMove", ["&Move", "&Mover"],
        "btnCancel", ["Cancel", "Cancelar"],
        "moveHeader", ["{1} item(s) selected. The week folders go in:`n{2}", "{1} item(s) selecionado(s). As pastas de semana ficam em:`n{2}"],
        "moveSkipped", ["{1} week folder(s) in the selection will stay where they are.",
            "{1} pasta(s) de semana na seleção vão ficar onde estão."],
        "dateGroup", ["Date to use", "Data a usar"],
        "kindC", ["Creation date", "Data de criação"],
        "kindM", ["Modification date", "Data de modificação"],
        "kindN", ["Custom folder name", "Pasta com nome livre"],
        "noteCustom", ["Every item goes into this folder.", "Todos os itens vão para esta pasta."],
        "customIsItem", ["The folder cannot go inside itself: one of the selected items is this folder:`n{1}",
            "A pasta não pode ir para dentro de si mesma: um dos itens selecionados é esta pasta:`n{1}"],
        "weeksMany", ["{1} weeks", "{1} semanas"],
        "recommended", ["recommended", "recomendada"],
        "kindCShort", ["Creation", "Criação"],
        "kindMShort", ["Modification", "Modificação"],
        "weekOf", ["week {1}", "semana {1}"],
        "diffNewer", ["{1} date is the more recent one, by {2}.", "A data de {1} é a mais recente, por {2}."],
        "diffNewerMany", ["{1} date is the more recent one, by {2} (newest item of each).",
            "A data de {1} é a mais recente, por {2} (item mais novo de cada)."],
        "diffSameDay", ["Both dates are on the same day.", "As duas datas são do mesmo dia."],
        "year1", ["1 year", "1 ano"], "yearN", ["{1} years", "{1} anos"],
        "week1", ["1 week", "1 semana"], "weekN", ["{1} weeks", "{1} semanas"],
        "day1", ["1 day", "1 dia"], "dayN", ["{1} days", "{1} dias"],
        "colFolder", ["Week folder", "Pasta da semana"],
        "colItems", ["Items", "Itens"],
        "colStatus", ["Folder", "Pasta"],
        "statusExists", ["exists", "já existe"],
        "statusNew", ["new", "nova"],
        "actDistribute", ["&Distribute: each item goes to the folder of its own week",
            "&Distribuir: cada item vai para a pasta da sua semana"],
        "actJoin", ["&Join: every item goes to the week selected in the list",
            "&Juntar: todos os itens vão para a semana selecionada na lista"],
        "noteOneWeek", ["All items are in the same week: they go into this folder.",
            "Todos os itens estão na mesma semana: vão para esta pasta."],
        "noteManyWeeks", ["The items fall in different weeks. Choose Distribute or Join.",
            "Os itens caem em semanas diferentes. Escolha Distribuir ou Juntar."],
        "pickWeek", ["Select in the list the week that receives every item.",
            "Selecione na lista a semana que recebe todos os itens."]
    )

    ; Returns the text of a key in the language of sLang, with the placeholders
    ; {1}, {2}... replaced by the parameters.
    ;   psKey    - key in mText.
    ;   paParams - values for the placeholders.
    static fsText(psKey, paParams*) {
        global sLang
        sText := cLang.mText[psKey][sLang = "pt" ? 2 : 1]
        for iIndex, xParam in paParams
            sText := StrReplace(sText, "{" iIndex "}", xParam)
        return sText
    }
}

; ===========================================================================
;  cWeekFormat — dates, ISO weeks and week folder names
; ===========================================================================
class cWeekFormat {
    ; Two-letter month codes used in the week folder names.
    static aMonthCodes := ["JA", "FE", "MR", "AL", "MA", "JN", "JL", "AU", "SE", "OC", "NO", "DE"]

    ; Parses a folder name that is only a date: optional "_", YYYY, MM, DD,
    ; separated by "-" or "." (the same one twice) or by nothing.
    ; Returns the date as YYYYMMDD, or "" when the name is not a valid date.
    ;   psName - the folder name (no path).
    static fsParseDateName(psName) {
        if !cWeekFormat.flRegExSafe(psName) || !RegExMatch(psName, "^_?(\d{4})([-.]?)(\d{2})\2(\d{2})$", &oMatch)
            return ""
        sDate := oMatch[1] oMatch[3] oMatch[4]
        return IsTime(sDate) ? sDate : ""
    }

    ; Tells whether a name already is a week folder name (_YYYY-wWW_...).
    ;   psName - the file or folder name (no path).
    static flIsWeekFolderName(psName) {
        sPrefix := SubStr(psName, 1, 10)
        return cWeekFormat.flRegExSafe(sPrefix) && RegExMatch(sPrefix, "^_\d{4}-w\d{2}_$") ? true : false
    }

    ; Tells whether RegExMatch accepts a text as subject. AutoHotkey's PCRE
    ; replaces UTF-16 validation with a quick check of the first and last
    ; character that uses the wrong mask, so it throws "execution error -10"
    ; on valid text that starts with U+DC00-U+DFFF or U+FC00-U+FFFF (e.g. the
    ; fullwidth "＜" U+FF1C) or ends with U+D800-U+DBFF or U+F800-U+FBFF.
    ; The names tested here can only match when they start and end with
    ; ASCII, so a refused name simply does not match.
    ;   psText - the subject.
    static flRegExSafe(psText) {
        iLength := StrLen(psText)
        return !iLength || ((NumGet(StrPtr(psText), 0, "UShort") & 0xDC00) != 0xDC00
            && (NumGet(StrPtr(psText), (iLength - 1) * 2, "UShort") & 0xDC00) != 0xD800)
    }

    ; Returns the ISO weekday of a date: 1 = Monday ... 7 = Sunday.
    ;   psDate - timestamp YYYYMMDD[HH24MISS].
    static fiIsoWeekday(psDate) => Mod(Integer(FormatTime(psDate, "WDay")) + 5, 7) + 1

    ; Returns the ISO week of a date as an object:
    ;   iYear (ISO week-numbering year), iWeek, sMonday, sSunday (YYYYMMDD),
    ;   sKey ("YYYY-wWW", sorts in date order) and sFolder (week folder name).
    ;   psDate - timestamp YYYYMMDD[HH24MISS].
    static foWeekOf(psDate) {
        sDay := SubStr(psDate, 1, 8)
        sMonday := SubStr(DateAdd(sDay, 1 - cWeekFormat.fiIsoWeekday(sDay), "Days"), 1, 8)
        sThursday := SubStr(DateAdd(sMonday, 3, "Days"), 1, 8)
        sSunday := SubStr(DateAdd(sMonday, 6, "Days"), 1, 8)
        ; The week belongs to the year of its Thursday; its number counts the
        ; Thursdays of that year up to this one.
        iYear := Integer(SubStr(sThursday, 1, 4))
        iWeek := (Integer(FormatTime(sThursday, "YDay")) - 1) // 7 + 1
        oWeek := {iYear: iYear, iWeek: iWeek, sMonday: sMonday, sSunday: sSunday}
        oWeek.sKey := Format("{:04}-w{:02}", iYear, iWeek)
        oWeek.sFolder := cWeekFormat.fsFolderName(iYear, iWeek, sMonday, sSunday)
        return oWeek
    }

    ; Builds the week folder name _YYYY-wWW_MM.DD~MM.DD.
    ;   piYear, piWeek     - ISO year and week.
    ;   psMonday, psSunday - first and last day of the week (YYYYMMDD).
    static fsFolderName(piYear, piWeek, psMonday, psSunday) {
        return Format("_{:04}-w{:02}_{}~{}", piYear, piWeek,
            cWeekFormat.fsShortDay(psMonday), cWeekFormat.fsShortDay(psSunday))
    }

    ; Returns a day as "MM.DD" with the month code, e.g. "NO.16".
    ;   psDate - YYYYMMDD.
    static fsShortDay(psDate) => cWeekFormat.aMonthCodes[Integer(SubStr(psDate, 5, 2))] "." SubStr(psDate, 7, 2)

    ; Returns a date as YYYY-MM-DD for display.
    ;   psDate - YYYYMMDD[HH24MISS].
    static fsDisplay(psDate) => SubStr(psDate, 1, 4) "-" SubStr(psDate, 5, 2) "-" SubStr(psDate, 7, 2)
}

; ===========================================================================
;  cDateGrouping — item dates grouped by week
; ===========================================================================
class cDateGrouping {
    ; Reads the creation and modification dates of an item.
    ; Returns {sPath, sName, mDate: Map("C", ts, "M", ts), mWeek: Map("C", week, "M", week)}.
    ;   psPath - full path of a file or folder.
    static foReadItem(psPath) {
        SplitPath(psPath, &sName)
        oItem := {sPath: psPath, sName: sName, mDate: Map(), mWeek: Map()}
        for sKind in ["C", "M"] {
            sDate := cFileApi.fsFileTime(psPath, sKind)
            oItem.mDate[sKind] := sDate
            oItem.mWeek[sKind] := cWeekFormat.foWeekOf(sDate)
        }
        return oItem
    }

    ; Groups items by the week of one of their dates.
    ; Returns {aWeeks: [{oWeek, aItems}, ...] in date order, sSameDay: YYYYMMDD
    ; when every item has that same day, otherwise "", sOldest / sNewest: the
    ; oldest and newest timestamps}.
    ;   paItems - items from foReadItem.
    ;   psKind  - "C" (creation) or "M" (modification).
    static foGroup(paItems, psKind) {
        mByKey := Map()   ; a Map enumerates string keys in order: YYYY-wWW sorts by date
        sSameDay := "", sOldest := "", sNewest := ""
        for iIndex, oItem in paItems {
            oWeek := oItem.mWeek[psKind]
            sDate := oItem.mDate[psKind]
            if (iIndex = 1 || sDate < sOldest)
                sOldest := sDate
            if (iIndex = 1 || sDate > sNewest)
                sNewest := sDate
            if !mByKey.Has(oWeek.sKey)
                mByKey[oWeek.sKey] := {oWeek: oWeek, aItems: []}
            mByKey[oWeek.sKey].aItems.Push(oItem)
            sDay := SubStr(oItem.mDate[psKind], 1, 8)
            if (iIndex = 1)
                sSameDay := sDay
            else if (sDay != sSameDay)
                sSameDay := ""
        }
        aWeeks := []
        for sKey, oGroup in mByKey
            aWeeks.Push(oGroup)
        return {aWeeks: aWeeks, sSameDay: (paItems.Length > 1 ? sSameDay : ""), sOldest: sOldest, sNewest: sNewest}
    }

    ; Returns the size of the largest week group.
    ;   poGrouping - result of foGroup.
    static fiLargestGroup(poGrouping) {
        iMax := 0
        for oGroup in poGrouping.aWeeks
            iMax := Max(iMax, oGroup.aItems.Length)
        return iMax
    }

    ; Returns the distance between two days as "1 year, 49 weeks, 1 day"
    ; (zero parts left out; "" when it is the same day).
    ;   psOlder, psNewer - timestamps, psOlder <= psNewer.
    static fsDifference(psOlder, psNewer) {
        sFrom := SubStr(psOlder, 1, 8), sTo := SubStr(psNewer, 1, 8)
        ; Whole years first (29 Feb counts as 28 Feb in a common year).
        iYears := 0
        loop {
            sNext := cDateGrouping.fsAddYears(sFrom, iYears + 1)
            if (sNext > sTo)
                break
            iYears += 1
        }
        iDays := DateDiff(sTo, cDateGrouping.fsAddYears(sFrom, iYears), "Days")
        aParts := []
        if iYears
            aParts.Push(iYears = 1 ? cLang.fsText("year1") : cLang.fsText("yearN", iYears))
        if (iDays // 7)
            aParts.Push(iDays // 7 = 1 ? cLang.fsText("week1") : cLang.fsText("weekN", iDays // 7))
        if Mod(iDays, 7)
            aParts.Push(Mod(iDays, 7) = 1 ? cLang.fsText("day1") : cLang.fsText("dayN", Mod(iDays, 7)))
        sText := ""
        for iIndex, sPart in aParts
            sText .= (iIndex > 1 ? ", " : "") sPart
        return sText
    }

    ; Returns a day plus some years (YYYYMMDD); 29 Feb becomes 28 Feb when the
    ; target year is not a leap year.
    ;   psDay    - YYYYMMDD.
    ;   piYears  - years to add.
    static fsAddYears(psDay, piYears) {
        sDay := Format("{:04}", Integer(SubStr(psDay, 1, 4)) + piYears) SubStr(psDay, 5, 4)
        return IsTime(sDay) ? sDay : SubStr(sDay, 1, 6) "28"
    }

    ; Chooses the date that groups better: fewer weeks, then the larger group,
    ; then a common day; on a full tie, the modification date.
    ; Returns "C" or "M".
    ;   poCreated, poModified - results of foGroup for each date.
    static fsRecommend(poCreated, poModified) {
        iC := poCreated.aWeeks.Length, iM := poModified.aWeeks.Length
        if (iC != iM)
            return iC < iM ? "C" : "M"
        iC := cDateGrouping.fiLargestGroup(poCreated), iM := cDateGrouping.fiLargestGroup(poModified)
        if (iC != iM)
            return iC > iM ? "C" : "M"
        if ((poCreated.sSameDay != "") != (poModified.sSameDay != ""))
            return poCreated.sSameDay != "" ? "C" : "M"
        return "M"
    }
}

; ===========================================================================
;  cExplorerSelection — the Explorer tab or Desktop and its selection
; ===========================================================================
class cExplorerSelection {
    ; Reads the view of an Explorer window or of the Desktop.
    ; Returns {hWnd, oDoc (the shell view's Document), sFolder (path of the
    ; folder being viewed, "" when it is not a disk folder), aPaths (paths of
    ; the selected items)}, or "" when the window cannot be read.
    ;   phWnd - the Explorer (CabinetWClass) or Desktop (Progman/WorkerW) window.
    static foGet(phWnd) {
        sClass := WinGetClass(phWnd)
        oWindow := (sClass = "CabinetWClass") ? cExplorerSelection.foFindExplorerTab(phWnd) : cExplorerSelection.foFindDesktop()
        if !IsObject(oWindow)
            return ""
        oDoc := oWindow.Document
        sFolder := ""
        try sFolder := oDoc.Folder.Self.Path
        if !cFileApi.flIsDir(sFolder)
            sFolder := ""
        aPaths := []
        for oItem in oDoc.SelectedItems()
            aPaths.Push(oItem.Path)
        return {hWnd: phWnd, oDoc: oDoc, sFolder: sFolder, aPaths: aPaths}
    }

    ; Returns the Shell window object of the active tab of an Explorer window,
    ; or "" when not found.
    ;   phWnd - the CabinetWClass window.
    static foFindExplorerTab(phWnd) {
        static sIidShellBrowser := "{000214E2-0000-0000-C000-000000000046}"
        hActiveTab := 0
        try hActiveTab := ControlGetHwnd("ShellTabWindowClass1", phWnd)
        for oWindow in ComObject("Shell.Application").Windows {
            try {
                if (oWindow.HWND != phWnd)
                    continue
                if hActiveTab {
                    ; Several tabs share the window: compare the tab of this view.
                    oBrowser := ComObjQuery(oWindow, sIidShellBrowser, sIidShellBrowser)
                    ComCall(3, oBrowser, "ptr*", &hTab := 0)   ; IOleWindow::GetWindow
                    if (hTab != hActiveTab)
                        continue
                }
                return oWindow
            }
        }
        return ""
    }

    ; Returns the Shell window object of the Desktop, or "" when not found.
    static foFindDesktop() {
        static iSwcDesktop := 8, iSwfoNeedDispatch := 1
        oHwnd := Buffer(4, 0)
        try return ComObject("Shell.Application").Windows.FindWindowSW(0, 0, iSwcDesktop, ComValue(0x4003, oHwnd.Ptr), iSwfoNeedDispatch)
        return ""
    }

    ; Selects an item of the view by name (and only it), when it is there.
    ;   poDoc  - the shell view's Document.
    ;   psName - the item name.
    static fSelectByName(poDoc, psName) {
        static iSvsiSelect := 0x1, iSvsiDeselectOthers := 0x4, iSvsiEnsureVisible := 0x8, iSvsiFocused := 0x10
        try {
            oItem := poDoc.Folder.ParseName(psName)
            if IsObject(oItem)
                poDoc.SelectItem(oItem, iSvsiSelect | iSvsiDeselectOthers | iSvsiEnsureVisible | iSvsiFocused)
        }
    }
}

; ===========================================================================
;  cFileApi — disk calls on \\?\ paths (long paths) and direct moves
; ===========================================================================
class cFileApi {
    ; Longest path the Shell (IFileOperation, Explorer) handles: MAX_PATH (260)
    ; minus the ending null for a file, and 12 less for a folder (room for an
    ; 8.3 name, as CreateDirectory requires).
    static iShellMaxFile := 259
    static iShellMaxDir := 247
    static iAttrDirectory := 0x10
    static iAttrReparsePoint := 0x400
    static iErrFileExists := 80
    static iErrAlreadyExists := 183

    ; Returns a path with the \\?\ prefix (\\?\UNC\ for network paths), which
    ; lifts the 260-character limit of the Windows file functions.
    ;   psPath - full path, with or without the prefix.
    static fsLongPath(psPath) {
        if (SubStr(psPath, 1, 4) = "\\?\")
            return psPath
        if (SubStr(psPath, 1, 2) = "\\")
            return "\\?\UNC\" SubStr(psPath, 3)
        return "\\?\" psPath
    }

    ; Returns a path without the \\?\ prefix (the form the Shell understands).
    ;   psPath - full path, with or without the prefix.
    static fsPlainPath(psPath) {
        if (SubStr(psPath, 1, 8) = "\\?\UNC\")
            return "\\" SubStr(psPath, 9)
        if (SubStr(psPath, 1, 4) = "\\?\")
            return SubStr(psPath, 5)
        return psPath
    }

    ; Returns the attributes of a file or folder, or -1 when it does not exist.
    ;   psPath - full path.
    static fiAttributes(psPath) {
        if (psPath = "")
            return -1
        iAttr := DllCall("GetFileAttributesW", "wstr", cFileApi.fsLongPath(psPath), "uint")
        return (iAttr = 0xFFFFFFFF) ? -1 : iAttr
    }

    ; Tells whether a file or folder exists.
    ;   psPath - full path.
    static flExists(psPath) => cFileApi.fiAttributes(psPath) != -1

    ; Tells whether a folder exists.
    ;   psPath - full path.
    static flIsDir(psPath) {
        iAttr := cFileApi.fiAttributes(psPath)
        return (iAttr != -1 && (iAttr & cFileApi.iAttrDirectory)) ? true : false
    }

    ; Returns the creation ("C") or modification ("M") time of a file or
    ; folder as a local YYYYMMDDHH24MISS timestamp, like FileGetTime.
    ;   psPath - full path.
    ;   psKind - "C" or "M".
    static fsFileTime(psPath, psKind) {
        oData := Buffer(36, 0)   ; WIN32_FILE_ATTRIBUTE_DATA
        if !DllCall("GetFileAttributesExW", "wstr", cFileApi.fsLongPath(psPath), "int", 0, "ptr", oData)
            throw OSError(A_LastError, , psPath)
        iOffset := (psKind = "C") ? 4 : 20   ; ftCreationTime / ftLastWriteTime
        oLocal := Buffer(8, 0), oSys := Buffer(16, 0)
        DllCall("FileTimeToLocalFileTime", "ptr", oData.Ptr + iOffset, "ptr", oLocal)
        DllCall("FileTimeToSystemTime", "ptr", oLocal, "ptr", oSys)
        return Format("{:04}{:02}{:02}{:02}{:02}{:02}", NumGet(oSys, 0, "ushort"), NumGet(oSys, 2, "ushort"),
            NumGet(oSys, 6, "ushort"), NumGet(oSys, 8, "ushort"), NumGet(oSys, 10, "ushort"), NumGet(oSys, 12, "ushort"))
    }

    ; Creates one folder (its parent must exist). Throws OSError on failure.
    ;   psPath - full path.
    static fCreateDir(psPath) {
        if !DllCall("CreateDirectoryW", "wstr", cFileApi.fsLongPath(psPath), "ptr", 0)
            throw OSError(A_LastError, , psPath)
    }

    ; Removes a folder when it is empty. Returns true when it was removed.
    ;   psPath - full path.
    static flRemoveEmptyDir(psPath) => DllCall("RemoveDirectoryW", "wstr", cFileApi.fsLongPath(psPath)) ? true : false

    ; Lists one folder. Returns [{sName, iAttr}, ...] ("." and ".." left out).
    ;   psDir - full path.
    static faListDir(psDir) {
        aEntries := []
        oData := Buffer(592, 0)   ; WIN32_FIND_DATAW
        ; FindExInfoBasic (1), FindExSearchNameMatch (0), FIND_FIRST_EX_LARGE_FETCH (2)
        hFind := DllCall("FindFirstFileExW", "wstr", cFileApi.fsLongPath(RTrim(psDir, "\")) "\*", "int", 1,
            "ptr", oData, "int", 0, "ptr", 0, "uint", 2, "ptr")
        if (hFind = -1)
            return aEntries
        loop {
            sName := StrGet(oData.Ptr + 44, 260, "UTF-16")
            if (sName != "." && sName != "..")
                aEntries.Push({sName: sName, iAttr: NumGet(oData, 0, "uint")})
        } until !DllCall("FindNextFileW", "ptr", hFind, "ptr", oData)
        DllCall("FindClose", "ptr", hFind)
        return aEntries
    }

    ; Measures how far below a folder its deepest file and folder paths go.
    ; Returns {iFile, iDir}: characters added to psDir (with the "\"), 0 when
    ; there is none. Stops early once iFile > piStopFile or iDir > piStopDir
    ; (the answer is then already "too long"). Links are not followed.
    ;   psDir                  - full path of the folder.
    ;   piStopFile, piStopDir  - early stop limits.
    static foDeepest(psDir, piStopFile, piStopDir) {
        oResult := {iFile: 0, iDir: 0}
        aStack := [""]
        while aStack.Length {
            sRel := aStack.Pop()
            for oEntry in cFileApi.faListDir(psDir sRel) {
                sChild := sRel "\" oEntry.sName
                iLen := StrLen(sChild)
                if (oEntry.iAttr & cFileApi.iAttrDirectory) {
                    oResult.iDir := Max(oResult.iDir, iLen)
                    if !(oEntry.iAttr & cFileApi.iAttrReparsePoint)
                        aStack.Push(sChild)
                } else
                    oResult.iFile := Max(oResult.iFile, iLen)
                if (oResult.iFile > piStopFile || oResult.iDir > piStopDir)
                    return oResult
            }
        }
        return oResult
    }

    ; Tells whether Explorer's move engine can move an item: the item before
    ; and after the move, and everything inside a folder, must stay below
    ; MAX_PATH.
    ;   poMove - {sSource, sDestDir, sNewName} ("" = keep the name).
    static flFitsShell(poMove) {
        sDest := cFileApi.fsMoveTarget(poMove)
        iAttr := cFileApi.fiAttributes(poMove.sSource)
        lDir := (iAttr != -1 && (iAttr & cFileApi.iAttrDirectory)) ? true : false
        iBase := Max(StrLen(poMove.sSource), StrLen(sDest))
        if (StrLen(poMove.sDestDir) > cFileApi.iShellMaxDir)
            return false
        if (iBase > (lDir ? cFileApi.iShellMaxDir : cFileApi.iShellMaxFile))
            return false
        if (lDir && !(iAttr & cFileApi.iAttrReparsePoint)) {
            oDeep := cFileApi.foDeepest(poMove.sSource, cFileApi.iShellMaxFile - iBase, cFileApi.iShellMaxDir - iBase)
            if (iBase + oDeep.iFile > cFileApi.iShellMaxFile || iBase + oDeep.iDir > cFileApi.iShellMaxDir)
                return false
        }
        return true
    }

    ; Returns the full path an item will have after a move.
    ;   poMove - {sSource, sDestDir, sNewName}.
    static fsMoveTarget(poMove) {
        SplitPath(poMove.sSource, &sName)
        return poMove.sDestDir "\" (poMove.sNewName != "" ? poMove.sNewName : sName)
    }

    ; Moves items directly (MoveFileExW on \\?\ paths), without the Shell:
    ; for paths too long for Explorer. A folder that already exists at the
    ; destination is merged; a file that exists there is not replaced.
    ; Returns the lines describing what could not be moved.
    ;   paMoves - array of {sSource, sDestDir, sNewName}.
    static faMoveDirect(paMoves) {
        aProblems := []
        for oMove in paMoves
            cFileApi.fMoveMerge(oMove.sSource, cFileApi.fsMoveTarget(oMove), aProblems)
        return aProblems
    }

    ; Moves one file or folder; merges into an existing folder.
    ;   psSource, psDest - full paths.
    ;   paProblems       - receives a line for each item not moved.
    static fMoveMerge(psSource, psDest, paProblems) {
        if DllCall("MoveFileExW", "wstr", cFileApi.fsLongPath(psSource), "wstr", cFileApi.fsLongPath(psDest), "uint", 0)
            return
        iErr := A_LastError
        iSrcAttr := cFileApi.fiAttributes(psSource), iDestAttr := cFileApi.fiAttributes(psDest)
        lBothRealDirs := iSrcAttr != -1 && iDestAttr != -1
            && (iSrcAttr & cFileApi.iAttrDirectory) && (iDestAttr & cFileApi.iAttrDirectory)
            && !(iSrcAttr & cFileApi.iAttrReparsePoint) && !(iDestAttr & cFileApi.iAttrReparsePoint)
        if ((iErr = cFileApi.iErrAlreadyExists || iErr = cFileApi.iErrFileExists) && lBothRealDirs) {
            for oEntry in cFileApi.faListDir(psSource)
                cFileApi.fMoveMerge(psSource "\" oEntry.sName, psDest "\" oEntry.sName, paProblems)
            cFileApi.flRemoveEmptyDir(psSource)   ; stays when something was not moved
            return
        }
        paProblems.Push(psSource "`n    -> " psDest "`n    " OSError(iErr).Message)
    }
}

; ===========================================================================
;  cShellFileOp — IFileOperation, the engine Explorer uses to move files
; ===========================================================================
class cShellFileOp {
    static sClsidFileOperation := "{3AD05575-8857-4850-9277-11B85BDB8E09}"
    static sIidFileOperation := "{947AAB5F-0A5C-4C13-B4D6-4BF7836FC9F8}"
    static sIidShellItem := "{43826D1E-E718-42EE-BC55-A1E261C37BFE}"
    ; FOF_ALLOWUNDO | FOF_NOCONFIRMMKDIR | FOFX_SHOWELEVATIONPROMPT | FOFX_ADDUNDORECORD:
    ; the same behaviour as a move made in Explorer, undoable with Ctrl+Z there.
    static iFlags := 0x40 | 0x200 | 0x40000 | 0x20000000

    ; Moves items in ONE operation (one progress window, one undo step).
    ; Conflicts (merge folders, replace files) are asked by Explorer's own dialogs.
    ; Returns true when everything was done, false when the user cancelled or
    ; skipped something. Throws when Windows reports an error.
    ;   paMoves - array of {sSource, sDestDir, sNewName} ("" = keep the name).
    ;   phOwner - window that owns the progress and question dialogs.
    static flMoveBatch(paMoves, phOwner := 0) {
        oOp := ComObject(cShellFileOp.sClsidFileOperation, cShellFileOp.sIidFileOperation)
        ComCall(5, oOp, "uint", cShellFileOp.iFlags)          ; SetOperationFlags
        if phOwner
            ComCall(9, oOp, "ptr", phOwner)                   ; SetOwnerWindow
        for oMove in paMoves {
            oSource := cShellFileOp.foItemFromPath(oMove.sSource)
            oDest := cShellFileOp.foItemFromPath(oMove.sDestDir)
            if (oMove.sNewName = "")
                ComCall(14, oOp, "ptr", oSource, "ptr", oDest, "ptr", 0, "ptr", 0)               ; MoveItem
            else
                ComCall(14, oOp, "ptr", oSource, "ptr", oDest, "wstr", oMove.sNewName, "ptr", 0) ; MoveItem
        }
        try
            ComCall(21, oOp)                                  ; PerformOperations
        catch OSError as oErr {
            ; Cancelling in the progress window is reported as an error: tell it apart.
            if cShellFileOp.flAnyAborted(oOp)
                return false
            throw oErr
        }
        return !cShellFileOp.flAnyAborted(oOp)
    }

    ; Tells whether the user cancelled or skipped any part of an operation.
    ;   poOp - the IFileOperation after PerformOperations.
    static flAnyAborted(poOp) {
        try {
            ComCall(22, poOp, "int*", &lAborted := 0)         ; GetAnyOperationsAborted
            return lAborted ? true : false
        }
        return false
    }

    ; Returns an IShellItem (wrapped, released automatically) for a path.
    ;   psPath - full path of a file or folder.
    static foItemFromPath(psPath) {
        static oIid := cShellFileOp.foGuidBuffer(cShellFileOp.sIidShellItem)
        try
            DllCall("shell32\SHCreateItemFromParsingName", "wstr", cFileApi.fsPlainPath(psPath), "ptr", 0, "ptr", oIid, "ptr*", &pItem := 0, "hresult")
        catch OSError as oErr
            throw Error(oErr.Message "`n" psPath)
        return ComValue(13, pItem)
    }

    ; Tells whether the Shell accepts the source and destination of a move.
    ;   poMove - {sSource, sDestDir, sNewName}.
    static flAcceptsMove(poMove) {
        try {
            cShellFileOp.foItemFromPath(poMove.sSource)
            cShellFileOp.foItemFromPath(poMove.sDestDir)
            return true
        }
        return false
    }

    ; Returns a 16-byte buffer holding a GUID.
    ;   psGuid - "{xxxxxxxx-...}".
    static foGuidBuffer(psGuid) {
        oGuid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "wstr", psGuid, "ptr", oGuid, "hresult")
        return oGuid
    }
}

; ===========================================================================
;  cUi — shared window helpers
; ===========================================================================
class cUi {
    ; Shows a message box above everything.
    ;   psText - the message.
    ;   piIcon - 0x10 error, 0x30 warning, 0x40 information.
    static fMessage(psText, piIcon := 0x40) {
        MsgBox(psText, cLang.fsText("appTitle"), piIcon | 0x40000)
    }

    ; Creates a dialog window with the script's look.
    static foNewDialog() {
        oGui := Gui("+AlwaysOnTop -MinimizeBox -MaximizeBox", cLang.fsText("appTitle"))
        oGui.SetFont("s9", "Segoe UI")
        oGui.MarginX := 14, oGui.MarginY := 12
        return oGui
    }

    ; Shows a dialog centred over the Explorer window (or, for the Desktop, on
    ; the monitor under the mouse) and waits until it is closed.
    ;   poGui        - the dialog.
    ;   phOwner      - the Explorer or Desktop window.
    ;   pfAfterShow - optional function called once the dialog is visible.
    static fShowModal(poGui, phOwner, pfAfterShow := "") {
        poGui.Show("Hide AutoSize")
        poGui.GetPos(, , &iW, &iH)
        iCx := A_ScreenWidth // 2, iCy := A_ScreenHeight // 2
        try {
            sClass := WinGetClass(phOwner)
            if (sClass = "CabinetWClass") {
                WinGetPos(&iX, &iY, &iOw, &iOh, phOwner)
                iCx := iX + iOw // 2, iCy := iY + iOh // 2
            } else {
                CoordMode("Mouse", "Screen")
                MouseGetPos(&iCx, &iCy)
            }
        }
        ; Keep the dialog inside the work area of the monitor of that point.
        iLeft := 0, iTop := 0, iRight := A_ScreenWidth, iBottom := A_ScreenHeight
        loop MonitorGetCount() {
            MonitorGetWorkArea(A_Index, &iL, &iT, &iR, &iB)
            if (iCx >= iL && iCx < iR && iCy >= iT && iCy < iB) {
                iLeft := iL, iTop := iT, iRight := iR, iBottom := iB
                break
            }
        }
        iX := Max(iLeft, Min(iCx - iW // 2, iRight - iW))
        iY := Max(iTop, Min(iCy - iH // 2, iBottom - iH))
        hGui := poGui.Hwnd
        poGui.Show("x" iX " y" iY)
        if pfAfterShow
            pfAfterShow()
        WinWaitClose(hGui)
    }

    ; Tells whether a text can be a file or folder name.
    ;   psName - the name.
    static flIsValidName(psName) {
        if (psName = "" || psName = "." || psName = "..")
            return false
        for sCharacter in StrSplit('\/:*?"<>|')   ; no RegEx: see cWeekFormat.flRegExSafe
            if InStr(psName, sCharacter)
                return false
        return true
    }
}

; ===========================================================================
;  cRenameDialog — Part 1: rename a date folder to its week
; ===========================================================================
class cRenameDialog {
    ; Asks for the new name of a date folder.
    ; Returns the confirmed name, or "" when cancelled.
    ;   phOwner  - the Explorer or Desktop window.
    ;   psParent - folder that holds the date folder.
    ;   psDate   - the date in the name (YYYYMMDD).
    ;   poWeek   - its week (cWeekFormat.foWeekOf).
    static fsAsk(phOwner, psParent, psDate, poWeek) {
        sResult := ""
        oGui := cUi.foNewDialog()
        oGui.AddText("w440", cLang.fsText("renDateIs", cWeekFormat.fsDisplay(psDate)))
        oGui.AddText("w440 y+4", cLang.fsText("renWeekIs", poWeek.iYear, poWeek.iWeek,
            cWeekFormat.fsDisplay(poWeek.sMonday), cWeekFormat.fsDisplay(poWeek.sSunday)))
        oGui.AddText("w440 y+12", cLang.fsText("renNewName"))
        edName := oGui.AddEdit("w440 y+4 r1", poWeek.sFolder)
        txtExists := oGui.AddText("w440 y+6 h30 cMaroon", "")
        btnOk := oGui.AddButton("xm+258 y+8 w88 Default", cLang.fsText("btnRename"))
        btnCancel := oGui.AddButton("x+6 yp w88", cLang.fsText("btnCancel"))

        ; Shows the merge note while the typed name already exists.
        fUpdateNote(*) {
            sName := Trim(edName.Value)
            txtExists.Value := (sName != "" && cFileApi.flIsDir(psParent "\" sName)) ? cLang.fsText("renExists") : ""
        }
        ; Accepts the name when it is valid.
        fConfirm(*) {
            sName := Trim(edName.Value)
            if !cUi.flIsValidName(sName) {
                cUi.fMessage(cLang.fsText("badName"), 0x30)
                return
            }
            sResult := sName
            oGui.Destroy()
        }
        edName.OnEvent("Change", fUpdateNote)
        btnOk.OnEvent("Click", fConfirm)
        btnCancel.OnEvent("Click", (*) => oGui.Destroy())
        oGui.OnEvent("Escape", (*) => oGui.Destroy())
        oGui.OnEvent("Close", (*) => oGui.Destroy())
        fUpdateNote()
        ; Once shown: focus the name with all of it selected (EM_SETSEL).
        cUi.fShowModal(oGui, phOwner, (*) => (edName.Focus(), SendMessage(0xB1, 0, -1, edName)))
        return sResult
    }
}

; ===========================================================================
;  cMoveDialog — Part 2: choose the date and how to group the items
; ===========================================================================
class cMoveDialog {
    ; Shows both groupings and asks what to do.
    ; Returns {oGrouping (the chosen one), sAction ("distribute" | "join" |
    ; "custom"), oJoinWeek (the week for "join"), sCustomName (the folder for
    ; "custom")}, or "" when cancelled.
    ;   phOwner   - the Explorer or Desktop window.
    ;   psTarget  - folder where the week folders go.
    ;   paItems   - items from cDateGrouping.foReadItem.
    ;   piSkipped - number of week folders left out of the selection.
    static foAsk(phOwner, psTarget, paItems, piSkipped) {
        mGroupings := Map("C", cDateGrouping.foGroup(paItems, "C"), "M", cDateGrouping.foGroup(paItems, "M"))
        sRecommended := cDateGrouping.fsRecommend(mGroupings["C"], mGroupings["M"])
        oResult := ""
        sShownKind := ""
        lShown := false   ; the name box's focus counts only once the window is up

        oGui := cUi.foNewDialog()
        oGui.AddText("w560", cLang.fsText("moveHeader", paItems.Length, psTarget))
        if piSkipped
            oGui.AddText("w560 y+4 cGray", cLang.fsText("moveSkipped", piSkipped))
        ; The newer date in royal blue, the older one in old-blood red.
        oC := mGroupings["C"], oM := mGroupings["M"]
        sColorC := "Black", sColorM := "Black"
        if (oC.sNewest != oM.sNewest) {
            lCNewer := oC.sNewest > oM.sNewest
            sColorC := lCNewer ? "4169E1" : "8A0303"
            sColorM := lCNewer ? "8A0303" : "4169E1"
        }
        grpDate := oGui.AddGroupBox("w560 h112 y+10 Section", cLang.fsText("dateGroup"))
        ; The three radios are added one after the other: any other control
        ; between them would end the radio group and two could be checked at
        ; once. Each colored text (up to two lines) and the name box are placed
        ; beside their radio after.
        rbC := oGui.AddRadio("xs+12 ys+22 w130 Group", cLang.fsText("kindC"))
        rbM := oGui.AddRadio("xs+12 ys+58 w130", cLang.fsText("kindM"))
        rbN := oGui.AddRadio("xs+12 ys+94 w130", cLang.fsText("kindN"))
        rbC.GetPos(&iRadioX, &iRadioCY, &iRadioW)
        rbM.GetPos(, &iRadioMY)
        rbN.GetPos(, &iRadioNY, , &iRadioNH)
        oGui.SetFont("c" sColorC)
        oGui.AddText("x" (iRadioX + iRadioW + 4) " y" (iRadioCY + 2) " w402 h32", cMoveDialog.fsKindLabel(oC, "C" = sRecommended))
        oGui.SetFont("c" sColorM)
        oGui.AddText("x" (iRadioX + iRadioW + 4) " y" (iRadioMY + 2) " w402 h32", cMoveDialog.fsKindLabel(oM, "M" = sRecommended))
        oGui.SetFont("cDefault")
        ; Custom name: current date and time, short (YYYYMMDD_HHMM).
        edCustom := oGui.AddEdit("x" (iRadioX + iRadioW + 4) " y" (iRadioNY - 3) " w260 r1", FormatTime(, "yyyyMMdd_HHmm"))
        edCustom.GetPos(, &iEditY, , &iEditH)
        txtDiff := oGui.AddText("x" iRadioX " y" (Max(iRadioNY + iRadioNH, iEditY + iEditH) + 8) " w536 cGray", cMoveDialog.fsDiffLine(oC, oM, paItems.Length))
        ; The texts may take two lines: fit the group box around them.
        txtDiff.GetPos(, &iDiffY, , &iDiffH)
        grpDate.GetPos(, &iGrpY)
        grpDate.Move(, , , iDiffY + iDiffH + 10 - iGrpY)
        lvWeeks := oGui.AddListView("xs y" (iDiffY + iDiffH + 22) " w560 r8 -Multi NoSortHdr",
            [cLang.fsText("colFolder"), cLang.fsText("colItems"), cLang.fsText("colStatus")])
        rbDistribute := oGui.AddRadio("xs y+10 w560 Group Checked", cLang.fsText("actDistribute"))
        rbJoin := oGui.AddRadio("xs y+6 w560", cLang.fsText("actJoin"))
        txtNote := oGui.AddText("xs y+8 w560 h18 cNavy", "")
        btnOk := oGui.AddButton("xs+378 y+8 w88 Default", cLang.fsText("btnMove"))
        btnCancel := oGui.AddButton("x+6 yp w88", cLang.fsText("btnCancel"))

        ; Fills the week list for the chosen date (or the custom folder).
        fRefresh(*) {
            sKind := rbC.Value ? "C" : rbM.Value ? "M" : "N"
            if (sKind = "N") {
                fShowCustom()
                return
            }
            if (sKind = sShownKind)
                return
            sShownKind := sKind
            oGrouping := mGroupings[sKind]
            lvWeeks.Opt("-Redraw")
            lvWeeks.Delete()
            iBestRow := 1, iBestCount := 0
            for iRow, oGroup in oGrouping.aWeeks {
                sStatus := cFileApi.flIsDir(psTarget "\" oGroup.oWeek.sFolder) ? cLang.fsText("statusExists") : cLang.fsText("statusNew")
                lvWeeks.Add(, oGroup.oWeek.sFolder, oGroup.aItems.Length, sStatus)
                if (oGroup.aItems.Length > iBestCount)
                    iBestRow := iRow, iBestCount := oGroup.aItems.Length
            }
            lvWeeks.Modify(iBestRow, "Select Focus Vis")
            lvWeeks.ModifyCol(1, 330), lvWeeks.ModifyCol(2, "70 Integer"), lvWeeks.ModifyCol(3, 130)
            lvWeeks.Opt("+Redraw")
            lMany := oGrouping.aWeeks.Length > 1
            rbDistribute.Enabled := lMany
            rbJoin.Enabled := lMany
            txtNote.Value := lMany ? cLang.fsText("noteManyWeeks") : cLang.fsText("noteOneWeek")
        }
        ; Shows the custom folder as the only row of the list.
        fShowCustom(*) {
            sShownKind := "N"
            sName := Trim(edCustom.Value)
            lvWeeks.Opt("-Redraw")
            lvWeeks.Delete()
            if (sName != "") {
                sStatus := cFileApi.flIsDir(psTarget "\" sName) ? cLang.fsText("statusExists") : cLang.fsText("statusNew")
                lvWeeks.Add("Select Focus", sName, paItems.Length, sStatus)
            }
            lvWeeks.ModifyCol(1, 330), lvWeeks.ModifyCol(2, "70 Integer"), lvWeeks.ModifyCol(3, 130)
            lvWeeks.Opt("+Redraw")
            rbDistribute.Enabled := false
            rbJoin.Enabled := false
            txtNote.Value := cLang.fsText("noteCustom")
        }
        ; Clicking or typing in the name box chooses the custom option.
        fChooseCustom(*) {
            if !lShown
                return
            if !rbN.Value
                rbN.Value := 1
            fShowCustom()
        }
        ; Returns the choice and closes the window.
        fConfirm(*) {
            if rbN.Value {
                sName := Trim(edCustom.Value)
                if !cUi.flIsValidName(sName) {
                    cUi.fMessage(cLang.fsText("badName"), 0x30)
                    edCustom.Focus()
                    return
                }
                oResult := {oGrouping: "", sAction: "custom", oJoinWeek: "", sCustomName: sName}
                oGui.Destroy()
                return
            }
            oGrouping := mGroupings[rbC.Value ? "C" : "M"]
            if (oGrouping.aWeeks.Length = 1) {
                oResult := {oGrouping: oGrouping, sAction: "join", oJoinWeek: oGrouping.aWeeks[1].oWeek}
            } else if rbJoin.Value {
                iRow := lvWeeks.GetNext(0)
                if !iRow {
                    cUi.fMessage(cLang.fsText("pickWeek"), 0x30)
                    return
                }
                oResult := {oGrouping: oGrouping, sAction: "join", oJoinWeek: oGrouping.aWeeks[iRow].oWeek}
            } else {
                oResult := {oGrouping: oGrouping, sAction: "distribute", oJoinWeek: ""}
            }
            oGui.Destroy()
        }
        rbC.OnEvent("Click", fRefresh)
        rbM.OnEvent("Click", fRefresh)
        rbN.OnEvent("Click", fRefresh)
        edCustom.OnEvent("Focus", fChooseCustom)
        edCustom.OnEvent("Change", fChooseCustom)
        btnOk.OnEvent("Click", fConfirm)
        btnCancel.OnEvent("Click", (*) => oGui.Destroy())
        oGui.OnEvent("Escape", (*) => oGui.Destroy())
        oGui.OnEvent("Close", (*) => oGui.Destroy())
        if (sRecommended = "C")
            rbC.Value := 1
        else
            rbM.Value := 1
        fRefresh()
        btnOk.Focus()
        cUi.fShowModal(oGui, phOwner, (*) => (btnOk.Focus(), lShown := true))
        return oResult
    }

    ; Builds the text beside a date option: the date (ISO, or the oldest and
    ; newest for several items) with its week, then the grouping, e.g.
    ; "2025-12-12 (week 2025-w50) · 1 week · recommended" or
    ; "2025-12-08 … 2026-01-03 · 2 weeks (2025-w50: 3, 2026-w01: 2)".
    ;   poGrouping    - result of cDateGrouping.foGroup.
    ;   plRecommended - true for the recommended date.
    static fsKindLabel(poGrouping, plRecommended) {
        iWeeks := poGrouping.aWeeks.Length
        sOldestDay := SubStr(poGrouping.sOldest, 1, 8), sNewestDay := SubStr(poGrouping.sNewest, 1, 8)
        if (sOldestDay = sNewestDay)
            sText := cWeekFormat.fsDisplay(sOldestDay)
        else
            sText := cWeekFormat.fsDisplay(sOldestDay) " … " cWeekFormat.fsDisplay(sNewestDay)
        if (iWeeks = 1) {
            sText .= " (" cLang.fsText("weekOf", poGrouping.aWeeks[1].oWeek.sKey) ")"
        } else {
            sList := ""
            for iIndex, oGroup in poGrouping.aWeeks {
                if (iIndex > 3) {
                    sList .= ", …"
                    break
                }
                sList .= (iIndex > 1 ? ", " : "") oGroup.oWeek.sKey ": " oGroup.aItems.Length
            }
            sText .= " · " cLang.fsText("weeksMany", iWeeks) " (" sList ")"
        }
        if plRecommended
            sText .= " · " cLang.fsText("recommended")
        return sText
    }

    ; Builds the line that tells which date is the more recent and by how much.
    ;   poCreated, poModified - results of cDateGrouping.foGroup.
    ;   piItems               - number of items.
    static fsDiffLine(poCreated, poModified, piItems) {
        if (SubStr(poCreated.sNewest, 1, 8) = SubStr(poModified.sNewest, 1, 8))
            return cLang.fsText("diffSameDay")
        lCNewer := poCreated.sNewest > poModified.sNewest
        sOlder := lCNewer ? poModified.sNewest : poCreated.sNewest
        sNewer := lCNewer ? poCreated.sNewest : poModified.sNewest
        sKind := cLang.fsText(lCNewer ? "kindCShort" : "kindMShort")
        return cLang.fsText(piItems > 1 ? "diffNewerMany" : "diffNewer", sKind, cDateGrouping.fsDifference(sOlder, sNewer))
    }
}

; ===========================================================================
;  CStartup — "Start with Windows": shortcut in the user's Startup folder
; ===========================================================================
; The shortcut has a fixed name, <name>.lnk. One already there is recognized by that name or by the
; script it starts (<name>-*.ahk / .exe), whatever its version or folder, even when that file is gone.
; Nothing is changed by itself: only a click creates, re-points or deletes it.
class CStartup {
    static sName := "WeekFolderOrganizer", sFolder := A_Startup, sOther := ""
    static oText := Map(
        "chk", ["Start with Windows", "Iniciar com o Windows"],
        "chkOther", ["Start with Windows (another copy: click to update)", "Iniciar com o Windows (outra cópia: clique p/ atualizar)"],
        "tip", ["Windows starts now:`n{1}`n`nClick to start this one instead:`n{2}", "O Windows inicia hoje:`n{1}`n`nClique para iniciar este no lugar:`n{2}"],
        "on", ["This script will start with Windows.", "Este script vai iniciar com o Windows."],
        "off", ["This script will no longer start with Windows.", "Este script não inicia mais com o Windows."],
        "failed", ["Could not change the Startup shortcut: {1}", "Não foi possível alterar o atalho de inicialização: {1}"]
    )

    ; Text of psKey in the script's language, with {1}, {2}... filled in.
    static fsText(psKey, paParams*) {
        sText := CStartup.oText[psKey][sLang = "pt" ? 2 : 1]
        for iIndex, xParam in paParams
            sText := StrReplace(sText, "{" iIndex "}", xParam)
        return sText
    }

    ; What Windows starts at logon: "this" script, an "other" copy or version of it (its path in sOther),
    ; or "none".
    static fsState() {
        CStartup.sOther := ""
        lThis := false
        for oLink in CStartup.faLinks() {
            if oLink.lThis
                lThis := true
            else
                CStartup.sOther := oLink.sScript
        }
        return CStartup.sOther != "" ? "other" : lThis ? "this" : "none"
    }

    ; Creates the shortcut, or points it to this script; deletes it when it is this one already.
    ; Returns the message to show.
    static fsToggle() {
        lOff := CStartup.fsState() = "this"
        sError := lOff ? CStartup.fsDelete("") : CStartup.fsCreate()
        return sError != "" ? CStartup.fsText("failed", sError) : CStartup.fsText(lOff ? "off" : "on")
    }

    ; Shortcuts of this program, any version, any folder: [{sLink, sScript, lThis}].
    static faLinks() {
        aFound := []
        sFixed := CStartup.sName ".lnk", iLength := StrLen(CStartup.sName)
        loop files CStartup.fsLongPath(CStartup.sFolder "\*.lnk") {
            sFile := A_LoopFileName, sTarget := "", sArgs := ""
            try FileGetShortcut(CStartup.sFolder "\" sFile, &sTarget, , &sArgs)
            sScript := sTarget
            SplitPath(sTarget, &sFound)
            if (SubStr(sFound, 1, 10) = "AutoHotkey") {   ; AutoHotkey64.exe "script.ahk"
                iEnd := InStr(sArgs, ".ahk")
                sScript := LTrim(SubStr(sArgs, 1, iEnd ? iEnd + 3 : 0), '" ')
                if InStr(sScript, '"')                    ; switches before the script
                    sScript := SubStr(sScript, InStr(sScript, '"', , -1) + 1)
            }
            SplitPath(sScript, &sFound, , &sExt)
            lOurs := SubStr(sFound, 1, iLength) = CStartup.sName && InStr("-. ", SubStr(sFound, iLength + 1, 1)) && (sExt = "ahk" || sExt = "exe")
            if (lOurs || sFile = sFixed)
                aFound.Push({sLink: CStartup.sFolder "\" sFile, sScript: sScript = "" ? CStartup.sFolder "\" sFile : sScript
                    , lThis: sScript = A_ScriptFullPath && CStartup.flExists(sTarget)})
        }
        return aFound
    }

    ; Creates the shortcut to this script, replacing the ones of other copies. Returns "" or the error text.
    static fsCreate() {
        sLink := CStartup.sFolder "\" CStartup.sName ".lnk", sIcon := A_ScriptDir "\" CStartup.sName ".ico"
        try {
            if A_IsCompiled
                FileCreateShortcut(A_ScriptFullPath, sLink, A_ScriptDir, , CStartup.sName)
            else if !CStartup.flExists(sIcon)
                FileCreateShortcut(A_AhkPath, sLink, A_ScriptDir, '"' A_ScriptFullPath '"', CStartup.sName)
            else
                FileCreateShortcut(A_AhkPath, sLink, A_ScriptDir, '"' A_ScriptFullPath '"', CStartup.sName, sIcon)
        } catch as oError
            return oError.Message
        return CStartup.fsDelete(sLink)
    }

    ; Deletes the shortcuts of this program (only shortcuts, never what they point to), except psKeep.
    ; Returns "" or the error text.
    static fsDelete(psKeep) {
        for oLink in CStartup.faLinks()
            if (oLink.sLink != psKeep && !DllCall("DeleteFileW", "WStr", CStartup.fsLongPath(oLink.sLink)))
                return OSError(A_LastError).Message
        return ""
    }

    static flExists(psPath) => psPath != "" && DllCall("GetFileAttributesW", "WStr", CStartup.fsLongPath(psPath), "UInt") != 0xFFFFFFFF

    ; "C:\a" -> "\\?\C:\a", "\\srv\share\a" -> "\\?\UNC\srv\share\a".
    static fsLongPath(psPath) {
        if (SubStr(psPath, 1, 4) = "\\?\")
            return psPath
        return SubStr(psPath, 1, 2) = "\\" ? "\\?\UNC\" SubStr(psPath, 3) : "\\?\" psPath
    }
}

; ===========================================================================
;  CStartupMenu — the "Start with Windows" item of the tray menu
; ===========================================================================
; Checked: Windows starts this script. "(another copy: click to update)", with that copy's path at the
; right: it starts another copy or version, and a click makes it start this one. The item is brought up
; to date each time the tray icon is right-clicked.
class CStartupMenu {
    static oMenu := "", sItem := ""

    ; Adds the item.
    ;   poMenu   - the menu; psBefore - item to insert it before ("1&" = the first), "" = at the end.
    static fAdd(poMenu, psBefore := "") {
        CStartupMenu.oMenu := poMenu, CStartupMenu.sItem := CStartup.fsText("chk")
        fClick := (*) => CStartupMenu.fOnClick()
        if (psBefore = "")
            poMenu.Add(CStartupMenu.sItem, fClick)
        else
            poMenu.Insert(psBefore, CStartupMenu.sItem, fClick)
        CStartupMenu.fRefresh()
        OnMessage(0x404, (pwParam, plParam, *) => CStartupMenu.fOnTrayIcon(plParam))   ; AHK_NOTIFYICON
    }

    ; Right button pressed on the tray icon: the menu opens when it is released. Returns nothing, so
    ; AutoHotkey goes on as usual.
    static fOnTrayIcon(piEvent) {
        if ((piEvent & 0xFFFF) = 0x204)   ; WM_RBUTTONDOWN
            CStartupMenu.fRefresh()
    }

    ; Text and check mark for the shortcut as it is now.
    static fRefresh() {
        sState := CStartup.fsState(), sText := CStartup.fsText("chk")
        if (sState = "other") {
            sPath := CStartup.sOther
            if (StrLen(sPath) > 70)
                sPath := SubStr(sPath, 1, 20) "…" SubStr(sPath, -49)
            sText := CStartup.fsText("chkOther") "`t" StrReplace(sPath, "&", "&&")   ; after the tab: right-aligned
        }
        if !(sText == CStartupMenu.sItem) {
            CStartupMenu.oMenu.Rename(CStartupMenu.sItem, sText)
            CStartupMenu.sItem := sText
        }
        if (sState = "this")
            CStartupMenu.oMenu.Check(sText)
        else
            CStartupMenu.oMenu.Uncheck(sText)
    }

    static fOnClick() {
        sMessage := CStartup.fsToggle()
        CStartupMenu.fRefresh()
        CTray.fKeep(CTray.iAfterMs)   ; the notification goes away with the icon
        TrayTip(sMessage, CStartup.sName, "Mute")
    }
}

; ===========================================================================
;  CTray — the tray icon, shown only when it is useful
; ===========================================================================
class CTray {
    static iStartMs := 60000, iAfterMs := 30000   ; how long the icon stays: after the start, after F1 is done
    static lActive := false, iShowUntil := 0      ; F1 being handled now; A_TickCount until when the icon stays without it
    static sFile := A_ScriptDir "\WeekFolderOrganizer.ini", lAlways := false   ; "Always show tray icon", kept in the file

    ; Reads the saved choice, adds the menu item and starts the first wait.
    ;   poMenu   - the tray menu; psBefore - item to insert it before.
    static fSetup(poMenu, psBefore) {
        try CTray.lAlways := IniRead(CTray.sFile, "Settings", "AlwaysShowIcon", "0") = "1"
        poMenu.Insert(psBefore, cLang.fsText("trayAlways"), (*) => CTray.fToggleAlways())
        if CTray.lAlways
            poMenu.Check(cLang.fsText("trayAlways"))
        CTray.fKeep(CTray.iStartMs)
    }

    ; Menu item clicked: switches and saves the choice. When turned off, the icon stays a little longer.
    static fToggleAlways() {
        CTray.lAlways := !CTray.lAlways
        A_TrayMenu.ToggleCheck(cLang.fsText("trayAlways"))
        CTray.fKeep(CTray.iAfterMs)
        try
            IniWrite(CTray.lAlways ? 1 : 0, CTray.sFile, "Settings", "AlwaysShowIcon")
        catch Error as oErr
            cUi.fMessage(cLang.fsText("errSaveSetting", CTray.sFile, oErr.Message), 0x30)
    }

    ; Keeps the icon for at least this long; a longer wait still running is kept.
    ;   piMs - time in milliseconds.
    static fKeep(piMs) {
        CTray.iShowUntil := Max(CTray.iShowUntil, A_TickCount + piMs)
        CTray.fUpdateVisible()
    }

    ; Tells that F1 starts (true) or finishes (false) being handled.
    static fSetActive(plActive) {
        CTray.lActive := plActive
        if plActive
            CTray.fUpdateVisible()
        else
            CTray.fKeep(CTray.iAfterMs)
    }

    ; Shows or hides the icon. When it may be hidden later, comes back by itself when it is time to hide it.
    static fUpdateVisible() {
        static oTimer := ObjBindMethod(CTray, "fUpdateVisible")
        lStay := CTray.lAlways || CTray.lActive
        iLeft := lStay ? 0 : CTray.iShowUntil - A_TickCount
        SetTimer(oTimer, iLeft > 0 ? -iLeft : 0)
        lHide := !lStay && iLeft <= 0
        if (A_IconHidden != lHide)
            A_IconHidden := lHide
    }
}

; ===========================================================================
;  cApp — hotkey, tray icon and the flow of both parts
; ===========================================================================
class cApp {
    static lBusy := false

    ; Sets up the tray icon and the hotkey (active only in Explorer / Desktop).
    static fStart() {
        global sHotkeyName
        Persistent()
        ; own icon next to the script (the .exe carries it already); shell32 folder icon as a fallback
        if (!A_IsCompiled && FileExist(A_ScriptDir "\WeekFolderOrganizer.ico"))
            TraySetIcon(A_ScriptDir "\WeekFolderOrganizer.ico")
        else if !A_IsCompiled
            try TraySetIcon("shell32.dll", 4)
        A_IconTip := cLang.fsText("trayTip", sHotkeyName)
        ; "Start with Windows" and "Always show tray icon" above the standard items of the tray menu
        CStartupMenu.fAdd(A_TrayMenu, "1&")
        CTray.fSetup(A_TrayMenu, "2&")
        A_TrayMenu.Insert("3&")   ; separator
        HotIf(ObjBindMethod(cApp, "flIsExplorerView"))
        Hotkey(sHotkeyName, ObjBindMethod(cApp, "fOnHotkey"))
        HotIf()
    }

    ; Hotkey condition: an Explorer window or the Desktop is active and its
    ; file list has the focus (not the address bar, search box, tree or a name
    ; being edited).
    static flIsExplorerView(*) {
        try {
            hWnd := WinActive("A")
            sClass := WinGetClass(hWnd)
            if !(sClass = "CabinetWClass" || sClass = "Progman" || sClass = "WorkerW")
                return false
            hFocus := ControlGetFocus(hWnd)
            if !hFocus
                return false
            sFocusClass := WinGetClass(hFocus)
            return sFocusClass = "DirectUIHWND" || sFocusClass = "SysListView32"
        }
        return false
    }

    ; Runs when the hotkey is pressed.
    static fOnHotkey(*) {
        if cApp.lBusy
            return
        cApp.lBusy := true
        CTray.fSetActive(true)
        try
            cApp.fRun(WinActive("A"))
        catch Error as oErr
            cUi.fMessage(cLang.fsText("errUnexpected", oErr.Message), 0x10)
        CTray.fSetActive(false)
        cApp.lBusy := false
    }

    ; Reads the selection and starts Part 1 or Part 2.
    ;   phWnd - the active Explorer or Desktop window.
    static fRun(phWnd) {
        oSel := cExplorerSelection.foGet(phWnd)
        if !IsObject(oSel) {
            cUi.fMessage(cLang.fsText("noWindow"), 0x30)
            return
        }
        if !oSel.aPaths.Length {
            cUi.fMessage(cLang.fsText("noSelection"))
            return
        }
        aPaths := []
        for sPath in oSel.aPaths
            if cFileApi.flExists(sPath)
                aPaths.Push(sPath)
        if !aPaths.Length {
            cUi.fMessage(cLang.fsText("noFileSystem"), 0x30)
            return
        }
        if (aPaths.Length = 1 && cFileApi.flIsDir(aPaths[1])) {
            SplitPath(aPaths[1], &sName, &sParent)
            sDate := cWeekFormat.fsParseDateName(sName)
            if (sDate != "") {
                cApp.fRenameDateFolder(oSel, aPaths[1], sName, sParent, sDate)
                return
            }
        }
        cApp.fMoveToWeekFolders(oSel, aPaths)
    }

    ; Part 1: renames a date folder to its week folder name, through the Shell
    ; so that Explorer asks to merge when that week folder already exists.
    ;   poSel   - the selection (cExplorerSelection.foGet).
    ;   psPath  - the date folder.
    ;   psName  - its name.
    ;   psParent - its parent folder.
    ;   psDate  - the date in the name (YYYYMMDD).
    static fRenameDateFolder(poSel, psPath, psName, psParent, psDate) {
        oWeek := cWeekFormat.foWeekOf(psDate)
        sNewName := cRenameDialog.fsAsk(poSel.hWnd, psParent, psDate, oWeek)
        if (sNewName = "" || sNewName == psName)
            return
        oPlan := cApp.foPlanMoves([{sSource: psPath, sDestDir: psParent, sNewName: sNewName}])
        if !IsObject(oPlan)
            return
        lDone := cApp.flRunPlan(oPlan, poSel.hWnd)
        if (lDone && poSel.sFolder = psParent) {
            Sleep(300)   ; give the view a moment to show the new name
            cExplorerSelection.fSelectByName(poSel.oDoc, sNewName)
        }
    }

    ; Part 2: groups the selected items by week and moves them into week
    ; folders created in the folder being viewed.
    ;   poSel   - the selection (cExplorerSelection.foGet).
    ;   paPaths - the selected paths that exist on disk.
    static fMoveToWeekFolders(poSel, paPaths) {
        sTarget := cApp.fsTargetDir(poSel, paPaths)
        if (sTarget = "") {
            cUi.fMessage(cLang.fsText("noTargetDir"), 0x30)
            return
        }
        aItems := []
        iSkipped := 0
        for sPath in paPaths {
            SplitPath(sPath, &sName)
            if (cFileApi.flIsDir(sPath) && cWeekFormat.flIsWeekFolderName(sName))
                iSkipped += 1
            else
                aItems.Push(cDateGrouping.foReadItem(sPath))
        }
        if !aItems.Length {
            cUi.fMessage(cLang.fsText("onlyWeekFolders"))
            return
        }
        oChoice := cMoveDialog.foAsk(poSel.hWnd, sTarget, aItems, iSkipped)
        if !IsObject(oChoice)
            return

        ; Plan: which folder receives each item.
        aMoves := []
        aFolders := []
        if (oChoice.sAction = "custom") {
            ; The folder cannot be one of the items being moved into it.
            sCustomDir := sTarget "\" oChoice.sCustomName
            for oItem in aItems {
                if (oItem.sPath = sCustomDir) {
                    cUi.fMessage(cLang.fsText("customIsItem", sCustomDir), 0x30)
                    return
                }
            }
            aFolders.Push(oChoice.sCustomName)
            for oItem in aItems
                aMoves.Push({sSource: oItem.sPath, sDestDir: sCustomDir, sNewName: ""})
        } else if (oChoice.sAction = "join") {
            aFolders.Push(oChoice.oJoinWeek.sFolder)
            for oItem in aItems
                aMoves.Push({sSource: oItem.sPath, sDestDir: sTarget "\" oChoice.oJoinWeek.sFolder, sNewName: ""})
        } else {
            for oGroup in oChoice.oGrouping.aWeeks {
                aFolders.Push(oGroup.oWeek.sFolder)
                for oItem in oGroup.aItems
                    aMoves.Push({sSource: oItem.sPath, sDestDir: sTarget "\" oGroup.oWeek.sFolder, sNewName: ""})
            }
        }

        ; Create the week folders that do not exist yet.
        aCreated := []
        for sFolder in aFolders {
            sDir := sTarget "\" sFolder
            if cFileApi.flIsDir(sDir)
                continue
            if cFileApi.flExists(sDir) {
                cUi.fMessage(cLang.fsText("errFileInTheWay", sDir), 0x10)
                cApp.fRemoveEmptyFolders(aCreated)
                return
            }
            try
                cFileApi.fCreateDir(sDir)
            catch Error as oErr {
                cUi.fMessage(cLang.fsText("errCreateDir", sDir, oErr.Message), 0x10)
                cApp.fRemoveEmptyFolders(aCreated)
                return
            }
            aCreated.Push(sDir)
        }

        oPlan := cApp.foPlanMoves(aMoves)
        if IsObject(oPlan)
            cApp.flRunPlan(oPlan, poSel.hWnd)
        cApp.fRemoveEmptyFolders(aCreated)

        if (poSel.sFolder = sTarget && cFileApi.flIsDir(sTarget "\" aFolders[1])) {
            Sleep(300)
            cExplorerSelection.fSelectByName(poSel.oDoc, aFolders[1])
        }
    }

    ; Returns the folder where the week folders go: the folder being viewed,
    ; or, when the view is not a disk folder (search results, libraries), the
    ; common parent of the items. "" when there is none.
    ;   poSel   - the selection.
    ;   paPaths - the selected paths.
    static fsTargetDir(poSel, paPaths) {
        if (poSel.sFolder != "")
            return poSel.sFolder
        sCommon := ""
        for iIndex, sPath in paPaths {
            SplitPath(sPath, , &sParent)
            if (iIndex = 1)
                sCommon := sParent
            else if (sParent != sCommon)
                return ""
        }
        return cFileApi.flIsDir(sCommon) ? sCommon : ""
    }

    ; Removes folders created by the script that are still empty (a move that
    ; was cancelled). A folder that is not empty is kept (the removal fails).
    ;   paDirs - full paths.
    static fRemoveEmptyFolders(paDirs) {
        for sDir in paDirs
            cFileApi.flRemoveEmptyDir(sDir)
    }

    ; Splits moves between Explorer's engine and direct moves (paths too long
    ; for Explorer) and, when there are direct moves, asks the user.
    ; Returns {aShell, aDirect}, or "" when the user cancels.
    ;   paMoves - array of {sSource, sDestDir, sNewName}.
    static foPlanMoves(paMoves) {
        static iMaxListed := 8
        aShell := [], aDirect := []
        for oMove in paMoves {
            if (cFileApi.flFitsShell(oMove) && cShellFileOp.flAcceptsMove(oMove))
                aShell.Push(oMove)
            else
                aDirect.Push(oMove)
        }
        if !aDirect.Length
            return {aShell: aShell, aDirect: aDirect}
        sList := ""
        for iIndex, oMove in aDirect {
            if (iIndex > iMaxListed) {
                sList .= "  " cLang.fsText("moreItems", aDirect.Length - iMaxListed) "`n"
                break
            }
            SplitPath(oMove.sSource, &sName)
            sList .= "  " sName "`n"
        }
        sText := cLang.fsText("longIntro", aDirect.Length, paMoves.Length, sList) "`n`n"
        if aShell.Length {
            sAnswer := MsgBox(sText cLang.fsText("longChoiceSome"), cLang.fsText("appTitle"), 0x3 | 0x30 | 0x40000)
            if (sAnswer = "Cancel")
                return ""
            if (sAnswer = "No")
                aDirect := []
        } else {
            sAnswer := MsgBox(sText cLang.fsText("longChoiceAll"), cLang.fsText("appTitle"), 0x1 | 0x30 | 0x40000)
            if (sAnswer != "OK")
                return ""
        }
        return {aShell: aShell, aDirect: aDirect}
    }

    ; Runs a plan from foPlanMoves: first the direct moves (already confirmed
    ; by the user, no dialogs), then the Explorer part (one operation,
    ; undoable). Reports errors and items not moved.
    ; Returns true when everything was moved.
    ;   poPlan  - {aShell, aDirect}.
    ;   phOwner - window that owns the dialogs.
    static flRunPlan(poPlan, phOwner) {
        lAllDone := true
        if poPlan.aDirect.Length {
            aProblems := cFileApi.faMoveDirect(poPlan.aDirect)
            if aProblems.Length {
                sList := ""
                for iIndex, sLine in aProblems {
                    if (iIndex > 20) {
                        sList .= cLang.fsText("moreItems", aProblems.Length - 20)
                        break
                    }
                    sList .= sLine "`n"
                }
                cUi.fMessage(cLang.fsText("notMoved", sList), 0x30)
                lAllDone := false
            }
        }
        if poPlan.aShell.Length {
            try {
                if !cShellFileOp.flMoveBatch(poPlan.aShell, phOwner)
                    lAllDone := false   ; cancelled or skipped in Explorer's dialogs
            } catch Error as oErr {
                cUi.fMessage(cLang.fsText("errFileOp", oErr.Message), 0x10)
                lAllDone := false
            }
        }
        return lAllDone
    }
}

; ---------------------------------------------------------------------------
;  Start (after every class, so their static variables are already set)
; ---------------------------------------------------------------------------
cApp.fStart()
