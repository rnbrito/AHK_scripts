#Requires AutoHotkey v2.0
#SingleInstance Force
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon CCleanerConverter.ico
; =============================================================================
;  CCleanerConverter — converts the settings of CCleaner v6 (ccleaner.ini) to
;  FluentCleaner Classic (builtbybel) and/or BleachBit.
;
;  Version 1.0.10 — 2026-12-19
;    1.0.10: the window repaints itself (frame and every control) a moment
;            after each resize, maximize or restore, and once after it first
;            shows: buttons and labels no longer keep leftover fragments of
;            what was there before (seen mostly over Remote Desktop). Only
;            this window is repainted, never the whole screen.
;    1.0.9: always compiled on the AutoHotkey v2 Unicode 64-bit base:
;           ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;           own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;           default base can stay on a v1 base for v1 scripts; no need to
;           change it in the Ahk2Exe window before compiling this one.
;    1.0.8: the version in the status bar showed only "1.": the size grip
;           covered the end of the right-aligned text. The status bar now has
;           three parts: messages, the version (whole, right-aligned) and an
;           empty part under the size grip.
;    1.0.7: own icon, CCleanerConverter.ico (a broom with a green convert
;           arrow): window icon when the .ico is next to the script, embedded
;           by Ahk2Exe when compiling (;@Ahk2Exe-SetMainIcon); drawn by
;           archive/make_icon.py. Script version (number only)
;           right-aligned in the status bar: over it, a tooltip with name,
;           version and date; a click on it copies that text (only over the text, never over the size grip). "Run as
;           administrator" (red text) and the language selector moved together
;           to the bottom-right corner, above the status bar.
;    1.0.6: lines, names and paths that start with a character such as the
;           fullwidth "＜" (U+FC00-U+FFFF) or end with one in U+F800-U+FBFF no
;           longer stop the reading with "PCRE execution error -10" (an
;           AutoHotkey bug: its PCRE checks the first and last character of
;           the text with the wrong mask). Lines of ccleaner.ini, winapp2.ini
;           and BleachBit's INI are wrapped in Chr(1) marks (\x01 in the
;           patterns) before RegEx; names and paths are handled without RegEx.
;    1.0.5: remembers the paths, options, selection mode and language of the
;           last use in CCleanerConverter.ini next to the script (saved on
;           Preview, Convert, "Run as administrator" and when closing). The
;           command line still wins over it.
;    1.0.4: FluentCleaner saves the selection by entry name WITHOUT the trailing
;           " *" of Winapp2 (it strips it when reading the databases); the
;           names are now written that way, so the items show as checked.
;           "Copy missing winapp2 items" now starts off: FluentCleaner already
;           ships and updates its own Winapp2.ini, and the items it lacks are
;           usually older names of entries it has under a new name. When
;           nothing is copied, a CCleaner-Winapp2.ini left by an earlier run is
;           disabled (renamed to .ini.disabled, as FluentCleaner does).
;    1.0.3: options laid out so no label is cut (the "copy missing" option has
;           its own line); grid columns have a readable width before Preview.
;    1.0.2: the interface always starts in English (Portuguese stays available
;           in the language list).
;    1.0.1: fixed the load error "Missing """ (a " ; " separator inside a string
;           was read as a comment).
;
;  What is converted:
;    * Checked / unchecked cleaning items ("(App)<name>=True|False" keys):
;        - CCleaner's own (native) items are translated with a built-in table
;          (sNativeMapFluent / sNativeMapBleach below). Browser items are
;          translated per browser (Chrome, Edge Chromium, Brave, Opera,
;          Opera GX, Vivaldi, Avast Secure Browser, Firefox, Thunderbird).
;          One CCleaner item can turn into several target items and several
;          CCleaner items can point to the same target item; the target item
;          ends up checked when at least one of its CCleaner items is checked.
;          Translations marked "~" are approximate (the target item cleans a
;          bit more or a bit less than CCleaner's). Items without an
;          equivalent are listed as such.
;        - Items that come from CCleaner's winapp2.ini (names ending in " *")
;          are converted only when "Include winapp2.ini items" is on.
;          FluentCleaner: an item is checked by its name when FluentCleaner's
;          own databases have it (FluentCleaner saves names without the " *");
;          checked items it does not have can be copied, whole, from
;          CCleaner's winapp2.ini to <FluentCleaner>\Custom\CCleaner-Winapp2.ini
;          (option "copy missing", off by default).
;          BleachBit: CCleaner's winapp2.ini is copied to
;          <BleachBit settings>\cleaners\winapp2.ini (an existing one is backed
;          up first) and the items are checked with BleachBit's own ids
;          (winapp2_<category>.<entry>), computed exactly as BleachBit does.
;        - CCleaner categories that are not cleaners (Disk Analyzer / Duplicate
;          Finder file types, Wipe Free Space) are listed and skipped.
;    * Exclusions ("ExcludeN="):
;        - FluentCleaner: global exclusions (GlobalExclusions), same syntax as
;          CCleaner; a list of masks ("*.log;*.tmp") becomes one rule per mask
;          because FluentCleaner takes one mask per rule.
;        - BleachBit: keep list ([whitelist/paths]). It takes only whole files
;          and folders, without wildcards, so wildcards in the path
;          (C:\Users\*\...) are expanded to the folders that exist now, and an
;          exclusion of only some files of a folder by mask (PATH|dir|*.log)
;          cannot be converted. Registry exclusions are not supported by
;          BleachBit.
;    * Custom files and folders to clean ("IncludeN="):
;        - FluentCleaner: a custom cleaner "CCleaner Custom Files and Folders *"
;          in <FluentCleaner>\Custom\CCleaner-Includes.ini (Winapp2 format).
;        - BleachBit: custom paths ([custom/paths]) plus the System > Custom
;          item; masks are not supported there either.
;    * Cookies to keep ("CookiesToSave="): FluentCleaner's "Cookies to keep"
;      list. BleachBit has no such list (reported).
;    * Not converted: registry cleaner, Health Check, Smart Cleaning,
;      scheduling, Drive Wiper, Wipe Free Space, Duplicate Finder.
;
;  How the selection is applied (option "Selection"):
;    * Merge (default): only the items converted from CCleaner are checked or
;      unchecked; every other item of the target keeps its state.
;      FluentCleaner: if it never saved a selection, the database defaults are
;      the starting point.
;    * Replace: the target starts with nothing checked, so only the items
;      checked in CCleaner end up checked.
;
;  Safety:
;    * "Preview" only reads files and fills the grid; nothing is written.
;    * "Convert" refuses to run while FluentCleaner or BleachBit is open (they
;      would overwrite their settings when closing), backs up every file it
;      changes as <file>.bak-YYYYMMDD-HHMMSS, writes only the settings named
;      above (FluentCleaner: SelectedEntries, CleanerSelectionInitialized,
;      GlobalExclusions(Enabled), CookieDomainsToKeep; BleachBit: [tree],
;      [whitelist/paths], [custom/paths]) and keeps everything else as it was.
;      A report (TSV) is saved next to each changed settings file.
;    * Settings files: FluentCleaner uses settings.json next to the exe when it
;      exists (portable), otherwise %AppData%\FluentCleaner\settings.json.
;      BleachBit uses bleachbit.ini next to bleachbit.exe when it exists
;      (portable), otherwise %AppData%\BleachBit\bleachbit.ini. The detected
;      file is shown under each folder field.
;    * Writing under Program Files needs elevation: "Run as administrator"
;      restarts the script through UAC, keeping the paths.
;
;  Interface:
;    * Paths can also come from the command line:
;      /ini <ccleaner.ini> /winapp2 <winapp2.ini> /fluent <folder> /bleach <folder>
;    * Language: English (default at the first start) or Portuguese, chosen in
;      the list at the bottom-right corner; the last choice is remembered.
;    * The grid columns: type, CCleaner item, its state in CCleaner, the
;      FluentCleaner result and the BleachBit result. "~" = approximate,
;      "—" = no equivalent, "(Custom)" = copied to the Custom folder.
; =============================================================================

; ---------------------------------------------------------------------------
;  Settings
; ---------------------------------------------------------------------------
sDefaultCCleanerDir := A_ProgramFiles "\CCleaner"
sDefaultFluentDir := A_ProgramFiles "\FluentCleaner"
sDefaultBleachDir := A_ProgramFiles " (x86)\BleachBit"
sFluentCustomWinapp2 := "CCleaner-Winapp2.ini"     ; file written in <FluentCleaner>\Custom
sFluentCustomIncludes := "CCleaner-Includes.ini"   ; file written in <FluentCleaner>\Custom
sIncludesEntryName := "CCleaner Custom Files and Folders *"
aFluentProcesses := ["FluentCleaner.Classic.exe", "FluentCleaner.exe"]
aBleachProcesses := ["bleachbit.exe", "bleachbit_console.exe"]

; CCleaner keys that are not cleaning items.
sNotCleaners := "Apps/Programs|Audio/Video|Compressed Files|Documents|Pictures/Images|Others|Wipe Free Space"

; Browser prefixes in CCleaner: [CCleaner prefix, FluentCleaner prefix, FluentCleaner family,
; BleachBit cleaner id, BleachBit family]. Empty = no equivalent ("Microsoft Edge - " is
; the legacy EdgeHTML Edge, which neither target has).
aBrowserPrefixes := [
    ["Google Chrome - ", "Google Chrome ", "chromium", "google_chrome", "chromium"],
    ["Edge Chromium - ", "Microsoft Edge ", "chromium", "microsoft_edge", "chromium"],
    ["Brave - ", "Brave ", "chromium", "brave", "chromium"],
    ["OperaGX - ", "Opera GX ", "chromium", "", ""],
    ["Opera - ", "Opera ", "chromium", "opera", "chromium"],
    ["Vivaldi - ", "Vivaldi ", "chromium", "vivaldi", "chromium"],
    ["Avast Secure Browser - ", "Avast Secure Browser ", "chromium", "", ""],
    ["Avast Secure - ", "Avast Secure Browser ", "chromium", "", ""],
    ["Mozilla - ", "Mozilla Firefox ", "gecko", "firefox", "firefox"],
    ["Thunderbird - ", "Thunderbird ", "gecko", "thunderbird", "thunderbird"],
    ["Microsoft Edge - ", "", "", "", ""]
]

; Browser item suffixes: "<CCleaner suffix>=<targets>" per family; targets are
; separated by "|", a leading "~" marks an approximate translation, empty = none.
sSuffixesFluentChromium := "
(
Internet Cache=Caches *
Internet History=Web Browsing History *
Cookies=Web Browsing Cookies *
Download History=Download History *
Session=Web Browsing Session *
Saved Form Information=Autofill Data & Search Engine Preferences *
Saved Passwords=Saved Usernames & Passwords *
Bookmarks Backup=Bookmark Backups *
Metrics Temp Files=~Telemetry *
Last Download Location=
Compact Databases=
Install Files=
)"

sSuffixesFluentGecko := "
(
Internet Cache=Caches *
Internet History=
Cookies=Web Browsing Cookies *
Download History=
Session=Web Browsing Session *|Web Browsing Session Backups *
Saved Form Information=Autofill Data *|Autocomplete History *
Saved Passwords=Saved Usernames & Passwords *
Bookmarks Backup=Bookmark Backups *
Site Preferences=Website Permissions *
Last Download Location=
Compact Databases=
Crash Reports=
)"

sSuffixesBleachChromium := "
(
Internet Cache=cache
Internet History=history
Cookies=cookies
Download History=~history
Session=session
Saved Form Information=form_history
Saved Passwords=passwords
Compact Databases=vacuum
Bookmarks Backup=
Metrics Temp Files=
Last Download Location=
Install Files=~old_versions
)"

sSuffixesBleachFirefox := "
(
Internet Cache=cache
Internet History=url_history
Cookies=cookies
Download History=~url_history
Session=session
Saved Form Information=forms
Saved Passwords=passwords
Compact Databases=vacuum
Crash Reports=crash_reports
Site Preferences=site_preferences
Bookmarks Backup=backup
Last Download Location=
)"

sSuffixesBleachThunderbird := "
(
Internet Cache=cache
Cookies=cookies
Session=sessionjson
Saved Passwords=passwords
Compact Databases=vacuum
Internet History=
Download History=
Saved Form Information=
Site Preferences=
Last Download Location=
)"

mBrowserSuffixes := Map("fluent:chromium", sSuffixesFluentChromium, "fluent:gecko", sSuffixesFluentGecko, "bleach:chromium", sSuffixesBleachChromium, "bleach:firefox", sSuffixesBleachFirefox, "bleach:thunderbird", sSuffixesBleachThunderbird)

; Other CCleaner native items -> FluentCleaner entry names. Items not listed
; here are looked up as "<name> *" in FluentCleaner's databases.
sNativeMapFluent := "
(
Empty Recycle Bin=Windows Recycle Bin *
Temporary Files=Windows Temporary Files *
Recent Documents=Windows Recent Documents *
Taskbar Jump Lists=Windows Taskbar *
Network Passwords=Windows Credential Manager Saved Credentials *
Windows Log Files=Windows Logs *
DirectX Shader Cache=Microsoft DirectX Shader Cache *
MS Search=Windows Search *
RegEdit=Windows Registry Editor *
Remote Desktop=Windows Remote Desktop Saved Connections *
Snip & Sketch=Windows Snipping Tool *
Sticky Notes=Microsoft Sticky Notes *
MS Management Console=Microsoft Management Console *
MS OneDrive=Microsoft OneDrive *
Photos Temp Files=~Windows Photos *
Game Explorer=~Windows Game Statistics *
Adobe Acrobat Standard DC=Adobe Acrobat *
Apple Install Files=~Apple Software Update *
iTunes - Cache=Apple iTunes *
iTunes - Logs=Apple iTunes *
iCloud - Log Files=Apple iCloud *
Java=Oracle Java *
Office 2013=Microsoft Office *
Office 2016=Microsoft Office *
Office 2019=Microsoft Office *
Office 2024=Microsoft Office *
Oracle VM VirtualBox=Oracle VirtualBox *
Spotify - Data Cache=Spotify *
Spotify - Music Cache=Spotify *
Spotify - Offline songs=Spotify - Downloaded Songs *
Telegram=Telegram Desktop *
WhatsApp - Cache=WhatsApp *
WhatsApp - Log=WhatsApp *
WhatsApp - Storage=
VMware Workstation=~VMware Personal Desktop Virtualization *
VMware Player=~VMware Personal Desktop Virtualization *
Webex=Cisco WebEx *
TeamViewer Logs=TeamViewer *
OpenVPN Connect=OpenVPN *
Avast! Antivirus=Avast *
WPS Office - Free Office Suite=~Kingsoft Office *
NVIDIA Install Files=~NVIDIA Update Files *
Temporary Internet Files=
History=
Cookies=
Recently Typed URLs=
Delete Index.dat files=
Last Download Location=
Autocomplete Form History=
Saved Passwords=
Thumbnail Cache=
Run (in Start Menu)=
Clipboard=
Memory Dumps=
DNS Cache=
Chkdsk File Fragments=
Driver Installation Log Files=
)"

; Other CCleaner native items -> BleachBit tree keys (<cleaner>.<option>).
sNativeMapBleach := "
(
Empty Recycle Bin=system.recycle_bin
Temporary Files=system.tmp
Clipboard=system.clipboard
Memory Dumps=system.memory_dump
Windows Log Files=system.logs
DNS Cache=system.dns_cache
Recent Documents=windows_explorer.recent_documents
Run (in Start Menu)=windows_explorer.run
Thumbnail Cache=windows_explorer.thumbnails
Temporary Internet Files=internet_explorer.cache
History=internet_explorer.history
Cookies=internet_explorer.cookies
Autocomplete Form History=internet_explorer.forms
Recently Typed URLs=~internet_explorer.history
Last Download Location=~internet_explorer.downloads
Windows Defender=~windows_defender.history|windows_defender.temp|windows_defender.logs
Windows Defender Backup=windows_defender.backup
Windows Media Player=windows_media_player.mru|windows_media_player.cache
WinRAR=winrar.history|winrar.temp
FileZilla=filezilla.mru
Java=java.cache
MS Paint=paint.mru
MS Wordpad=wordpad.mru
Microsoft Silverlight=silverlight.cookies|silverlight.temp
VLC Media Player=vlc.mru
Winamp=winamp.mru
Adobe Acrobat Standard DC=~adobe_reader.cache|adobe_reader.tmp|adobe_reader.logs
Adobe Flash Player=flash.cache|flash.cookies
Office 2013=~microsoft_office.debug_logs
Office 2016=~microsoft_office.debug_logs
Office 2019=~microsoft_office.debug_logs
Office 2024=~microsoft_office.debug_logs
TeamViewer=~teamviewer.logs|teamviewer.mru
TeamViewer Logs=teamviewer.logs
Zoom=zoom.cache|zoom.logs
)"

sAppName := "CCleanerConverter"
sAppVersion := "1.0.10"        ; keep in step with the "Version" line of the header
sAppDate := "2026-12-19"

; ---------------------------------------------------------------------------
;  Texts (English, Portuguese)
; ---------------------------------------------------------------------------
oStrings := Map(
    "appTitle", ["CCleaner Converter 1.0.5", "Conversor do CCleaner 1.0.5"],
    "lblIni", ["CCleaner ccleaner.ini:", "ccleaner.ini do CCleaner:"],
    "lblWinapp2", ["CCleaner winapp2.ini:", "winapp2.ini do CCleaner:"],
    "chkFluent", ["FluentCleaner Classic folder:", "Pasta do FluentCleaner Classic:"],
    "chkBleach", ["BleachBit folder:", "Pasta do BleachBit:"],
    "grpOptions", ["What to convert", "O que converter"],
    "chkSelection", ["Checked / unchecked items", "Itens marcados / desmarcados"],
    "chkWinapp2", ["Include winapp2.ini items", "Incluir itens do winapp2.ini"],
    "chkCopyMissing", ["Copy winapp2 items FluentCleaner lacks to its Custom folder", "Copiar itens do winapp2 que faltam no FluentCleaner para a pasta Custom"],
    "chkExcludes", ["Exclusions", "Exclusões"],
    "chkIncludes", ["Custom files and folders", "Arquivos e pastas personalizados"],
    "chkCookies", ["Cookies to keep", "Cookies a manter"],
    "lblMode", ["Selection:", "Seleção:"],
    "modeMerge", ["Merge (change only converted items)", "Mesclar (muda só os itens convertidos)"],
    "modeReplace", ["Replace (only CCleaner's checked items)", "Substituir (só os marcados no CCleaner)"],
    "btnPreview", ["Preview", "Prévia"],
    "btnConvert", ["Convert", "Converter"],
    "btnReport", ["Save grid…", "Salvar grade…"],
    "btnAdmin", ["Run as administrator", "Executar como administrador"],
    "versionCopied", ["copied", "copiado"],
    "colType", ["Type", "Tipo"],
    "colItem", ["CCleaner item", "Item do CCleaner"],
    "colState", ["CCleaner", "CCleaner"],
    "colFluent", ["FluentCleaner", "FluentCleaner"],
    "colBleach", ["BleachBit", "BleachBit"],
    "typeItem", ["Item", "Item"],
    "typeWinapp2", ["winapp2", "winapp2"],
    "typeExclude", ["Exclusion", "Exclusão"],
    "typeInclude", ["Include", "Inclusão"],
    "typeCookie", ["Cookie", "Cookie"],
    "stOn", ["checked", "marcado"],
    "stOff", ["unchecked", "desmarcado"],
    "none", ["— no equivalent", "— sem equivalente"],
    "notCleaner", ["— not a cleaning item", "— não é item de limpeza"],
    "skippedWinapp2", ["— winapp2 items off", "— itens do winapp2 desligados"],
    "missingDb", ["— not in its databases", "— não existe nos bancos dele"],
    "missingTarget", ["— target {1} not found", "— destino {1} não encontrado"],
    "copied", ["{1} (Custom)", "{1} (Custom)"],
    "noLangSecRef", ["— entry has no LangSecRef/Section", "— entrada sem LangSecRef/Section"],
    "notInWinapp2", ["— not in CCleaner's winapp2.ini", "— não está no winapp2.ini do CCleaner"],
    "maskUnsupported", ["— masks not supported", "— máscaras não suportadas"],
    "regUnsupported", ["— registry not supported", "— registro não suportado"],
    "noMatchNow", ["— no matching path exists now", "— nenhum caminho correspondente existe agora"],
    "pathsCount", ["{1} path(s): {2}", "{1} caminho(s): {2}"],
    "noCookieList", ["— no cookie keep list", "— sem lista de cookies a manter"],
    "off", ["(not converted)", "(não convertido)"],
    "settingsFile", ["Settings: {1}", "Configurações: {1}"],
    "settingsPortable", ["Settings (portable): {1}", "Configurações (portátil): {1}"],
    "sbReady", ["Ready.", "Pronto."],
    "sbPreview", ["Preview: {1} item(s). FluentCleaner: {2} checked, {3} unchecked. BleachBit: {4} checked, {5} unchecked. Nothing was written.", "Prévia: {1} item(ns). FluentCleaner: {2} marcados, {3} desmarcados. BleachBit: {4} marcados, {5} desmarcados. Nada foi gravado."],
    "sbDone", ["Converted. Files written: {1}", "Convertido. Arquivos gravados: {1}"],
    "errIni", ["ccleaner.ini not found.", "ccleaner.ini não encontrado."],
    "errWinapp2", ["CCleaner's winapp2.ini was not found; winapp2 items are skipped.", "O winapp2.ini do CCleaner não foi encontrado; os itens do winapp2 serão ignorados."],
    "errFluentDb", ["FluentCleaner's Winapp2.ini was not found in {1}.", "O Winapp2.ini do FluentCleaner não foi encontrado em {1}."],
    "errNoTarget", ["Choose at least one target (FluentCleaner or BleachBit).", "Escolha pelo menos um destino (FluentCleaner ou BleachBit)."],
    "errRunning", ["Close {1} before converting; it would overwrite its settings when closing.", "Feche o {1} antes de converter; ele sobrescreveria as configurações ao fechar."],
    "errWrite", ["Could not write {1}:`n{2}`n`nIf it is under Program Files, use `"Run as administrator`".", "Não foi possível gravar {1}:`n{2}`n`nSe estiver em Arquivos de Programas, use `"Executar como administrador`"."],
    "errJson", ["FluentCleaner's settings.json could not be read:`n{1}", "Não foi possível ler o settings.json do FluentCleaner:`n{1}"],
    "confirm", ["Convert now? Every changed file is backed up first.`n`n{1}", "Converter agora? Cada arquivo alterado recebe um backup antes.`n`n{1}"],
    "doneMsg", ["Conversion finished.`n`nFiles written:`n{1}`n`nBackups:`n{2}", "Conversão concluída.`n`nArquivos gravados:`n{1}`n`nBackups:`n{2}"],
    "pickIni", ["Choose CCleaner's ccleaner.ini", "Escolha o ccleaner.ini do CCleaner"],
    "pickWinapp2", ["Choose CCleaner's winapp2.ini", "Escolha o winapp2.ini do CCleaner"],
    "pickFolder", ["Choose the program folder", "Escolha a pasta do programa"],
    "noneShort", ["(none)", "(nenhum)"]
)

; ---------------------------------------------------------------------------
;  State and GUI
; ---------------------------------------------------------------------------
oApp := {sLang: "en", aRows: [], lBusy: false}
oUi := {}

; icon (windows): CCleanerConverter.ico in the same folder as the script (the .exe carries its own)
if (!A_IsCompiled && FileExist(A_ScriptDir "\" sAppName ".ico"))
    TraySetIcon(A_ScriptDir "\" sAppName ".ico")
oMainWin := Gui("+Resize +MinSize850x586")
oMainWin.SetFont("s9", "Segoe UI")
oMainWin.OnEvent("Close", (*) => (fSaveSidecar(), ExitApp()))
oMainWin.OnEvent("Size", fOnResize)

oUi.lblIni := oMainWin.Add("Text", "x10 y14 w190")
oUi.edIni := oMainWin.Add("Edit", "x205 y10 w600 r1")
oUi.btnIni := oMainWin.Add("Button", "x810 y9 w30", "…")
oUi.lblWinapp2 := oMainWin.Add("Text", "x10 y42 w190")
oUi.edWinapp2 := oMainWin.Add("Edit", "x205 y38 w600 r1")
oUi.btnWinapp2 := oMainWin.Add("Button", "x810 y37 w30", "…")

oUi.chkFluent := oMainWin.Add("Checkbox", "x10 y72 w190 Checked")
oUi.edFluent := oMainWin.Add("Edit", "x205 y68 w600 r1")
oUi.btnFluent := oMainWin.Add("Button", "x810 y67 w30", "…")
oUi.txtFluent := oMainWin.Add("Text", "x205 y92 w635 cGray")
oUi.chkBleach := oMainWin.Add("Checkbox", "x10 y118 w190")
oUi.edBleach := oMainWin.Add("Edit", "x205 y114 w600 r1")
oUi.btnBleach := oMainWin.Add("Button", "x810 y113 w30", "…")
oUi.txtBleach := oMainWin.Add("Text", "x205 y138 w635 cGray")

oUi.grpOptions := oMainWin.Add("GroupBox", "x10 y160 w830 h104")
oUi.chkSelection := oMainWin.Add("Checkbox", "x22 y180 w210 Checked")
oUi.chkWinapp2 := oMainWin.Add("Checkbox", "x240 y180 w200 Checked")
oUi.chkCopyMissing := oMainWin.Add("Checkbox", "x22 y232 w810")
oUi.chkExcludes := oMainWin.Add("Checkbox", "x22 y206 w210 Checked")
oUi.chkIncludes := oMainWin.Add("Checkbox", "x240 y206 w200 Checked")
oUi.chkCookies := oMainWin.Add("Checkbox", "x450 y206 w380 Checked")
oUi.lblMode := oMainWin.Add("Text", "x450 y183 w95 Right")
oUi.ddlMode := oMainWin.Add("DropDownList", "x550 y179 w280 Choose1", ["", ""])

oUi.btnPreview := oMainWin.Add("Button", "x10 y274 w110 Default")
oUi.btnConvert := oMainWin.Add("Button", "x125 y274 w110")
oUi.btnReport := oMainWin.Add("Button", "x240 y274 w110")

oUi.lv := oMainWin.Add("ListView", "x10 y308 w830 h270 Grid", ["", "", "", "", ""])
; bottom-right corner strip: "Run as administrator" (red text: a button cannot have a text colour), then
; the language selector in the corner
oMainWin.SetFont("s9 Bold cRed")
oUi.btnAdmin := oMainWin.Add("Text", "x524 y584 w210 h23 Border Center 0x200")   ; SS_CENTERIMAGE
oMainWin.SetFont("s9 Norm cDefault")
oUi.ddlLang := oMainWin.Add("DropDownList", "x740 y585 w100", ["English", "Português"])
oUi.sb := oMainWin.Add("StatusBar")

oUi.btnIni.OnEvent("Click", fPickIni)
oUi.btnWinapp2.OnEvent("Click", fPickWinapp2)
oUi.btnFluent.OnEvent("Click", (*) => fPickFolder(oUi.edFluent))
oUi.btnBleach.OnEvent("Click", (*) => fPickFolder(oUi.edBleach))
oUi.edIni.OnEvent("Change", fOnIniChange)
oUi.edFluent.OnEvent("Change", (*) => fRefreshState())
oUi.edBleach.OnEvent("Change", (*) => fRefreshState())
oUi.edWinapp2.OnEvent("Change", (*) => fRefreshState())
for oCheck in [oUi.chkFluent, oUi.chkBleach, oUi.chkSelection, oUi.chkWinapp2]
    oCheck.OnEvent("Click", (*) => fRefreshState())
oUi.btnPreview.OnEvent("Click", fOnPreview)
oUi.btnConvert.OnEvent("Click", fOnConvert)
oUi.btnReport.OnEvent("Click", fOnSaveGrid)
oUi.btnAdmin.OnEvent("Click", fRestartAsAdmin)
oUi.ddlLang.OnEvent("Change", (*) => fSetLanguage(oUi.ddlLang.Value = 2 ? "pt" : "en"))

fLoadDefaults()
oUi.ddlLang.Value := (oApp.sLang = "pt" ? 2 : 1)
fSetLanguage(oApp.sLang)
oMainWin.Show("w850 h646")
fScheduleRepaint(oMainWin.Hwnd)   ; first paint after the window shows
fSetupStatusVersion()
fRefreshState()

; ---------------------------------------------------------------------------
;  GUI helpers
; ---------------------------------------------------------------------------

; Returns a localized text, replacing {1}, {2}... with the parameters.
;   psKey    - key in oStrings.
;   paParams - values for the placeholders.
fsLoc(psKey, paParams*) {
    global oStrings, oApp
    sText := oStrings[psKey][oApp.sLang = "pt" ? 2 : 1]
    for iIndex, xParam in paParams
        sText := StrReplace(sText, "{" iIndex "}", xParam)
    return sText
}

; Applies the chosen language to every control.
;   psLang - "en" or "pt".
fSetLanguage(psLang) {
    global oApp, oUi, oMainWin
    oApp.sLang := psLang
    for sKey in ["lblIni", "lblWinapp2", "chkFluent", "chkBleach", "grpOptions", "chkSelection", "chkWinapp2",
        "chkCopyMissing", "chkExcludes", "chkIncludes", "chkCookies", "lblMode", "btnPreview", "btnConvert",
        "btnReport", "btnAdmin"]
        oUi.%sKey%.Text := fsLoc(sKey)
    iMode := oUi.ddlMode.Value
    oUi.ddlMode.Delete()
    oUi.ddlMode.Add([fsLoc("modeMerge"), fsLoc("modeReplace")])
    oUi.ddlMode.Value := iMode ? iMode : 1
    for iColumn, sKey in ["colType", "colItem", "colState", "colFluent", "colBleach"]
        oUi.lv.ModifyCol(iColumn, [80, 250, 80, 200, 200][iColumn], fsLoc(sKey))
    oMainWin.Title := fsLoc("appTitle")
    fRefreshState()
    if oApp.aRows.Length
        fFillGrid()
    else
        fSetStatus(fsLoc("sbReady"))
}

; Shows a text in the status bar.
;   psText - the text.
fSetStatus(psText) {
    global oUi
    oUi.sb.SetText(" " psText)
}

; Fills the fields from the command line, then the sidecar INI of the last use,
; then the default locations.
fLoadDefaults() {
    global oUi, oApp, sDefaultCCleanerDir, sDefaultFluentDir, sDefaultBleachDir
    mArgs := Map()
    iIndex := 1
    while (iIndex <= A_Args.Length) {
        sArg := A_Args[iIndex]
        if (SubStr(sArg, 1, 1) = "/" && iIndex < A_Args.Length) {
            mArgs[StrLower(SubStr(sArg, 2))] := A_Args[iIndex + 1]
            iIndex += 2
        } else
            iIndex += 1
    }
    mSaved := fmReadSidecar()
    ; Returns the value of a setting: command line, sidecar, then the default.
    ;   psArg     - command-line switch name ("" = none).
    ;   psKey     - sidecar key.
    ;   pxDefault - default value.
    fxPick(psArg, psKey, pxDefault) {
        if (psArg != "" && mArgs.Has(psArg))
            return mArgs[psArg]
        return mSaved.Has(psKey) ? mSaved[psKey] : pxDefault
    }
    sDefaultIni := sDefaultCCleanerDir "\ccleaner.ini"
    if !FileExist(sDefaultIni) && FileExist(A_ProgramFiles " (x86)\CCleaner\ccleaner.ini")
        sDefaultIni := A_ProgramFiles " (x86)\CCleaner\ccleaner.ini"
    sIni := fxPick("ini", "CCleanerIni", sDefaultIni)
    oUi.edIni.Value := sIni
    oUi.edWinapp2.Value := fxPick("winapp2", "CCleanerWinapp2", fsDirOf(sIni) "\winapp2.ini")
    oUi.edFluent.Value := fxPick("fluent", "FluentFolder", sDefaultFluentDir)
    sDefaultBleach := DirExist(sDefaultBleachDir) || !DirExist(A_ProgramFiles "\BleachBit") ? sDefaultBleachDir : A_ProgramFiles "\BleachBit"
    oUi.edBleach.Value := fxPick("bleach", "BleachFolder", sDefaultBleach)
    oUi.chkFluent.Value := mArgs.Has("nofluent") ? 0 : fxPick("", "FluentOn", 1)
    oUi.chkBleach.Value := mArgs.Has("bleach") ? 1 : fxPick("", "BleachOn", 0)
    for sKey in ["chkSelection", "chkWinapp2", "chkCopyMissing", "chkExcludes", "chkIncludes", "chkCookies"]
        if mSaved.Has(sKey)
            oUi.%sKey%.Value := mSaved[sKey] ? 1 : 0
    if (mSaved.Has("Mode") && (mSaved["Mode"] = 1 || mSaved["Mode"] = 2))
        oUi.ddlMode.Value := mSaved["Mode"]
    if (mSaved.Has("Language") && (mSaved["Language"] = "en" || mSaved["Language"] = "pt"))
        oApp.sLang := mSaved["Language"]
}

; Returns the path of the sidecar INI that remembers the last paths and options
; (CCleanerConverter.ini next to the script, shared by every version).
fsSidecarPath() => A_ScriptDir "\CCleanerConverter.ini"

; Reads the sidecar INI.
; Returns Map(key -> value); empty when the file does not exist or cannot be read.
fmReadSidecar() {
    mSaved := Map()
    sPath := fsSidecarPath()
    if !FileExist(sPath)
        return mSaved
    try {
        Loop Parse IniRead(sPath, "Last"), "`n", "`r" {
            iEqual := InStr(A_LoopField, "=")
            if iEqual
                mSaved[SubStr(A_LoopField, 1, iEqual - 1)] := SubStr(A_LoopField, iEqual + 1)
        }
    }
    return mSaved
}

; Saves the current paths and options to the sidecar INI. Failures (read-only
; folder) are ignored: remembering is a convenience.
fSaveSidecar(*) {
    global oUi, oApp
    sPath := fsSidecarPath()
    try {
        if !FileExist(sPath)
            FileAppend("[Last]`r`n", sPath, "UTF-16")    ; UTF-16 so IniWrite keeps any character
        aPairs := [["CCleanerIni", oUi.edIni.Value], ["CCleanerWinapp2", oUi.edWinapp2.Value],
            ["FluentFolder", oUi.edFluent.Value], ["BleachFolder", oUi.edBleach.Value],
            ["FluentOn", oUi.chkFluent.Value], ["BleachOn", oUi.chkBleach.Value],
            ["chkSelection", oUi.chkSelection.Value], ["chkWinapp2", oUi.chkWinapp2.Value],
            ["chkCopyMissing", oUi.chkCopyMissing.Value], ["chkExcludes", oUi.chkExcludes.Value],
            ["chkIncludes", oUi.chkIncludes.Value], ["chkCookies", oUi.chkCookies.Value],
            ["Mode", oUi.ddlMode.Value], ["Language", oApp.sLang]]
        for aPair in aPairs
            IniWrite(aPair[2], sPath, "Last", aPair[1])
    }
}

; Keeps the winapp2.ini field next to ccleaner.ini while it still points to the old folder.
fOnIniChange(*) {
    global oUi
    sDir := fsDirOf(oUi.edIni.Value)
    if (sDir != "" && FileExist(sDir "\winapp2.ini"))
        oUi.edWinapp2.Value := sDir "\winapp2.ini"
    fRefreshState()
}

; Enables the controls whose requirements are met and shows the detected settings files.
fRefreshState() {
    global oUi, oApp
    lIni := FileExist(oUi.edIni.Value) && !InStr(FileExist(oUi.edIni.Value), "D")
    lFluent := oUi.chkFluent.Value && DirExist(oUi.edFluent.Value)
    lBleach := oUi.chkBleach.Value && DirExist(oUi.edBleach.Value)
    oUi.edFluent.Enabled := oUi.btnFluent.Enabled := oUi.chkFluent.Value
    oUi.edBleach.Enabled := oUi.btnBleach.Enabled := oUi.chkBleach.Value
    oUi.chkCopyMissing.Enabled := oUi.chkSelection.Value && oUi.chkWinapp2.Value && oUi.chkFluent.Value
    oUi.chkWinapp2.Enabled := oUi.chkSelection.Value
    oUi.ddlMode.Enabled := oUi.chkSelection.Value
    lReady := lIni && (lFluent || lBleach) && !oApp.lBusy
    oUi.btnPreview.Enabled := lReady
    oUi.btnConvert.Enabled := lReady
    oUi.btnReport.Enabled := oApp.aRows.Length > 0
    oUi.btnAdmin.Enabled := !A_IsAdmin
    oUi.btnAdmin.Visible := !A_IsAdmin
    oUi.txtFluent.Text := DirExist(oUi.edFluent.Value) ? fsSettingsLabel(fsFluentSettingsPath(oUi.edFluent.Value), oUi.edFluent.Value) : ""
    oUi.txtBleach.Text := DirExist(oUi.edBleach.Value) ? fsSettingsLabel(fsBleachIniPath(oUi.edBleach.Value), oUi.edBleach.Value) : ""
}

; Builds the "Settings: <file>" text shown under a folder field.
;   psFile - the settings file.
;   psDir  - the program folder (portable when the file is inside it).
fsSettingsLabel(psFile, psDir) {
    lPortable := (StrLower(fsDirOf(psFile)) = StrLower(RTrim(psDir, "\")))
    return fsLoc(lPortable ? "settingsPortable" : "settingsFile", psFile)
}

; Resizes the grid with the window.
;   poGui, piMinMax, piWidth, piHeight - Size event parameters.
fOnResize(poGui, piMinMax, piWidth, piHeight) {
    global oUi
    if (piMinMax = -1)
        return
    iFootY := piHeight - 23 - 30               ; bottom strip, above the status bar
    oUi.lv.Move(, , piWidth - 20, iFootY - 6 - 308)
    oUi.ddlLang.Move(piWidth - 10 - 100, iFootY)
    oUi.btnAdmin.Move(piWidth - 10 - 100 - 6 - 210, iFootY)
    fLayoutStatusParts(piWidth)
    fScheduleRepaint(poGui.Hwnd)   ; clear leftover fragments of moved controls
}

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

; ----------------------------------------------------------------------------- status bar: version
; The last part of the status bar holds the version number, right-aligned. Over its text: tooltip "name
; version — date"; a click there copies the same text. The size grip (bottom-right corner) never counts.
fsVersionInfo() => sAppName " " sAppVersion " — " sAppDate

fSetupStatusVersion() {
    oUi.sb.OnEvent("Click", fOnStatusClick)
    OnMessage(0x200, fOnStatusMouseMove)   ; WM_MOUSEMOVE
}

; Sizes the parts: messages, then the version (as wide as its text), then an empty part under the size
; grip (right-aligned text in the last part would end under the grip and show only "1.").
;   piWidth - client width in GUI units (as the Size event gives it).
fLayoutStatusParts(piWidth) {
    fScale := A_ScreenDPI / 96
    iVersion := Round((fiStatusTextWidth(sAppVersion) + 16) / fScale)
    iGrip := Round((DllCall("GetSystemMetrics", "Int", 2) + 4) / fScale)   ; SM_CXVSCROLL: the size grip
    oUi.sb.SetParts(Max(50, piWidth - iVersion - iGrip), iVersion)   ; 3rd part: empty, under the size grip
    oUi.sb.SetText("`t`t" sAppVersion, 2)   ; two tabs = right-aligned
}

; Width in pixels of a text in the status bar's font.
fiStatusTextWidth(psText) {
    hWnd := oUi.sb.Hwnd
    hFont := SendMessage(0x31, 0, 0, hWnd)   ; WM_GETFONT
    hDC := DllCall("GetDC", "Ptr", hWnd, "Ptr")
    hOld := DllCall("SelectObject", "Ptr", hDC, "Ptr", hFont, "Ptr")
    oSize := Buffer(8, 0)
    DllCall("GetTextExtentPoint32W", "Ptr", hDC, "Str", psText, "Int", StrLen(psText), "Ptr", oSize)
    DllCall("SelectObject", "Ptr", hDC, "Ptr", hOld)
    DllCall("ReleaseDC", "Ptr", hWnd, "Ptr", hDC)
    return NumGet(oSize, 0, "Int")
}

; True when the mouse pointer is over the version text itself (not elsewhere in the status bar, not over
; the size grip).
flOverVersionText() {
    hWnd := oUi.sb.Hwnd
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
    iLeft := iRight - fiStatusTextWidth(sAppVersion) - 6
    return iX >= iLeft && iX < iRight && iY >= NumGet(oRect, 4, "Int") && iY < NumGet(oRect, 12, "Int")
}

fOnStatusMouseMove(pwParam, plParam, piMsg, phWnd) {
    if (phWnd = oUi.sb.Hwnd)
        fUpdateVersionTip()
}

; Shows or hides the version tooltip; while shown, a timer hides it once the pointer leaves the text.
fUpdateVersionTip() {
    static lShown := false
    lOver := flOverVersionText()
    if (lOver && !lShown)
        ToolTip(fsVersionInfo(), , , 19)
    else if (!lOver && lShown)
        ToolTip(, , , 19)
    lShown := lOver
    SetTimer(fUpdateVersionTip, lOver ? 200 : 0)
}

; Status bar click (button released over the bar, so a drag on the size grip never gets here): copies
; the version text when the click is over it.
fOnStatusClick(poControl, piPart) {
    if (piPart != 2 || !flOverVersionText())
        return
    A_Clipboard := fsVersionInfo()
    ToolTip(fsVersionInfo() "  ✓ " fsLoc("versionCopied"), , , 19)
}

; Lets the user pick ccleaner.ini.
fPickIni(*) {
    global oUi
    sFile := FileSelect(1, oUi.edIni.Value, fsLoc("pickIni"), "INI (*.ini)")
    if (sFile != "") {
        oUi.edIni.Value := sFile
        fOnIniChange()
    }
}

; Lets the user pick CCleaner's winapp2.ini.
fPickWinapp2(*) {
    global oUi
    sFile := FileSelect(1, oUi.edWinapp2.Value, fsLoc("pickWinapp2"), "INI (*.ini)")
    if (sFile != "") {
        oUi.edWinapp2.Value := sFile
        fRefreshState()
    }
}

; Lets the user pick a program folder.
;   poEdit - the Edit control that receives the folder.
fPickFolder(poEdit) {
    sDir := DirSelect(DirExist(poEdit.Value) ? "*" poEdit.Value : "", 0, fsLoc("pickFolder"))
    if (sDir != "") {
        poEdit.Value := sDir
        fRefreshState()
    }
}

; Restarts the script elevated through UAC, keeping the paths.
fRestartAsAdmin(*) {
    global oUi
    fSaveSidecar()
    sArgs := ' /ini "' oUi.edIni.Value '" /winapp2 "' oUi.edWinapp2.Value '" /fluent "' oUi.edFluent.Value '"'
    if oUi.chkBleach.Value
        sArgs .= ' /bleach "' oUi.edBleach.Value '"'
    if !oUi.chkFluent.Value
        sArgs .= ' /nofluent 1'
    try {
        if A_IsCompiled
            Run('*RunAs "' A_ScriptFullPath '" /restart' sArgs)
        else
            Run('*RunAs "' A_AhkPath '" /restart "' A_ScriptFullPath '"' sArgs)
    } catch
        return
    ExitApp()
}

; ---------------------------------------------------------------------------
;  Preview / convert
; ---------------------------------------------------------------------------

; Builds the plan and shows it in the grid without writing anything.
fOnPreview(*) {
    fSaveSidecar()
    oPlan := foBuildPlanSafe()
    if !IsObject(oPlan)
        return
    fFillGrid()
    fSetStatus(fsLoc("sbPreview", oPlan.aRows.Length, oPlan.iFluentOn, oPlan.iFluentOff, oPlan.iBleachOn, oPlan.iBleachOff))
}

; Builds the plan, catching and showing errors.
; Returns the plan object, or "" on error.
foBuildPlanSafe() {
    global oApp
    oApp.lBusy := true
    fRefreshState()
    try {
        oPlan := foBuildPlan()
    } catch Error as oError {
        oApp.lBusy := false
        fRefreshState()
        MsgBox(oError.Message, fsLoc("appTitle"), "Icon! Owner" oMainWin.Hwnd)
        return ""
    }
    oApp.lBusy := false
    oApp.aRows := oPlan.aRows
    fRefreshState()
    return oPlan
}

; Writes the converted settings after a confirmation.
fOnConvert(*) {
    global oUi, aFluentProcesses, aBleachProcesses, oMainWin
    fSaveSidecar()
    oPlan := foBuildPlanSafe()
    if !IsObject(oPlan)
        return
    fFillGrid()
    if oPlan.oFluent {
        for sProcess in aFluentProcesses
            if ProcessExist(sProcess) {
                MsgBox(fsLoc("errRunning", "FluentCleaner"), fsLoc("appTitle"), "Icon! Owner" oMainWin.Hwnd)
                return
            }
    }
    if oPlan.oBleach {
        for sProcess in aBleachProcesses
            if ProcessExist(sProcess) {
                MsgBox(fsLoc("errRunning", "BleachBit"), fsLoc("appTitle"), "Icon! Owner" oMainWin.Hwnd)
                return
            }
    }
    sSummary := fsLoc("sbPreview", oPlan.aRows.Length, oPlan.iFluentOn, oPlan.iFluentOff, oPlan.iBleachOn, oPlan.iBleachOff)
    sSummary := RegExReplace(sSummary, "\s*[^.]*\.$")   ; drop "Nothing was written."
    if (MsgBox(fsLoc("confirm", sSummary), fsLoc("appTitle"), "OKCancel Icon? Owner" oMainWin.Hwnd) != "OK")
        return
    sStamp := FormatTime(, "yyyyMMdd-HHmmss")
    aWritten := []
    aBackups := []
    try {
        if oPlan.oFluent
            fWriteFluent(oPlan.oFluent, sStamp, aWritten, aBackups)
        if oPlan.oBleach
            fWriteBleach(oPlan.oBleach, sStamp, aWritten, aBackups)
    } catch Error as oError {
        MsgBox(oError.Message, fsLoc("appTitle"), "Icon! Owner" oMainWin.Hwnd)
        return
    }
    fSetStatus(fsLoc("sbDone", aWritten.Length))
    MsgBox(fsLoc("doneMsg", fsJoin(aWritten, "`n"), aBackups.Length ? fsJoin(aBackups, "`n") : fsLoc("noneShort")),
        fsLoc("appTitle"), "Iconi Owner" oMainWin.Hwnd)
}

; Shows the plan rows in the grid.
fFillGrid() {
    global oUi, oApp
    oUi.lv.Opt("-Redraw")
    oUi.lv.Delete()
    for oRow in oApp.aRows
        oUi.lv.Add(, fsLoc(oRow.sTypeKey), oRow.sItem, oRow.sState, fsCell(oRow.aFluent), fsCell(oRow.aBleach))
    oUi.lv.ModifyCol(1, "AutoHdr")
    oUi.lv.ModifyCol(2, 260)
    oUi.lv.ModifyCol(3, "AutoHdr")
    oUi.lv.ModifyCol(4, 260)
    oUi.lv.ModifyCol(5, 260)
    oUi.lv.Opt("+Redraw")
}

; Turns a result cell ([key, params...] or a plain string) into text.
;   pxCell - the cell.
fsCell(pxCell) {
    if (pxCell is Array)
        return pxCell.Length ? fsLoc(pxCell*) : ""
    return pxCell
}

; Saves the grid as a TSV file chosen by the user.
fOnSaveGrid(*) {
    global oApp, oMainWin
    sFile := FileSelect("S16", "CCleanerConverter-" FormatTime(, "yyyyMMdd-HHmmss") ".tsv", fsLoc("btnReport"), "TSV (*.tsv)")
    if (sFile = "")
        return
    try fWriteText(sFile, fsGridTsv(), "UTF-8")
    catch Error as oError
        MsgBox(fsLoc("errWrite", sFile, oError.Message), fsLoc("appTitle"), "Icon! Owner" oMainWin.Hwnd)
}

; Returns the plan rows as TSV text.
fsGridTsv() {
    global oApp
    sOut := fsLoc("colType") "`t" fsLoc("colItem") "`t" fsLoc("colState") "`t" fsLoc("colFluent") "`t" fsLoc("colBleach") "`r`n"
    for oRow in oApp.aRows
        sOut .= fsLoc(oRow.sTypeKey) "`t" oRow.sItem "`t" oRow.sState "`t" fsCell(oRow.aFluent) "`t" fsCell(oRow.aBleach) "`r`n"
    return sOut
}

; ---------------------------------------------------------------------------
;  Plan
; ---------------------------------------------------------------------------

; Reads every input and works out what each target receives.
; Returns {aRows, oFluent, oBleach, iFluentOn, iFluentOff, iBleachOn, iBleachOff}.
foBuildPlan() {
    global oUi
    sIni := oUi.edIni.Value
    if !FileExist(sIni)
        throw Error(fsLoc("errIni"))
    oOpts := {
        lSelection: oUi.chkSelection.Value, lWinapp2: oUi.chkWinapp2.Value && oUi.chkSelection.Value,
        lCopyMissing: oUi.chkCopyMissing.Value, lExcludes: oUi.chkExcludes.Value,
        lIncludes: oUi.chkIncludes.Value, lCookies: oUi.chkCookies.Value, lReplace: oUi.ddlMode.Value = 2
    }
    oCc := foReadCCleaner(sIni)
    oW2 := {mEntries: Map(), aOrder: []}
    oW2.mEntries.CaseSense := "Off"
    if oOpts.lWinapp2 {
        if FileExist(oUi.edWinapp2.Value)
            oW2 := foReadWinapp2(oUi.edWinapp2.Value)
        else {
            MsgBox(fsLoc("errWinapp2"), fsLoc("appTitle"), "Iconi")
            oOpts.lWinapp2 := false
        }
    }
    oPlan := {aRows: [], oFluent: "", oBleach: "", iFluentOn: 0, iFluentOff: 0, iBleachOn: 0, iBleachOff: 0}
    ; one row per CCleaner setting
    for oItem in oCc.aItems
        oPlan.aRows.Push({sTypeKey: oItem.lWinapp2 ? "typeWinapp2" : "typeItem", sItem: oItem.sName,
            sState: fsLoc(oItem.lChecked ? "stOn" : "stOff"), aFluent: [], aBleach: [], oItem: oItem})
    for sExclude in oCc.aExcludes
        oPlan.aRows.Push({sTypeKey: "typeExclude", sItem: sExclude, sState: "", aFluent: [], aBleach: [], sRaw: sExclude})
    for sInclude in oCc.aIncludes
        oPlan.aRows.Push({sTypeKey: "typeInclude", sItem: sInclude, sState: "", aFluent: [], aBleach: [], sRaw: sInclude})
    for sCookie in oCc.aCookies
        oPlan.aRows.Push({sTypeKey: "typeCookie", sItem: sCookie, sState: "", aFluent: [], aBleach: [], sRaw: sCookie})
    if (oUi.chkFluent.Value && DirExist(oUi.edFluent.Value)) {
        oPlan.oFluent := foPlanFluent(oPlan.aRows, oCc, oW2, oOpts, oUi.edFluent.Value)
        oPlan.iFluentOn := oPlan.oFluent.iOn
        oPlan.iFluentOff := oPlan.oFluent.iOff
    } else
        for oRow in oPlan.aRows
            oRow.aFluent := ["off"]
    if (oUi.chkBleach.Value && DirExist(oUi.edBleach.Value)) {
        oPlan.oBleach := foPlanBleach(oPlan.aRows, oCc, oW2, oOpts, oUi.edBleach.Value)
        oPlan.iBleachOn := oPlan.oBleach.iOn
        oPlan.iBleachOff := oPlan.oBleach.iOff
    } else
        for oRow in oPlan.aRows
            oRow.aBleach := ["off"]
    return oPlan
}

; Reads the CCleaner settings that can be converted.
;   psPath - ccleaner.ini.
; Returns {aItems: [{sName, lChecked, lWinapp2}], aExcludes, aIncludes, aCookies, xCustomChecked}.
foReadCCleaner(psPath) {
    global sIncludesEntryName
    oResult := {aItems: [], aExcludes: [], aIncludes: [], aCookies: [], xCustomChecked: ""}
    aExcludes := Map()
    aIncludes := Map()
    sText := FileRead(psPath)
    Loop Parse sText, "`n", "`r" {
        ; Chr(1) marks around the line: AutoHotkey's PCRE throws "execution error -10" when the text
        ; starts with U+DC00-U+DFFF or U+FC00-U+FFFF (e.g. the fullwidth "＜") or ends with U+D800-U+DBFF
        ; or U+F800-U+FBFF, even when it is valid
        sLine := Chr(1) Trim(A_LoopField) Chr(1)
        if RegExMatch(sLine, "i)^\x01\(App\)(.+)=(True|False)\x01$", &oMatch) {
            sName := Trim(oMatch[1])
            lChecked := (StrLower(oMatch[2]) = "true")
            if (sName = "Custom Files and Folders") {
                oResult.xCustomChecked := lChecked
                continue
            }
            oResult.aItems.Push({sName: sName, lChecked: lChecked, lWinapp2: (SubStr(sName, -2) = " *")})
        } else if RegExMatch(sLine, "i)^\x01Exclude(\d+)=(.+)\x01$", &oMatch)
            aExcludes[Integer(oMatch[1])] := oMatch[2]
        else if RegExMatch(sLine, "i)^\x01Include(\d+)=(.+)\x01$", &oMatch)
            aIncludes[Integer(oMatch[1])] := oMatch[2]
        else if RegExMatch(sLine, "i)^\x01CookiesToSave=(.*)\x01$", &oMatch) {
            for sCookie in StrSplit(oMatch[1], "|") {
                sCookie := Trim(sCookie)
                if (SubStr(sCookie, 1, 2) = "*.")   ; "*.site" and ".site" -> "site"
                    sCookie := SubStr(sCookie, 3)
                else if (SubStr(sCookie, 1, 1) = ".")
                    sCookie := SubStr(sCookie, 2)
                if (sCookie != "")
                    oResult.aCookies.Push(sCookie)
            }
        }
    }
    for iNumber, sValue in aExcludes      ; Map enumerates integer keys in ascending order
        oResult.aExcludes.Push(sValue)
    for iNumber, sValue in aIncludes
        oResult.aIncludes.Push(sValue)
    return oResult
}

; Reads a Winapp2-format file.
;   psPath - the file.
; Returns {mEntries: Map(name -> {sName, lDefault, sLangSecRef, sBlock}), aOrder: [names in file order]}.
foReadWinapp2(psPath) {
    oResult := {mEntries: Map(), aOrder: []}
    oResult.mEntries.CaseSense := "Off"
    oCurrent := ""
    aLines := []
    sText := FileRead(psPath)
    Loop Parse sText, "`n", "`r" {
        sLine := A_LoopField
        sMarked := Chr(1) sLine Chr(1)   ; see foReadCCleaner
        if RegExMatch(sMarked, "^\x01\s*\[(.+)\]\s*\x01$", &oMatch) {
            fFinishWinapp2Entry(oCurrent, aLines, oResult)
            oCurrent := {sName: Trim(oMatch[1]), lDefault: true, sLangSecRef: "", sBlock: ""}
            aLines := [sLine]
            continue
        }
        if !IsObject(oCurrent)
            continue
        aLines.Push(sLine)
        if RegExMatch(sMarked, "i)^\x01\s*Default\s*=\s*([^\s\x01]+)", &oMatch)
            oCurrent.lDefault := (StrLower(oMatch[1]) != "false")
        else if RegExMatch(sMarked, "i)^\x01\s*(LangSecRef|Section)\s*=\s*(.+?)\s*\x01$", &oMatch) && oCurrent.sLangSecRef = ""
            oCurrent.sLangSecRef := oMatch[2]
    }
    fFinishWinapp2Entry(oCurrent, aLines, oResult)
    return oResult
}

; Stores a parsed Winapp2 entry, trimming the blank and comment lines at its end
; (they belong to the next entry's heading).
;   poEntry  - the entry, or "" before the first one.
;   paLines  - its lines.
;   poResult - the result of foReadWinapp2.
fFinishWinapp2Entry(poEntry, paLines, poResult) {
    if !IsObject(poEntry)
        return
    while (paLines.Length > 1 && ((sLast := Trim(paLines[paLines.Length], " `t`r`n`v`f")) = "" || SubStr(sLast, 1, 1) = ";"))
        paLines.Pop()
    poEntry.sBlock := fsJoin(paLines, "`r`n")
    if !poResult.mEntries.Has(poEntry.sName)
        poResult.aOrder.Push(poEntry.sName)
    poResult.mEntries[poEntry.sName] := poEntry
}

; Parses "<key>=<targets>" lines into a Map (case-insensitive keys).
;   psTable - the table text.
; Returns Map(key -> {aTargets, lApprox}).
fmParseTable(psTable) {
    mTable := Map()
    mTable.CaseSense := "Off"
    Loop Parse psTable, "`n", "`r" {
        if !RegExMatch(A_LoopField, "^\s*(.+?)=(.*)$", &oMatch)
            continue
        sTargets := Trim(oMatch[2])
        lApprox := (SubStr(sTargets, 1, 1) = "~")
        if lApprox
            sTargets := SubStr(sTargets, 2)
        aTargets := []
        for sTarget in StrSplit(sTargets, "|")
            if (Trim(sTarget) != "")
                aTargets.Push(Trim(sTarget))
        mTable[Trim(oMatch[1])] := {aTargets: aTargets, lApprox: lApprox}
    }
    return mTable
}

; Finds the targets of a native CCleaner item for one target program.
;   psName   - CCleaner item name.
;   psTarget - "fluent" or "bleach".
; Returns {aTargets, lApprox, lKnown} (lKnown false when the item is not in any table).
foNativeTargets(psName, psTarget) {
    global aBrowserPrefixes, mBrowserSuffixes, sNativeMapFluent, sNativeMapBleach
    static mTables := Map()
    if !mTables.Has(psTarget)
        mTables[psTarget] := fmParseTable(psTarget = "fluent" ? sNativeMapFluent : sNativeMapBleach)
    for aPrefix in aBrowserPrefixes {
        if (SubStr(psName, 1, StrLen(aPrefix[1])) != aPrefix[1])
            continue
        sSuffix := SubStr(psName, StrLen(aPrefix[1]) + 1)
        sTargetPrefix := (psTarget = "fluent") ? aPrefix[2] : aPrefix[4]
        sFamily := (psTarget = "fluent") ? aPrefix[3] : aPrefix[5]
        if (sTargetPrefix = "" || sFamily = "")
            return {aTargets: [], lApprox: false, lKnown: true}
        sKey := psTarget ":" sFamily
        if !mTables.Has(sKey)
            mTables[sKey] := fmParseTable(mBrowserSuffixes[sKey])
        if !mTables[sKey].Has(sSuffix)
            return {aTargets: [], lApprox: false, lKnown: true}
        oEntry := mTables[sKey][sSuffix]
        aTargets := []
        for sTarget in oEntry.aTargets
            aTargets.Push(psTarget = "fluent" ? sTargetPrefix sTarget : sTargetPrefix "." sTarget)
        return {aTargets: aTargets, lApprox: oEntry.lApprox, lKnown: true}
    }
    if mTables[psTarget].Has(psName) {
        oEntry := mTables[psTarget][psName]
        return {aTargets: oEntry.aTargets.Clone(), lApprox: oEntry.lApprox, lKnown: true}
    }
    return {aTargets: [], lApprox: false, lKnown: false}
}

; Records that a target item is checked or unchecked; checked wins.
;   pmTargets - Map(target -> lChecked).
;   psTarget  - target item.
;   plChecked - its state from this CCleaner item.
fAddTarget(pmTargets, psTarget, plChecked) {
    pmTargets[psTarget] := (pmTargets.Has(psTarget) && pmTargets[psTarget]) || plChecked
}

; Returns true when a CCleaner item name is not a cleaning item.
;   psName - item name.
flIsNotCleaner(psName) {
    global sNotCleaners
    for sName in StrSplit(sNotCleaners, "|")
        if (sName = psName)
            return true
    return false
}

; ---------------------------------------------------------------------------
;  FluentCleaner
; ---------------------------------------------------------------------------

; Returns the settings.json FluentCleaner uses.
;   psDir - FluentCleaner folder.
fsFluentSettingsPath(psDir) {
    sPortable := RTrim(psDir, "\") "\settings.json"
    return FileExist(sPortable) ? sPortable : A_AppData "\FluentCleaner\settings.json"
}

; Returns an entry name as FluentCleaner shows and saves it: without the
; trailing " *" that Winapp2 uses to mark community entries.
;   psName - the name from the [section] header or from ccleaner.ini.
fsFluentName(psName) => RTrim(RTrim(psName, "*"), " `t")

; Works out the FluentCleaner changes and fills the FluentCleaner column.
;   paRows  - plan rows.
;   poCc    - result of foReadCCleaner.
;   poW2    - CCleaner's winapp2.ini (foReadWinapp2).
;   poOpts  - options.
;   psDir   - FluentCleaner folder.
; Returns {sDir, sSettingsPath, oSettings, aSelected, aExclusions, aCookies, aCopied, sIncludesIni, iOn, iOff}.
foPlanFluent(paRows, poCc, poW2, poOpts, psDir) {
    global sFluentCustomWinapp2, sFluentCustomIncludes, sIncludesEntryName
    psDir := RTrim(psDir, "\")
    sSettingsPath := fsFluentSettingsPath(psDir)
    oSettings := cJsonObject()
    if FileExist(sSettingsPath) {
        try oSettings := fxJsonParse(FileRead(sSettingsPath, "UTF-8"))
        catch Error as oError
            throw Error(fsLoc("errJson", oError.Message))
        if !(oSettings is cJsonObject)
            throw Error(fsLoc("errJson", "not an object"))
    }
    ; databases FluentCleaner loads: Winapp2, Winapp3, custom database, Custom\*.ini
    mUniverse := Map()
    mUniverse.CaseSense := "Off"
    aDatabases := []
    if !flJsonFalse(oSettings.Get("EnableWinapp2", "")) {
        if !FileExist(psDir "\Winapp2.ini")
            throw Error(fsLoc("errFluentDb", psDir))
        aDatabases.Push(psDir "\Winapp2.ini")
    }
    if flJsonTrue(oSettings.Get("EnableWinapp3", "")) && FileExist(psDir "\Winapp3.ini")
        aDatabases.Push(psDir "\Winapp3.ini")
    sCustomDb := oSettings.Get("CustomWinapp2Path", "")
    if (sCustomDb is String && sCustomDb != "" && FileExist(fsExpandEnv(sCustomDb)))
        aDatabases.Push(fsExpandEnv(sCustomDb))
    if DirExist(psDir "\Custom")
        Loop Files psDir "\Custom\*.ini" {
            if (StrLower(A_LoopFileExt) != "ini" || A_LoopFileName = sFluentCustomWinapp2 || A_LoopFileName = sFluentCustomIncludes)
                continue                  ; written by this script; rebuilt below
            aDatabases.Push(A_LoopFileFullPath)
        }
    for sDatabase in aDatabases {
        oDb := foReadWinapp2(sDatabase)
        for sName, oEntry in oDb.mEntries
            mUniverse[fsFluentName(sName)] := {sName: fsFluentName(sName), lDefault: oEntry.lDefault}
    }

    mTargets := Map()
    mTargets.CaseSense := "Off"
    aCopied := []
    mCopied := Map()
    mCopied.CaseSense := "Off"
    aExclusions := []
    aCookies := []
    sIncludesIni := ""
    for oRow in paRows {
        if oRow.HasProp("oItem") {
            oItem := oRow.oItem
            if !poOpts.lSelection {
                oRow.aFluent := ["off"]
                continue
            }
            if flIsNotCleaner(oItem.sName) {
                oRow.aFluent := ["notCleaner"]
                continue
            }
            if oItem.lWinapp2 {
                if !poOpts.lWinapp2 {
                    oRow.aFluent := ["skippedWinapp2"]
                    continue
                }
                if mUniverse.Has(fsFluentName(oItem.sName)) {
                    sName := mUniverse[fsFluentName(oItem.sName)].sName
                    fAddTarget(mTargets, sName, oItem.lChecked)
                    oRow.aFluent := sName
                } else if (oItem.lChecked && poOpts.lCopyMissing && poW2.mEntries.Has(oItem.sName)) {
                    oEntry := poW2.mEntries[oItem.sName]
                    if !mCopied.Has(oEntry.sName) {
                        mCopied[oEntry.sName] := true
                        aCopied.Push(oEntry)
                    }
                    fAddTarget(mTargets, fsFluentName(oEntry.sName), true)
                    oRow.aFluent := ["copied", fsFluentName(oEntry.sName)]
                } else if !poW2.mEntries.Has(oItem.sName)
                    oRow.aFluent := ["notInWinapp2"]
                else
                    oRow.aFluent := ["missingDb"]
                continue
            }
            oMap := foNativeTargets(oItem.sName, "fluent")
            if !oMap.lKnown && mUniverse.Has(fsFluentName(oItem.sName))
                oMap := {aTargets: [mUniverse[fsFluentName(oItem.sName)].sName], lApprox: false, lKnown: true}
            if !oMap.aTargets.Length {
                oRow.aFluent := ["none"]
                continue
            }
            aFound := []
            aMissing := []
            for sTarget in oMap.aTargets {
                if mUniverse.Has(fsFluentName(sTarget)) {
                    sName := mUniverse[fsFluentName(sTarget)].sName
                    fAddTarget(mTargets, sName, oItem.lChecked)
                    aFound.Push(sName)
                } else
                    aMissing.Push(sTarget)
            }
            if !aFound.Length
                oRow.aFluent := ["missingTarget", fsJoin(aMissing, ", ")]
            else
                oRow.aFluent := (oMap.lApprox ? "~ " : "") fsJoin(aFound, " + ")
        } else if (oRow.sTypeKey = "typeExclude") {
            if !poOpts.lExcludes {
                oRow.aFluent := ["off"]
                continue
            }
            aRules := fsFluentExclusions(oRow.sRaw)
            for sRule in aRules
                aExclusions.Push(sRule)
            oRow.aFluent := fsJoin(aRules, " `; ")
        } else if (oRow.sTypeKey = "typeInclude") {
            if !poOpts.lIncludes {
                oRow.aFluent := ["off"]
                continue
            }
            sFileKey := fsIncludeToFileKey(oRow.sRaw)
            if (sFileKey = "") {
                oRow.aFluent := ["none"]
                continue
            }
            if (sIncludesIni = "")
                sIncludesIni := "; Written by CCleanerConverter from CCleaner's custom files and folders.`r`n["
                    . sIncludesEntryName "]`r`nSection=CCleaner`r`n"
                    . "Default=" (poCc.xCustomChecked = false ? "False" : "True") "`r`n"
            iKey := 0
            Loop Parse sIncludesIni, "`n", "`r"
                if (SubStr(A_LoopField, 1, 7) = "FileKey")
                    iKey += 1
            sIncludesIni .= "FileKey" (iKey + 1) "=" sFileKey "`r`n"
            fAddTarget(mTargets, fsFluentName(sIncludesEntryName), poCc.xCustomChecked != false)
            oRow.aFluent := fsFluentName(sIncludesEntryName) ": " sFileKey
        } else if (oRow.sTypeKey = "typeCookie") {
            if !poOpts.lCookies {
                oRow.aFluent := ["off"]
                continue
            }
            aCookies.Push(oRow.sRaw)
            oRow.aFluent := oRow.sRaw
        }
    }

    ; final selection
    aSelected := []
    iOn := 0
    iOff := 0
    if poOpts.lSelection {
        mSelected := Map()
        mSelected.CaseSense := "Off"
        if !poOpts.lReplace {
            aSaved := oSettings.Get("SelectedEntries", "")
            lInitialized := flJsonTrue(oSettings.Get("CleanerSelectionInitialized", ""))
            if (lInitialized || (aSaved is Array && aSaved.Length)) {
                if (aSaved is Array)
                    for sName in aSaved
                        if (sName is String)       ; 1.0.3 saved names with " *"; fix them
                            mSelected[fsFluentName(sName)] := fsFluentName(sName)
            } else
                for sName, oEntry in mUniverse
                    if oEntry.lDefault
                        mSelected[oEntry.sName] := oEntry.sName
        }
        for sName, lChecked in mTargets {
            if lChecked {
                mSelected[sName] := sName
                iOn += 1
            } else {
                if mSelected.Has(sName)
                    mSelected.Delete(sName)
                iOff += 1
            }
        }
        for sKey, sName in mSelected
            aSelected.Push(sName)
    }
    return {sDir: psDir, sSettingsPath: sSettingsPath, oSettings: oSettings, aSelected: aSelected,
        aExclusions: aExclusions, aCookies: aCookies, aCopied: aCopied, sIncludesIni: sIncludesIni,
        lSelection: poOpts.lSelection, iOn: iOn, iOff: iOff}
}

; Converts one CCleaner exclusion to FluentCleaner global exclusion rules.
;   psRaw - "TYPE|path|mask|..." from ccleaner.ini.
; Returns an array of rules ("PATH|dir", "PATH|dir|*.log", "FILE|dir|name", "REG|key").
fsFluentExclusions(psRaw) {
    aParts := StrSplit(psRaw, "|")
    sType := StrUpper(Trim(aParts[1]))
    sPath := aParts.Length >= 2 ? Trim(aParts[2]) : ""
    sMask := aParts.Length >= 3 ? Trim(aParts[3]) : ""
    if (sType = "REG")
        return ["REG|" RTrim(sPath, "\")]
    sPath := RTrim(sPath, "\")
    if (sType = "FILE")
        return [sMask = "" ? "FILE|" sPath : "FILE|" sPath "|" sMask]
    if (sMask = "" || sMask = "*" || sMask = "*.*")
        return ["PATH|" sPath]
    aRules := []
    for sOne in StrSplit(sMask, ";")
        if (Trim(sOne) != "")
            aRules.Push("PATH|" sPath "|" Trim(sOne))
    return aRules
}

; Converts one CCleaner include to a Winapp2 FileKey value ("dir|mask[|RECURSE|REMOVESELF]").
;   psRaw - "TYPE|path|mask|option|..." from ccleaner.ini.
; Returns the value, or "" when it cannot be converted.
fsIncludeToFileKey(psRaw) {
    aParts := StrSplit(psRaw, "|")
    sType := StrUpper(Trim(aParts[1]))
    sPath := aParts.Length >= 2 ? RTrim(Trim(aParts[2]), "\") : ""
    sMask := aParts.Length >= 3 ? Trim(aParts[3]) : ""
    sOption := aParts.Length >= 4 ? StrUpper(Trim(aParts[4])) : ""
    if (sPath = "" || sType = "REG")
        return ""
    if (sMask = "" || sMask = "*.*")
        sMask := "*"
    sValue := sPath "|" sMask
    if (sOption = "RECURSE" || sOption = "REMOVESELF")
        sValue .= "|" sOption
    return sValue
}

; Writes the FluentCleaner changes (settings.json and the Custom files).
;   poFluent  - result of foPlanFluent.
;   psStamp   - timestamp for backups.
;   paWritten - receives the written files.
;   paBackups - receives the backup files.
fWriteFluent(poFluent, psStamp, paWritten, paBackups) {
    global sFluentCustomWinapp2, sFluentCustomIncludes, oApp
    oSettings := poFluent.oSettings
    if poFluent.lSelection {
        aSelected := []
        for sName in poFluent.aSelected
            aSelected.Push(sName)
        oSettings.Set("SelectedEntries", aSelected)
        oSettings.Set("CleanerSelectionInitialized", cJsonRaw("true"))
    }
    if poFluent.aExclusions.Length {
        aRules := oSettings.Get("GlobalExclusions", "")
        if !(aRules is Array)
            aRules := []
        for sRule in poFluent.aExclusions
            if !flArrayHasText(aRules, sRule)
                aRules.Push(sRule)
        oSettings.Set("GlobalExclusions", aRules)
        oSettings.Set("GlobalExclusionsEnabled", cJsonRaw("true"))
    }
    if poFluent.aCookies.Length {
        aDomains := oSettings.Get("CookieDomainsToKeep", "")
        if !(aDomains is Array)
            aDomains := []
        for sDomain in poFluent.aCookies
            if !flArrayHasText(aDomains, sDomain)
                aDomains.Push(sDomain)
        oSettings.Set("CookieDomainsToKeep", aDomains)
    }
    sCustomDir := poFluent.sDir "\Custom"
    if poFluent.aCopied.Length {
        sText := "; Written by CCleanerConverter: winapp2.ini entries checked in CCleaner that`r`n"
            . "; FluentCleaner's databases do not have. Copied unchanged.`r`n"
        for oEntry in poFluent.aCopied
            sText .= "`r`n" oEntry.sBlock "`r`n"
        fWriteWithBackup(sCustomDir "\" sFluentCustomWinapp2, sText, "UTF-8", psStamp, paWritten, paBackups)
    } else if (poFluent.lSelection && FileExist(sCustomDir "\" sFluentCustomWinapp2)) {
        ; nothing to copy this time: disable the file of an earlier run the way
        ; FluentCleaner does (rename to .ini.disabled)
        try {
            FileMove(sCustomDir "\" sFluentCustomWinapp2, sCustomDir "\" sFluentCustomWinapp2 ".disabled", true)
            paWritten.Push(sCustomDir "\" sFluentCustomWinapp2 ".disabled")
        } catch Error as oError
            throw Error(fsLoc("errWrite", sCustomDir "\" sFluentCustomWinapp2, oError.Message))
    }
    if (poFluent.sIncludesIni != "")
        fWriteWithBackup(sCustomDir "\" sFluentCustomIncludes, poFluent.sIncludesIni, "UTF-8", psStamp, paWritten, paBackups)
    fWriteWithBackup(poFluent.sSettingsPath, fsJsonStringify(oSettings), "UTF-8-RAW", psStamp, paWritten, paBackups)
    fWriteWithBackup(fsDirOf(poFluent.sSettingsPath) "\CCleanerConverter-report-" psStamp ".tsv", fsGridTsv(), "UTF-8", "", paWritten, paBackups)
}

; ---------------------------------------------------------------------------
;  BleachBit
; ---------------------------------------------------------------------------

; Returns the bleachbit.ini BleachBit uses.
;   psDir - BleachBit folder.
fsBleachIniPath(psDir) {
    sPortable := RTrim(psDir, "\") "\bleachbit.ini"
    return FileExist(sPortable) ? sPortable : A_AppData "\BleachBit\bleachbit.ini"
}

; Turns a winapp2 section name into a BleachBit id (lowercase, non-alphanumeric to "_").
;   psName - the name.
fsBleachId(psName) {
    sId := RegExReplace(Chr(1) StrLower(psName) Chr(1), "[^a-z0-9]", "_")   ; Chr(1) marks: see foReadCCleaner
    sId := RegExReplace(SubStr(sId, 2, StrLen(sId) - 2), "_+", "_")
    return Trim(sId, "_")
}

; Works out the BleachBit tree keys of every entry of a winapp2.ini, as BleachBit does.
;   poW2 - result of foReadWinapp2.
; Returns Map(entry name -> "<cleaner>.<option>"), only for entries with LangSecRef/Section.
fmBleachWinapp2Ids(poW2) {
    static mLangSecRef := Map("3001", "winapp2_internet_explorer", "3005", "winapp2_edge_classic",
        "3006", "winapp2_edge_chromium", "3021", "winapp2_applications", "3022", "winapp2_internet",
        "3023", "winapp2_multimedia", "3024", "winapp2_utilities", "3025", "winapp2_windows",
        "3026", "winapp2_mozilla", "3027", "winapp2_opera", "3028", "winapp2_safari",
        "3029", "winapp2_google_chrome", "3030", "winapp2_thunderbird", "3031", "winapp2_windows_store",
        "3033", "winapp2_vivaldi", "3034", "winapp2_brave", "Games", "winapp2_games")
    mIds := Map()
    mIds.CaseSense := "Off"
    mTaken := Map()
    for sName in poW2.aOrder {
        oEntry := poW2.mEntries[sName]
        if (oEntry.sLangSecRef = "")
            continue
        sCleaner := mLangSecRef.Has(oEntry.sLangSecRef) ? mLangSecRef[oEntry.sLangSecRef] : "winapp2_" fsBleachId(oEntry.sLangSecRef)
        sBase := fsBleachId(oEntry.sName)
        sOption := sBase
        iSuffix := 2
        while mTaken.Has(sCleaner "." sOption) {
            sOption := sBase "__" iSuffix
            iSuffix += 1
        }
        mTaken[sCleaner "." sOption] := true
        mIds[oEntry.sName] := sCleaner "." sOption
    }
    return mIds
}

; Works out the BleachBit changes and fills the BleachBit column.
;   paRows - plan rows.
;   poCc   - result of foReadCCleaner.
;   poW2   - CCleaner's winapp2.ini.
;   poOpts - options.
;   psDir  - BleachBit folder.
; Returns {sIniPath, oIni, mTree, aKeep, aCustom, lCopyWinapp2, sWinapp2Source, sWinapp2Target, iOn, iOff, lSelection, lReplace}.
foPlanBleach(paRows, poCc, poW2, poOpts, psDir) {
    global oUi
    sIniPath := fsBleachIniPath(psDir)
    oIni := FileExist(sIniPath) ? foReadIni(sIniPath) : foNewIni()
    mIds := poOpts.lWinapp2 ? fmBleachWinapp2Ids(poW2) : Map()
    mTree := Map()
    aKeep := []
    aCustom := []
    lUsesWinapp2 := false
    lCustomChecked := (poCc.xCustomChecked != false)
    for oRow in paRows {
        if oRow.HasProp("oItem") {
            oItem := oRow.oItem
            if !poOpts.lSelection {
                oRow.aBleach := ["off"]
                continue
            }
            if flIsNotCleaner(oItem.sName) {
                oRow.aBleach := ["notCleaner"]
                continue
            }
            if oItem.lWinapp2 {
                if !poOpts.lWinapp2 {
                    oRow.aBleach := ["skippedWinapp2"]
                    continue
                }
                if !poW2.mEntries.Has(oItem.sName) {
                    oRow.aBleach := ["notInWinapp2"]
                    continue
                }
                if !mIds.Has(oItem.sName) {
                    oRow.aBleach := ["noLangSecRef"]
                    continue
                }
                lUsesWinapp2 := true
                fAddTarget(mTree, mIds[oItem.sName], oItem.lChecked)
                oRow.aBleach := mIds[oItem.sName]
                continue
            }
            oMap := foNativeTargets(oItem.sName, "bleach")
            if !oMap.aTargets.Length {
                oRow.aBleach := ["none"]
                continue
            }
            for sTarget in oMap.aTargets
                fAddTarget(mTree, sTarget, oItem.lChecked)
            oRow.aBleach := (oMap.lApprox ? "~ " : "") fsJoin(oMap.aTargets, " + ")
        } else if (oRow.sTypeKey = "typeExclude") {
            if !poOpts.lExcludes {
                oRow.aBleach := ["off"]
                continue
            }
            oResult := foBleachPaths(oRow.sRaw)
            if (oResult.sError != "") {
                oRow.aBleach := [oResult.sError]
                continue
            }
            for aPath in oResult.aPaths
                aKeep.Push(aPath)
            oRow.aBleach := ["pathsCount", oResult.aPaths.Length, fsPathsText(oResult.aPaths)]
        } else if (oRow.sTypeKey = "typeInclude") {
            if !poOpts.lIncludes {
                oRow.aBleach := ["off"]
                continue
            }
            oResult := foBleachPaths(oRow.sRaw)
            if (oResult.sError != "") {
                oRow.aBleach := [oResult.sError]
                continue
            }
            for aPath in oResult.aPaths
                aCustom.Push(aPath)
            if oResult.aPaths.Length
                fAddTarget(mTree, "system.custom", lCustomChecked)
            oRow.aBleach := ["pathsCount", oResult.aPaths.Length, fsPathsText(oResult.aPaths)]
        } else if (oRow.sTypeKey = "typeCookie")
            oRow.aBleach := poOpts.lCookies ? ["noCookieList"] : ["off"]
    }
    iOn := 0
    iOff := 0
    for sKey, lChecked in mTree
        lChecked ? (iOn += 1) : (iOff += 1)
    sOptionsDir := fsDirOf(sIniPath)
    return {sIniPath: sIniPath, oIni: oIni, mTree: mTree, aKeep: aKeep, aCustom: aCustom,
        lCopyWinapp2: lUsesWinapp2, sWinapp2Source: oUi.edWinapp2.Value,
        sWinapp2Target: sOptionsDir "\cleaners\winapp2.ini",
        iOn: iOn, iOff: iOff, lSelection: poOpts.lSelection, lReplace: poOpts.lReplace}
}

; Short text for a list of [type, path] pairs.
;   paPaths - the pairs.
fsPathsText(paPaths) {
    aTexts := []
    for aPath in paPaths
        aTexts.Push(aPath[2])
    return fsJoin(aTexts, " `; ")
}

; Converts a CCleaner exclude / include to BleachBit [type, path] pairs ("file" / "folder").
; Wildcards in the path are expanded to what exists now.
;   psRaw - "TYPE|path|mask|..." from ccleaner.ini.
; Returns {aPaths, sError} (sError is a string key when it cannot be converted).
foBleachPaths(psRaw) {
    aParts := StrSplit(psRaw, "|")
    sType := StrUpper(Trim(aParts[1]))
    sPath := aParts.Length >= 2 ? RTrim(Trim(aParts[2]), "\") : ""
    sMask := aParts.Length >= 3 ? Trim(aParts[3]) : ""
    if (sType = "REG")
        return {aPaths: [], sError: "regUnsupported"}
    aPaths := []
    if (sType = "FILE") {
        sFull := (sMask = "") ? sPath : sPath "\" sMask
        for sFound in fasExpandWildPath(sFull)
            if !InStr(FileExist(sFound), "D")
                aPaths.Push(["file", sFound])
    } else {
        if !(sMask = "" || sMask = "*" || sMask = "*.*")
            return {aPaths: [], sError: "maskUnsupported"}
        for sFound in fasExpandWildPath(sPath)
            if InStr(FileExist(sFound), "D")
                aPaths.Push(["folder", sFound])
    }
    if !aPaths.Length
        return {aPaths: [], sError: "noMatchNow"}
    return {aPaths: aPaths, sError: ""}
}

; Expands environment variables and wildcards (in any part) of a path to the
; existing files and folders.
;   psPath - the path.
; Returns an array of paths.
fasExpandWildPath(psPath) {
    psPath := fsExpandEnv(psPath)
    if !(InStr(psPath, "*") || InStr(psPath, "?"))
        return FileExist(psPath) ? [psPath] : []
    aParts := StrSplit(psPath, "\")
    aCurrent := [aParts[1]]
    Loop aParts.Length - 1 {
        sPart := aParts[A_Index + 1]
        lLast := (A_Index = aParts.Length - 1)
        aNext := []
        for sBase in aCurrent {
            if (InStr(sPart, "*") || InStr(sPart, "?")) {
                Loop Files sBase "\" sPart, (lLast ? "FD" : "D")
                    aNext.Push(A_LoopFileFullPath)
            } else if (lLast ? FileExist(sBase "\" sPart) : DirExist(sBase "\" sPart))
                aNext.Push(sBase "\" sPart)
        }
        aCurrent := aNext
        if !aCurrent.Length
            break
    }
    return aCurrent
}

; Writes the BleachBit changes (bleachbit.ini and cleaners\winapp2.ini).
;   poBleach  - result of foPlanBleach.
;   psStamp   - timestamp for backups.
;   paWritten - receives the written files.
;   paBackups - receives the backup files.
fWriteBleach(poBleach, psStamp, paWritten, paBackups) {
    oIni := poBleach.oIni
    if poBleach.lSelection {
        oTree := foIniSection(oIni, "tree")
        if poBleach.lReplace {
            oTree.aKeys := []
            oTree.mValues := Map()
        }
        mParents := Map()
        for sKey, lChecked in poBleach.mTree {
            if lChecked
                fIniSet(oTree, sKey, "True")
            else
                fIniDelete(oTree, sKey)
            mParents[StrSplit(sKey, ".")[1]] := true
        }
        ; a cleaner is checked when any of its options is checked
        for sParent in mParents {
            lAny := false
            for sKey in oTree.aKeys
                if (SubStr(sKey, 1, StrLen(sParent) + 1) = sParent "." && oTree.mValues[sKey] = "True")
                    lAny := true
            if lAny
                fIniSet(oTree, sParent, "True")
            else
                fIniDelete(oTree, sParent)
        }
    }
    if poBleach.aKeep.Length
        fIniAddPaths(foIniSection(oIni, "whitelist/paths"), poBleach.aKeep)
    if poBleach.aCustom.Length
        fIniAddPaths(foIniSection(oIni, "custom/paths"), poBleach.aCustom)
    if (poBleach.lCopyWinapp2 && FileExist(poBleach.sWinapp2Source)) {
        fCopyWithBackup(poBleach.sWinapp2Source, poBleach.sWinapp2Target, psStamp, paWritten, paBackups)
    }
    fWriteWithBackup(poBleach.sIniPath, fsIniText(oIni), "UTF-8", psStamp, paWritten, paBackups)
    fWriteWithBackup(fsDirOf(poBleach.sIniPath) "\CCleanerConverter-report-" psStamp ".tsv", fsGridTsv(), "UTF-8", "", paWritten, paBackups)
}

; Adds [type, path] pairs to a BleachBit paths section, skipping duplicates and
; renumbering it (0_type, 0_path, 1_type...).
;   poSection - the section.
;   paPaths   - the pairs to add.
fIniAddPaths(poSection, paPaths) {
    aAll := []
    iIndex := 0
    while poSection.mValues.Has(iIndex "_path") {
        aAll.Push([poSection.mValues.Has(iIndex "_type") ? poSection.mValues[iIndex "_type"] : "file", poSection.mValues[iIndex "_path"]])
        iIndex += 1
    }
    for aPath in paPaths {
        lFound := false
        for aOld in aAll
            if (StrLower(aOld[2]) = StrLower(aPath[2]))
                lFound := true
        if !lFound
            aAll.Push(aPath)
    }
    poSection.aKeys := []
    poSection.mValues := Map()
    for iNumber, aPath in aAll {
        fIniSet(poSection, (iNumber - 1) "_type", aPath[1])
        fIniSet(poSection, (iNumber - 1) "_path", aPath[2])
    }
}

; ---------------------------------------------------------------------------
;  INI model (BleachBit, ConfigParser style "key = value")
; ---------------------------------------------------------------------------

; Returns an empty INI model with a [bleachbit] section.
foNewIni() {
    oIni := {aSections: []}
    foIniSection(oIni, "bleachbit")
    return oIni
}

; Reads an INI file into {aSections: [{sName, aKeys, mValues}]}, keeping the order.
;   psPath - the file.
foReadIni(psPath) {
    oIni := {aSections: []}
    oSection := ""
    sText := FileRead(psPath, "UTF-8")
    Loop Parse sText, "`n", "`r" {
        sLine := Trim(A_LoopField)
        if (sLine = "" || SubStr(sLine, 1, 1) = ";" || SubStr(sLine, 1, 1) = "#")
            continue
        sLine := Chr(1) sLine Chr(1)   ; see foReadCCleaner
        if RegExMatch(sLine, "^\x01\[(.+)\]\x01$", &oMatch) {
            oSection := foIniSection(oIni, oMatch[1])
            continue
        }
        if IsObject(oSection) && RegExMatch(sLine, "^\x01([^=:]+?)\s*[=:]\s*(.*)\x01$", &oMatch)
            fIniSet(oSection, oMatch[1], oMatch[2])
    }
    return oIni
}

; Returns a section of an INI model, creating it when missing.
;   poIni  - the model.
;   psName - section name.
foIniSection(poIni, psName) {
    for oSection in poIni.aSections
        if (oSection.sName = psName)
            return oSection
    oSection := {sName: psName, aKeys: [], mValues: Map()}
    poIni.aSections.Push(oSection)
    return oSection
}

; Sets a key of an INI section (keys are case-sensitive, as BleachBit reads them).
;   poSection - the section.
;   psKey     - the key.
;   psValue   - the value.
fIniSet(poSection, psKey, psValue) {
    if !poSection.mValues.Has(psKey)
        poSection.aKeys.Push(psKey)
    poSection.mValues[psKey] := psValue
}

; Removes a key from an INI section.
;   poSection - the section.
;   psKey     - the key.
fIniDelete(poSection, psKey) {
    if !poSection.mValues.Has(psKey)
        return
    poSection.mValues.Delete(psKey)
    for iIndex, sKey in poSection.aKeys
        if (sKey == psKey) {
            poSection.aKeys.RemoveAt(iIndex)
            break
        }
}

; Returns the text of an INI model.
;   poIni - the model.
fsIniText(poIni) {
    sOut := ""
    for oSection in poIni.aSections {
        sOut .= "[" oSection.sName "]`n"
        for sKey in oSection.aKeys
            sOut .= sKey " = " oSection.mValues[sKey] "`n"
        sOut .= "`n"
    }
    return sOut
}

; ---------------------------------------------------------------------------
;  JSON (keeps key order and the exact text of numbers / true / false / null)
; ---------------------------------------------------------------------------

; A JSON literal kept as text (number, true, false, null).
class cJsonRaw {
    __New(psText) {
        this.sText := psText
    }
}

; A JSON object that keeps its key order; keys are compared case-insensitively,
; as FluentCleaner reads them.
class cJsonObject {
    __New() {
        this.aKeys := []
        this.mValues := Map()
        this.mValues.CaseSense := "Off"
    }
    ; Returns true when the key exists.
    Has(psKey) => this.mValues.Has(psKey)
    ; Returns the value of a key, or pxDefault.
    Get(psKey, pxDefault := "") => this.mValues.Has(psKey) ? this.mValues[psKey] : pxDefault
    ; Sets a key, keeping its position when it exists.
    Set(psKey, pxValue) {
        if !this.mValues.Has(psKey)
            this.aKeys.Push(psKey)
        this.mValues[psKey] := pxValue
    }
}

; Returns true for a JSON true literal.
;   pxValue - the value.
flJsonTrue(pxValue) => (pxValue is cJsonRaw) && pxValue.sText = "true"

; Returns true for a JSON false literal.
;   pxValue - the value.
flJsonFalse(pxValue) => (pxValue is cJsonRaw) && pxValue.sText = "false"

; Parses JSON text.
;   psText - the text.
; Returns cJsonObject / Array / String / cJsonRaw.
fxJsonParse(psText) {
    if (SubStr(psText, 1, 1) = Chr(0xFEFF))
        psText := SubStr(psText, 2)
    iPos := 1
    xValue := fxJsonValue(psText, &iPos)
    fJsonSkipSpace(psText, &iPos)
    if (iPos <= StrLen(psText))
        throw Error("Unexpected text at position " iPos)
    return xValue
}

; Skips white space.
;   psText - JSON text.
;   piPos  - position (updated).
fJsonSkipSpace(psText, &piPos) {
    if RegExMatch(psText, "\G[ \t\r\n]+", &oMatch, piPos)
        piPos += oMatch.Len
}

; Parses one JSON value at the position.
;   psText - JSON text.
;   piPos  - position (updated).
fxJsonValue(psText, &piPos) {
    fJsonSkipSpace(psText, &piPos)
    sChar := SubStr(psText, piPos, 1)
    if (sChar = "{") {
        oObject := cJsonObject()
        piPos += 1
        fJsonSkipSpace(psText, &piPos)
        if (SubStr(psText, piPos, 1) = "}") {
            piPos += 1
            return oObject
        }
        Loop {
            fJsonSkipSpace(psText, &piPos)
            if (SubStr(psText, piPos, 1) != '"')
                throw Error("Expected a key at position " piPos)
            sKey := fsJsonString(psText, &piPos)
            fJsonSkipSpace(psText, &piPos)
            if (SubStr(psText, piPos, 1) != ":")
                throw Error("Expected ':' at position " piPos)
            piPos += 1
            oObject.Set(sKey, fxJsonValue(psText, &piPos))
            fJsonSkipSpace(psText, &piPos)
            sChar := SubStr(psText, piPos, 1)
            piPos += 1
            if (sChar = "}")
                return oObject
            if (sChar != ",")
                throw Error("Expected ',' or '}' at position " (piPos - 1))
        }
    }
    if (sChar = "[") {
        aArray := []
        piPos += 1
        fJsonSkipSpace(psText, &piPos)
        if (SubStr(psText, piPos, 1) = "]") {
            piPos += 1
            return aArray
        }
        Loop {
            aArray.Push(fxJsonValue(psText, &piPos))
            fJsonSkipSpace(psText, &piPos)
            sChar := SubStr(psText, piPos, 1)
            piPos += 1
            if (sChar = "]")
                return aArray
            if (sChar != ",")
                throw Error("Expected ',' or ']' at position " (piPos - 1))
        }
    }
    if (sChar = '"')
        return fsJsonString(psText, &piPos)
    if RegExMatch(psText, "\G(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|true|false|null)", &oMatch, piPos) {
        piPos += oMatch.Len
        return cJsonRaw(oMatch[1])
    }
    throw Error("Unexpected character at position " piPos)
}

; Parses a JSON string at the position (which is on the opening quote).
;   psText - JSON text.
;   piPos  - position (updated past the closing quote).
fsJsonString(psText, &piPos) {
    sOut := ""
    piPos += 1
    Loop {
        if RegExMatch(psText, '\G[^"\\]+', &oMatch, piPos) {
            sOut .= oMatch[0]
            piPos += oMatch.Len
        }
        sChar := SubStr(psText, piPos, 1)
        if (sChar = "")
            throw Error("Unterminated string")
        piPos += 1
        if (sChar = '"')
            return sOut
        sEscape := SubStr(psText, piPos, 1)
        piPos += 1
        switch sEscape, true {
            case '"': sOut .= '"'
            case "\": sOut .= "\"
            case "/": sOut .= "/"
            case "b": sOut .= "`b"
            case "f": sOut .= "`f"
            case "n": sOut .= "`n"
            case "r": sOut .= "`r"
            case "t": sOut .= "`t"
            case "u":
                iCode := Integer("0x" SubStr(psText, piPos, 4))
                piPos += 4
                if (iCode >= 0xD800 && iCode <= 0xDBFF && SubStr(psText, piPos, 2) = "\u") {
                    iLow := Integer("0x" SubStr(psText, piPos + 2, 4))
                    if (iLow >= 0xDC00 && iLow <= 0xDFFF) {
                        iCode := 0x10000 + ((iCode - 0xD800) << 10) + (iLow - 0xDC00)
                        piPos += 6
                    }
                }
                sOut .= Chr(iCode)
            default:
                throw Error("Bad escape at position " (piPos - 1))
        }
    }
}

; Returns a value as indented JSON text.
;   pxValue  - the value.
;   psIndent - current indentation.
fsJsonStringify(pxValue, psIndent := "") {
    sNext := psIndent "  "
    if (pxValue is cJsonObject) {
        if !pxValue.aKeys.Length
            return "{}"
        sOut := "{"
        for iIndex, sKey in pxValue.aKeys
            sOut .= (iIndex > 1 ? "," : "") "`r`n" sNext fsJsonQuote(sKey) ": " fsJsonStringify(pxValue.mValues[sKey], sNext)
        return sOut "`r`n" psIndent "}"
    }
    if (pxValue is Array) {
        if !pxValue.Length
            return "[]"
        sOut := "["
        for iIndex, xItem in pxValue
            sOut .= (iIndex > 1 ? "," : "") "`r`n" sNext fsJsonStringify(xItem, sNext)
        return sOut "`r`n" psIndent "]"
    }
    if (pxValue is cJsonRaw)
        return pxValue.sText
    if (pxValue is Number)
        return String(pxValue)
    return fsJsonQuote(pxValue)
}

; Returns a string as a JSON string literal.
;   psText - the string.
fsJsonQuote(psText) {
    sOut := StrReplace(psText, "\", "\\")
    sOut := StrReplace(sOut, '"', '\"')
    sOut := StrReplace(sOut, "`r", "\r")
    sOut := StrReplace(sOut, "`n", "\n")
    sOut := StrReplace(sOut, "`t", "\t")
    Loop 31   ; other control characters, without RegEx (the text may be a name: see foReadCCleaner)
        sOut := StrReplace(sOut, Chr(A_Index), Format("\u{:04x}", A_Index))
    return '"' sOut '"'
}

; ---------------------------------------------------------------------------
;  Small helpers
; ---------------------------------------------------------------------------

; Writes a text file, backing up an existing one first as <file>.bak-<stamp>.
;   psPath     - the file.
;   psText     - the content.
;   psEncoding - FileOpen encoding.
;   psStamp    - timestamp for the backup; "" = no backup.
;   paWritten  - receives the file.
;   paBackups  - receives the backup.
fWriteWithBackup(psPath, psText, psEncoding, psStamp, paWritten, paBackups) {
    try {
        sDir := fsDirOf(psPath)
        if !DirExist(sDir)
            DirCreate(sDir)
        if (psStamp != "" && FileExist(psPath)) {
            FileCopy(psPath, psPath ".bak-" psStamp, true)
            paBackups.Push(psPath ".bak-" psStamp)
        }
        fWriteText(psPath, psText, psEncoding)
    } catch Error as oError
        throw Error(fsLoc("errWrite", psPath, oError.Message))
    paWritten.Push(psPath)
}

; Copies a file over another, backing up the existing one first as <file>.bak-<stamp>.
;   psSource  - the file to copy.
;   psTarget  - the destination file.
;   psStamp   - timestamp for the backup.
;   paWritten - receives the destination.
;   paBackups - receives the backup.
fCopyWithBackup(psSource, psTarget, psStamp, paWritten, paBackups) {
    try {
        sDir := fsDirOf(psTarget)
        if !DirExist(sDir)
            DirCreate(sDir)
        if FileExist(psTarget) {
            FileCopy(psTarget, psTarget ".bak-" psStamp, true)
            paBackups.Push(psTarget ".bak-" psStamp)
        }
        FileCopy(psSource, psTarget, true)
    } catch Error as oError
        throw Error(fsLoc("errWrite", psTarget, oError.Message))
    paWritten.Push(psTarget)
}

; Writes a text file, replacing it.
;   psPath     - the file.
;   psText     - the content.
;   psEncoding - FileOpen encoding.
fWriteText(psPath, psText, psEncoding) {
    oFile := FileOpen(psPath, "w", psEncoding)
    if !oFile
        throw Error("FileOpen failed (" A_LastError ")")
    oFile.Write(psText)
    oFile.Close()
}

; Returns the folder of a path ("" when none).
;   psPath - the path.
fsDirOf(psPath) {
    SplitPath(psPath, , &sDir)
    return sDir
}

; Expands %variables% in a path.
;   psPath - the path.
fsExpandEnv(psPath) {
    if !InStr(psPath, "%")
        return psPath
    iChars := DllCall("ExpandEnvironmentStringsW", "Str", psPath, "Ptr", 0, "UInt", 0, "UInt")
    oBuffer := Buffer(iChars * 2)
    DllCall("ExpandEnvironmentStringsW", "Str", psPath, "Ptr", oBuffer, "UInt", iChars, "UInt")
    return StrGet(oBuffer)
}

; Joins array items with a separator.
;   paItems     - the items.
;   psSeparator - the separator.
fsJoin(paItems, psSeparator) {
    sOut := ""
    for iIndex, xItem in paItems
        sOut .= (iIndex > 1 ? psSeparator : "") xItem
    return sOut
}

; Returns true when an array has a string, ignoring case.
;   paItems - the array.
;   psText  - the string.
flArrayHasText(paItems, psText) {
    for xItem in paItems
        if (xItem is String && xItem = psText)
            return true
    return false
}
