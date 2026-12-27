#Requires AutoHotkey v2.0 64-bit
#SingleInstance Off
#NoTrayIcon   ; no tray icon: the script only works through its main window
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon ChecksumSidecars.ico
; =============================================================================
;  ChecksumSidecars — finds checksum files in a folder tree, compares the modified
;  date of each sidecar with the file it refers to, re-checks the listed hashes and
;  exports single entries of multi-file checksum lists as independent sidecars.
;
;  Version 1.1.9 — 2026-12-24
;    1.1.9: understands the sidecars of ArchiveRepacker 1.4.19, which keep a
;           reference to the original archive (a comment on the first line and
;           a normal entry with its hash and name). Such a file is still a
;           sidecar of the recompressed archive (dates aligned as before), and
;           the original gets its own row, type "Original (recompressed)":
;           * not in the folder (the usual case): hidden like any missing file,
;             and "Original, not in the folder" with "Show missing files";
;           * downloaded again: listed (with "Show list entries"), and "Verify
;             hashes" tells whether it is the same file.
;    1.1.8: the window repaints itself (frame and every control) a moment
;           after each resize, maximize or restore, and once after it first
;           shows: buttons and labels no longer keep leftover fragments of
;           what was there before (seen mostly over Remote Desktop). Only
;           this window is repainted, never the whole screen.
;    1.1.7: "Start search" now aligns the dates of the sidecars it finds, with
;           no question (new check box "Align sidecar dates on search", on by
;           default): a sidecar (single entry, file in the same folder) whose
;           creation or modified date differs from its file's gets both dates
;           of the file. Only sidecars whose file passes the size filter and
;           the filter rules; list files (several entries) are never touched.
;           The grid shows "Dates aligned on search" on those rows and the
;           status bar counts them (and any failure, also listed at the end).
;           Folder picker ("..."), as in TimestampSync 1.18.3: the field's
;           folder opens selected and scrolled into view (not expanded); a
;           folder that no longer exists opens at its nearest existing parent;
;           an empty field opens at "This PC", expanded to show the drives.
;    1.1.6: the size-unit and number-format selectors left their own strip at
;           the top of the window and joined the footer, beside the language
;           selector, as in the other scripts. From right to left: language,
;           number format, size units; no labels (the items say what they
;           are: "Binary: KiB, MiB, GiB", "1.234,56 (EU)"...). Everything
;           above the grid moved up one strip, so the grid is taller.
;           Minimum window width 1440 so the footer fits.
;    1.1.5: always compiled on the AutoHotkey v2 Unicode 64-bit base:
;           ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;           own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;           default base can stay on a v1 base for v1 scripts; no need to
;           change it in the Ahk2Exe window before compiling this one.
;    1.1.4: an include anchored to the searched folder (starting with \ or /,
;           or with \ in the middle) now also limits the search: a subfolder
;           is entered only when an include can match inside it, so \_2026*\
;           searches the first-level folders starting with _2026 (and all
;           their contents) without walking the other folders looking for
;           _2026* deeper down. The grid was already right (the rule never
;           matched deeper levels), but the search visited the whole tree.
;           Includes that match names at any level (*.mkv, photos\) or use
;           ** still search everything. Widening an anchored include now
;           needs a new search (like removing a folder exclusion).
;    1.1.3: the version in the status bar showed only "1.": the size grip
;           covered the end of the right-aligned text. The status bar now has
;           three parts: messages, the version (whole, right-aligned) and an
;           empty part under the size grip.
;    1.1.2: own icon, ChecksumSidecars.ico (a file and its sidecar with a green
;           check): window icon when the .ico is next to the script, embedded by
;           Ahk2Exe when compiling (;@Ahk2Exe-SetMainIcon); drawn by
;           archive/make_icon.py. Script version (number only) right-aligned in
;           the status bar: over it, a tooltip with name, version and date; a
;           click on it copies that text (only over the text, never over the
;           size grip). The language selector moved to the bottom-right corner
;           (end of the bottom button row), without the "Language / Idioma"
;           label.
;
;  Command line:
;    ChecksumSidecars.ahk [folder]
;    Dropping a folder (or a file, meaning its folder) onto the window or the script
;    icon fills the folder field.
;
;  Workflow:
;    1. Choose a folder (field, "..." button, drag and drop) and press "Start search".
;       With "Align sidecar dates on search" (on by default), every sidecar whose
;       file passes the size filter and the rules gets the file's creation and
;       modified dates during the search, without a question.
;    2. The grid lists every entry of every checksum file found:
;       * Sidecar: a checksum file with a single entry whose file is in the same
;         folder (e.g. movie.mkv.sha256, or a bare hash in movie.mkv.md5). The grid
;         shows the modified date of both and the difference (checksum − file).
;         An ArchiveRepacker sidecar also has a row for the original archive.
;       * List: a checksum file with several entries (or one entry in another
;         folder); each entry is a row.
;       * No checksum (optional): a file that no checksum file refers to.
;    3. Check rows and use the buttons: "Verify hashes" (sidecars and lists),
;       "Copy mod. date to sidecars" (sidecars: the file's modified date is written
;       to its sidecar) and "Export sidecars..." (list entries and files without
;       checksum: a new, independent sidecar next to each file, holding only its line).
;
;  Features:
;    Algorithms and checksum files
;    * Searched extensions: .sfv (CRC-32), .md5 (MD5), .sha1 (SHA-1), .sha256 (SHA-256),
;      .sha512 (SHA-512), .sha3-256 (SHA3-256), .sha3-512 (SHA3-512), .blake3 (BLAKE3),
;      .xxh3 (XXH3-64) and .xxh128 (XXH3-128), any case.
;    * Line formats: GNU/coreutils ("hash  name", "hash *name", "\" escapes, the
;      "XXH3_" prefix of xxhsum), BSD tag ("SHA256 (name) = hash", which overrides the
;      extension), SFV ("name crc32") and a bare hash (sidecar of the file named like
;      the checksum file without its extension). Comments (# ;) and blank lines are
;      skipped; files over 64 MiB are not read. UTF-8 (with or without BOM), UTF-16 LE
;      with BOM and ANSI text are accepted.
;    * Paths inside lists may be relative (with \ or /, "..") or absolute; an absolute
;      path that no longer exists is looked up in the checksum file's folder.
;    * Hashes are computed with CNG (MD5, SHA-1, SHA-256, SHA-512), ntdll (CRC-32) and
;      an embedded block of x64 machine code (BLAKE3, XXH3-64, XXH3-128, SHA3-256,
;      SHA3-512), written for this script from the published specifications; its C
;      source and build script are in the "src" folder next to this script.
;
;    Search and filters
;    * Recursive search (optional), using \\?\ long paths; folder symlinks and junctions
;      are not followed (no cycles), cloud folders (OneDrive...) are.
;    * Filter box, one rule per line: plain lines include, lines starting with - or !
;      exclude; names (*.mkv), paths relative to the folder (\2024\, docs\*.iso) and
;      folders (trailing \); wildcards * ? **. A row is shown when its file or its
;      checksum file matches an include (if there is any) and neither matches an
;      exclude. Folder exclusions are also skipped while searching; every other change
;      applies to the grid at once. The box starts with the exclusions
;      -System Volume Information\ and -$RECYCLE.BIN\ (system folders of every volume),
;      which can be removed or edited.
;    * Grid context menu: include/exclude the row's file name, extension or folder,
;      or the checksum file's name, extension or folder; copy paths and the listed
;      hash; show in Explorer; open the checksum file in Notepad.
;    * Size filter "List only referenced files sized" with inclusive min/max fields,
;      as in TimestampSync: bytes or k, m, g, t, p (binary or SI multiples), "▲"/"▼"
;      move the value one multiple up/down keeping the exact size (only to whole
;      numbers, exact tenths or quarters), "⇄" moves the only filled value to the other
;      field; thousands separators only while the field is not being edited. Rows whose
;      file is missing always pass.
;    * "Show sidecars" / "Show list entries" check boxes.
;    * "Show files without checksum" (off by default): when it is on during a search, every
;      other file found is listed too, and the files that no checksum entry refers to are
;      shown as "No checksum" rows (filters and size range apply to them as well). Turning it
;      on after a search asks for a new search.
;    * "Show missing files" (off by default): entries whose referenced file does not exist.
;    * "Show sidecars with equal dates" (on by default): when off, only sidecars whose date
;      differs from their file's are shown.
;
;    Actions
;    * Verify hashes of the checked rows, smallest file first, each file read only once
;      per algorithm; progress "file X of Y" with hash % and Cancel. Online-only files
;      (OneDrive/Dropbox/Google Drive placeholders) are skipped unless "Verify
;      online-only files" is checked (reading them downloads them).
;    * Copy the file's modified date to the checked sidecars (only the sidecar's
;      modified date changes; the file is read again first). The result is read back
;      and any remaining difference is shown.
;    * Export the checked list entries and files without checksum as independent sidecars
;      named <file>.<algorithm extension>, UTF-8 without BOM. A dialog asks whether list
;      entries keep the algorithm and hash of their list (line format and line ending of
;      the list) or get a new hash computed with a chosen algorithm (optionally verifying
;      the listed hash in the same read; entries that differ are not exported). Files
;      without checksum always get a new hash with the chosen algorithm. New hashes are
;      written as "hash  name" (CRC-32 as SFV "name HASH", XXH3-64 as "XXH3_hash  name").
;      Hashing goes smallest file first, with progress and Cancel; online-only files are
;      skipped unless "Verify online-only files" is checked. Existing files are never
;      overwritten (an existing sidecar with the same hash is reported as such); entries
;      whose verification failed are not exported. Optionally the new sidecar gets the
;      file's modified date. The new sidecars are added to the grid.
;    * Every change asks for confirmation first.
;
;    AutoHotkey PCRE workaround (1.1.1)
;    * AutoHotkey's PCRE throws "execution error -10" on valid text that starts with
;      U+DC00-U+DFFF or U+FC00-U+FFFF (e.g. the fullwidth "＜" U+FF1C, even U+FFFD) or
;      ends with U+D800-U+DBFF or U+F800-U+FBFF. Names, paths, checksum lines and typed
;      text are therefore handled without RegEx, wrapped in Chr(1) marks or checked with
;      flRegExSafe first; filter rules fall back to a built-in wildcard matcher.
;
;    Interface
;    * English or Portuguese (selector at the bottom-right corner); always starts in English.
;    * Sizes in binary (KiB, default) or SI (kB) multiples; numbers in EU/global
;      (1.234,56, default) or US (1,234.56) format. Both selectors sit in the footer,
;      left of the language selector (right to left: language, number format, units).
;    * Folder field with Windows autocomplete; the "..." button opens the folder tree
;      rooted at the desktop with the field's folder selected and scrolled into view
;      (not expanded), or its closest existing parent; an empty field opens at
;      "This PC", expanded.
;    * Grid with check boxes, alternating row background, columns fitted to their
;      content, size and Δ columns sorted numerically; buttons enabled only when they
;      can act; every control except Cancel disabled while working; modal dialogs.
;
;  Naming convention (type-prefixed camelCase, as in TimestampSync):
;    variables <type><Name>, functions f<returnType><Name>() (f<Name>() returns nothing),
;    parameters p<type><Name>; types: s string, i integer, f float, l logical, a array,
;    o object (Map/Buffer/GUI/Func included), h handle/pointer, w window handle, x mixed,
;    t timestamp (here FILETIME integers, hence names like tModifiedFiletime).
;    GUI control names (edFolder, btnStart, lv...) are the exception.
; =============================================================================

sAppName := "ChecksumSidecars"
sAppVersion := "1.1.9"        ; keep in step with the "Version" line of the header
sAppDate := "2026-12-24"
; First words of the comment line that keeps the original archives of a recompressed one (written by ArchiveRepacker).
sOriginalMark := "; Original before ArchiveRepacker: "

; ----------------------------------------------------------------------------- UI texts [English, Portuguese]
oStrings := Map(
    "appTitle", ["ChecksumSidecars — checksum sidecar checker", "ChecksumSidecars — verificador de sidecars de checksum"],
    "lblFolder", ["Folder:", "Pasta:"],
    "pickFolder", ["Select the folder to search", "Selecione a pasta a varrer"],
    "chkRecurse", ["Include subfolders", "Incluir subpastas"],
    "btnStart", ["Start search", "Iniciar busca"],
    "versionCopied", ["copied", "copiado"],
    "btnCancel", ["Cancel", "Cancelar"],
    "unitsBinary", ["Binary: KiB, MiB, GiB", "Binário: KiB, MiB, GiB"],
    "unitsSI", ["SI: kB, MB, GB", "SI: kB, MB, GB"],
    "numbersEU", ["1.234,56 (EU)", "1.234,56 (UE)"],
    "numbersUS", ["1,234.56 (US)", "1,234.56 (EUA)"],
    "lblSizeFilter", ["List only referenced files sized (inclusive):", "Listar só arquivos referenciados com tamanho (inclusivo):"],
    "lblMinSize", ["min", "mín."],
    "lblMaxSize", ["max", "máx."],
    "lblSizeHint", ["bytes or k, m, g, t; ▲▼ change the multiple", "bytes ou k, m, g, t; ▲▼ trocam o múltiplo"],
    "sizeCueNone", ["no limit", "sem limite"],
    "errMinSize", ["Invalid minimum size: `"{}`" (examples: 1536, 100k, 1,5g).", "Tamanho mínimo inválido: `"{}`" (exemplos: 1536, 100k, 1,5g)."],
    "errMaxSize", ["Invalid maximum size: `"{}`" (examples: 1536, 100k, 1,5g).", "Tamanho máximo inválido: `"{}`" (exemplos: 1536, 100k, 1,5g)."],
    "errSizeRange", ["The minimum size is larger than the maximum size.", "O tamanho mínimo é maior que o máximo."],
    "sizeRangeNone", ["no limits", "sem limites"],
    "lblRules", ["Filters — one per line: names, extensions or paths to consider; start a line with - or ! to exclude (see `"Syntax...`").", "Filtros — um por linha: nomes, extensões ou caminhos a considerar; inicie a linha com - ou ! para excluir (veja `"Sintaxe...`")."],
    "btnRulesHelp", ["Syntax...", "Sintaxe..."],
    "btnRulesClear", ["Clear filters", "Limpar filtros"],
    "chkShowSidecars", ["Show sidecars", "Mostrar sidecars"],
    "chkShowLists", ["Show list entries", "Mostrar itens de listas"],
    "chkShowUnlisted", ["Show files without checksum", "Mostrar arquivos sem checksum"],
    "chkShowMissing", ["Show missing files", "Mostrar arquivos inexistentes"],
    "chkShowEqual", ["Show sidecars with equal dates", "Mostrar sidecars com datas iguais"],
    "kindNone", ["No checksum", "Sem checksum"],
    "stNoChecksum", ["No checksum file", "Sem arquivo de checksum"],
    "vfNoHash", ["not checked: no listed hash", "não verificada: sem hash listada"],
    "sbSearchAgain", ["Press `"Start search`" again to list the files without checksum.", "Pressione `"Iniciar busca`" de novo para listar os arquivos sem checksum."],
    "searchUnlisted", [" — {} file(s) without checksum", " — {} arquivo(s) sem checksum"],
    "progHashing", ["Hashing — file {} of {} ({}%, {} in total)", "Calculando hashes — arquivo {} de {} ({}%, {} no total)"],
    "stHashing", ["⏳ Hashing…", "⏳ Calculando hash…"],
    "stNewSidecarHash", ["✔ Created with a new {} hash", "✔ Criado com nova hash {}"],
    "stExportOnline", ["⏭ Not exported: online-only (avoids download)", "⏭ Não exportado: somente online (evita download)"],
    "stExportCanceled", ["⏭ Not exported (canceled)", "⏭ Não exportado (cancelado)"],
    "expTitle", [" — export sidecars", " — exportar sidecars"],
    "expIntro", ["Create {} independent sidecar(s), each next to its file and holding only its own line. Existing files are never overwritten.", "Criar {} sidecar(s) independente(s), cada um ao lado do seu arquivo e só com a sua linha. Arquivos existentes nunca são sobrescritos."],
    "expListHeader", ["For the {} checksum list entry(ies):", "Para os {} item(ns) de listas de checksum:"],
    "expKeep", ["Keep the algorithm and hash of the checksum list where it is listed", "Manter o algoritmo e a hash da lista de checksum onde está referenciado"],
    "expNew", ["Compute a new hash with the algorithm below", "Calcular uma nova hash com o algoritmo abaixo"],
    "expVerifyFirst", ["First verify the listed hash (entries that differ are not exported)", "Verificar antes a hash listada (itens com hash diferente não são exportados)"],
    "expAlgorithm", ["Algorithm for new hashes:", "Algoritmo das novas hashes:"],
    "expUnlistedNote", ["{} file(s) without checksum always get a new hash with this algorithm.", "{} arquivo(s) sem checksum sempre recebem uma nova hash com este algoritmo."],
    "expDateNote", ["Each new sidecar gets the modified date of its file.", "Cada novo sidecar recebe a data de modificação do seu arquivo."],
    "btnExport", ["Export", "Exportar"],
    "chkSubSecond", ["Consider fractions of a second", "Considerar frações de segundo"],
    "chkVerifyOnline", ["Verify online-only files (downloads them)", "Verificar arquivos só online (baixa-os)"],
    "chkExportDate", ["Exported sidecars get the file's date", "Sidecars exportados com a data do arquivo"],
    "chkAlignDates", ["Align sidecar dates on search (created + modified)", "Alinhar datas dos sidecars na busca (criação + modificação)"],
    "progAlign", ["Aligning sidecar dates {}/{}: {}", "Alinhando datas dos sidecars {}/{}: {}"],
    "stDatesAligned", ["✔ Dates aligned on search", "✔ Datas alinhadas na busca"],
    "stAlignFailed", ["✖ Date alignment failed: {}", "✖ Falha ao alinhar datas: {}"],
    "searchAligned", [" — dates aligned: {} sidecar(s)", " — datas alinhadas: {} sidecar(s)"],
    "searchAlignFailed", [" ({} failed)", " ({} com falha)"],
    "colStatus", ["Status", "Status"],
    "colKind", ["Type", "Tipo"],
    "colRef", ["Referenced file", "Arquivo referenciado"],
    "colSum", ["Checksum file", "Arquivo de checksum"],
    "colAlgo", ["Algorithm", "Algoritmo"],
    "colSize", ["Size", "Tamanho"],
    "colRefMod", ["Modified (file)", "Modificação (arquivo)"],
    "colSumMod", ["Modified (checksum)", "Modificação (checksum)"],
    "colDelta", ["Δ (checksum − file)", "Δ (checksum − arquivo)"],
    "colVerify", ["Hash check", "Verificação da hash"],
    "btnAll", ["Check all", "Marcar todos"],
    "btnNone", ["Uncheck all", "Desmarcar todos"],
    "btnDates", ["Check dates ≠ only", "Marcar só datas ≠"],
    "btnToggle", ["Toggle selected", "Alternar selecionadas"],
    "btnVerify", ["Verify hashes", "Verificar hashes"],
    "btnCopyDate", ["Copy mod. date to sidecars", "Copiar data de mod. p/ sidecars"],
    "btnExportSidecars", ["Export sidecars...", "Exportar sidecars..."],
    "kindSidecar", ["Sidecar", "Sidecar"],
    "kindList", ["List ({})", "Lista ({})"],
    "kindOriginal", ["Original (recompressed)", "Original (recompactado)"],
    "stOriginalGone", ["Original, not in the folder", "Original, fora da pasta"],
    "stRefMissing", ["File missing", "Arquivo ausente"],
    "stDatesEqual", ["Dates equal", "Datas iguais"],
    "stDatesDiffer", ["Date ≠", "Data ≠"],
    "stListed", ["Listed", "Listado"],
    "stDateCopied", ["✔ Date copied", "✔ Data copiada"],
    "stDateCopiedDiffers", ["⚠ Copied, but differs: {}", "⚠ Copiada, mas difere: {}"],
    "stCopyFailed", ["✖ Copy failed: {}", "✖ Falha ao copiar: {}"],
    "stExported", ["✔ Sidecar exported: {}", "✔ Sidecar exportado: {}"],
    "stExportedNoDate", ["⚠ Sidecar exported, date not set: {}", "⚠ Sidecar exportado, data não aplicada: {}"],
    "stNewSidecar", ["✔ Created from {}", "✔ Criado a partir de {}"],
    "stExistsSame", ["Sidecar already exists (same hash): {}", "Sidecar já existe (mesma hash): {}"],
    "stExistsOther", ["⚠ A file with that name exists, not overwritten: {}", "⚠ Já existe um arquivo com esse nome, não sobrescrito: {}"],
    "stExportFailed", ["✖ Export failed: {}", "✖ Falha ao exportar: {}"],
    "stExportHashBad", ["⏭ Not exported: hash ≠", "⏭ Não exportado: hash ≠"],
    "stExportUnknown", ["⏭ Not exported: unknown algorithm", "⏭ Não exportado: algoritmo desconhecido"],
    "stExportDuplicate", ["⏭ Not exported: same sidecar as another checked row", "⏭ Não exportado: mesmo sidecar de outra linha marcada"],
    "vfOk", ["✔ Hash OK", "✔ Hash OK"],
    "vfBad", ["✖ Hash ≠ (computed {})", "✖ Hash ≠ (calculada {})"],
    "vfMissing", ["not checked: file missing", "não verificada: arquivo ausente"],
    "vfUnsupported", ["not checked: algorithm not supported ({})", "não verificada: algoritmo não suportado ({})"],
    "vfOnline", ["not checked: online-only (avoids download)", "não verificada: somente online (evita download)"],
    "vfError", ["not checked: {}", "não verificada: {}"],
    "vfCanceled", ["not checked (canceled)", "não verificada (cancelado)"],
    "vfChecking", ["⏳ Checking…", "⏳ Verificando…"],
    "algoUnknown", ["? ({} hex digits)", "? ({} dígitos hex.)"],
    "progScan", ["Searching: {} folder(s), {} checksum file(s) — {}", "Varrendo: {} pasta(s), {} arquivo(s) de checksum — {}"],
    "progParse", ["Reading checksum files: {} of {} — {}", "Lendo arquivos de checksum: {} de {} — {}"],
    "progVerify", ["Verifying — file {} of {} ({}%, {} in total)", "Verificando — arquivo {} de {} ({}%, {} no total)"],
    "progHash", [" — hash {}%", " — hash {}%"],
    "searchDone", ["{}{} checksum file(s) in {} folder(s): {} sidecar(s) ({} with a different date), {} list(s) with {} entries{} — {} ({} s)", "{}{} arquivo(s) de checksum em {} pasta(s): {} sidecar(s) ({} com data diferente), {} lista(s) com {} itens{} — {} ({} s)"],
    "searchSkipped", [" — ignored: {} without valid lines, {} unreadable", " — ignorados: {} sem linhas válidas, {} ilegíveis"],
    "canceledTag", ["[CANCELED] ", "[CANCELADO] "],
    "errsSearch", ["Folders/files that could not be read", "Pastas/arquivos que não puderam ser lidos"],
    "andMore", ["… and {} more", "… e mais {}"],
    "rootLabel", ["(root)", "(raiz)"],
    "gridShown", ["{} row(s) shown, {} hidden by the filters (size: {})", "{} linha(s) exibida(s), {} oculta(s) pelos filtros (tamanho: {})"],
    "verifyDone", ["{}Hashes checked: {} OK, {} different, {} not checked ({} s)", "{}Hashes verificadas: {} OK, {} diferentes, {} não verificadas ({} s)"],
    "confirmCopy", ["Copy each file's modified date to its sidecar, for {} sidecar(s)?`n`nOnly the sidecars' modified date changes; the referenced files are not touched.`n`nContinue?", "Copiar a data de modificação de cada arquivo para o seu sidecar, em {} sidecar(s)?`n`nSó a data de modificação dos sidecars muda; os arquivos referenciados não são alterados.`n`nContinuar?"],
    "copyDone", ["Dates copied: {}   Copied but different: {}   Failures: {}   Skipped (not a sidecar): {}", "Datas copiadas: {}   Copiadas mas diferentes: {}   Falhas: {}   Ignorados (não são sidecars): {}"],
    "exportDone", ["{}Sidecars created: {}   Already existed: {}   Not exported: {}   Failures: {}   Skipped (already sidecars): {} ({} s)", "{}Sidecars criados: {}   Já existiam: {}   Não exportados: {}   Falhas: {}   Ignorados (já são sidecars): {} ({} s)"],
    "ctxInclude", ["Include", "Incluir"],
    "ctxExclude", ["Exclude", "Excluir"],
    "ctxRefName", ["File name: {}", "Nome do arquivo: {}"],
    "ctxRefExt", ["File extension: {}", "Extensão do arquivo: {}"],
    "ctxRefDir", ["File folder: {}", "Pasta do arquivo: {}"],
    "ctxSumName", ["Checksum file name: {}", "Nome do arquivo de checksum: {}"],
    "ctxSumExt", ["Checksum file extension: {}", "Extensão do arquivo de checksum: {}"],
    "ctxSumDir", ["Checksum file folder: {}", "Pasta do arquivo de checksum: {}"],
    "ctxCopyRef", ["Copy file path", "Copiar caminho do arquivo"],
    "ctxCopySum", ["Copy checksum file path", "Copiar caminho do arquivo de checksum"],
    "ctxCopyHash", ["Copy listed hash", "Copiar hash listada"],
    "ctxShowRef", ["Show file in Explorer", "Mostrar arquivo no Explorer"],
    "ctxShowSum", ["Show checksum file in Explorer", "Mostrar arquivo de checksum no Explorer"],
    "ctxOpenSum", ["Open checksum file in Notepad", "Abrir arquivo de checksum no Bloco de Notas"],
    "sbRuleAdded", ["Filter line added: {} — {}", "Linha de filtro adicionada: {} — {}"],
    "sbLanguage", ["Interface language: English", "Idioma da interface: português"],
    "sbFormat", ["Display format — example: {} / {}", "Formato de exibição — exemplo: {} / {}"],
    "sbReady", ["Choose a folder and press `"Start search`".", "Escolha uma pasta e pressione `"Iniciar busca`"."],
    "pathTooLongExplorer", ["Path too long for Explorer ({} characters). Copied to the clipboard.", "Caminho longo demais para o Explorer ({} caracteres). Copiado para a área de transferência."],
    "errEnterFolder", ["Enter a folder.", "Informe uma pasta."],
    "errInvalidPath", ["Invalid path:`n{}`n{}", "Caminho inválido:`n{}`n{}"],
    "errPathLimit", ["The path exceeds the Windows limit (~32,767 characters).", "Caminho excede o limite do Windows (~32.767 caracteres)."],
    "errFolderNotFound", ["Folder not found or inaccessible:`n{}`n{}", "Pasta não encontrada ou inacessível:`n{}`n{}"],
    "errNotFolder", ["Not a folder:`n{}", "Não é uma pasta:`n{}"],
    "errSearch", ["Search error:`n{}`n`n{} (line {}){}", "Erro na busca:`n{}`n`n{} (linha {}){}"],
    "errTooLarge", ["too large to be a checksum file ({})", "grande demais para ser um arquivo de checksum ({})"],
    "errHashFailed", ["hash computation failed", "falha no cálculo da hash"],
    "helpTitle", [" — filter syntax", " — sintaxe dos filtros"],
    "helpText", ["One filter per line (case-insensitive). Lines starting with # or `; are comments.`n`n"
        . "• Plain line  →  INCLUDE: when there is at least one, only rows whose file or checksum file matches some include are shown.`n"
        . "• Line starting with - or !  →  EXCLUDE: rows whose file or checksum file matches are hidden (exclusions win).`n`n"
        . "• Ends with \ or /  →  FOLDER rule (the item is inside a matching folder).`n"
        . "   No trailing slash  →  FILE rule.`n`n"
        . "• No \ in the middle  →  matches the NAME at any level:`n"
        . "      *.mkv      -*.tmp      !Thumbs.db      photos\`n`n"
        . "• With \ (or starting with \)  →  path relative to the searched folder:`n"
        . "      \2024\      -\backup\      docs\*.iso`n`n"
        . "• Wildcards:  *  anything except \     ?  one character     **  anything, including \`n`n"
        . "Folder exclusions are also skipped while searching, and an anchored include (\_2026*\, docs\*.iso) searches only the folders where it can match "
        . "(removing an exclusion or widening such an include only brings items back after a new search); "
        . "every other change applies to the grid at once. Right-click a row to add its name, extension or folder.",
        "Um filtro por linha (maiúsculas/minúsculas são indiferentes). Linhas iniciadas por # ou `; são comentários.`n`n"
        . "• Linha comum  →  INCLUIR: havendo ao menos uma, só aparecem as linhas cujo arquivo ou arquivo de checksum combine com alguma inclusão.`n"
        . "• Linha iniciada por - ou !  →  EXCLUIR: linhas cujo arquivo ou arquivo de checksum combine são ocultadas (exclusões prevalecem).`n`n"
        . "• Termina com \ ou /  →  regra de PASTA (o item está dentro de uma pasta que combina).`n"
        . "   Sem barra no final  →  regra de ARQUIVO.`n`n"
        . "• Sem \ no meio  →  vale para o NOME em qualquer nível:`n"
        . "      *.mkv      -*.tmp      !Thumbs.db      fotos\`n`n"
        . "• Com \ (ou começando com \)  →  caminho relativo à pasta varrida:`n"
        . "      \2024\      -\backup\      docs\*.iso`n`n"
        . "• Curingas:  *  qualquer coisa exceto \     ?  um caractere     **  qualquer coisa, inclusive \`n`n"
        . "Pastas excluídas também são puladas na busca, e uma inclusão ancorada (\_2026*\, docs\*.iso) só percorre as pastas onde pode combinar "
        . "(remover uma exclusão ou ampliar essa inclusão só traz itens de volta após nova busca); "
        . "as demais mudanças valem na grade na hora. Clique com o botão direito numa linha para adicionar seu nome, extensão ou pasta."]
)
aColumnKeys := ["colStatus", "colKind", "colRef", "colSum", "colAlgo", "colSize", "colRefMod", "colSumMod", "colDelta", "colVerify"]
iSizeColumn := 6          ; visible size column (multiples)
iDeltaColumn := 9         ; visible date difference column
iIndexColumn := 11        ; hidden column with the row index in oApp.aRows (survives grid sorting)
iBytesColumn := 12        ; hidden column with the exact size in bytes (sorting)
iDeltaSortColumn := 13    ; hidden column with the Δ sort key, filled when the Δ column is sorted

; "online-only" files (Files On-Demand): RECALL_ON_DATA_ACCESS | RECALL_ON_OPEN | OFFLINE
iOnlineMask := 0x400000 | 0x40000 | 0x1000
; checksum files larger than this are not read (no real checksum list gets near it)
iMaxChecksumFileBytes := 64 * 1024 * 1024

; Supported algorithms, keyed by their internal name:
;   iHexLength - digest length in hex digits; sEngine - "crc32" (ntdll), "cng" (Windows CNG) or "code" (embedded
;   machine code); sCngId - CNG algorithm id; iCodeOp - first operation of the embedded code (init; +1 update;
;   +2 final, or +3 for XXH3-128); iRate - SHA3 rate in bytes; sExtension - sidecar extension; sTag - BSD tag;
;   sDisplay - name shown in the grid.
oAlgorithms := Map(
    "CRC32", {iHexLength: 8, sEngine: "crc32", sCngId: "", iCodeOp: 0, iRate: 0, sExtension: "sfv", sTag: "CRC32", sDisplay: "CRC-32"},
    "MD5", {iHexLength: 32, sEngine: "cng", sCngId: "MD5", iCodeOp: 0, iRate: 0, sExtension: "md5", sTag: "MD5", sDisplay: "MD5"},
    "SHA1", {iHexLength: 40, sEngine: "cng", sCngId: "SHA1", iCodeOp: 0, iRate: 0, sExtension: "sha1", sTag: "SHA1", sDisplay: "SHA-1"},
    "SHA256", {iHexLength: 64, sEngine: "cng", sCngId: "SHA256", iCodeOp: 0, iRate: 0, sExtension: "sha256", sTag: "SHA256", sDisplay: "SHA-256"},
    "SHA512", {iHexLength: 128, sEngine: "cng", sCngId: "SHA512", iCodeOp: 0, iRate: 0, sExtension: "sha512", sTag: "SHA512", sDisplay: "SHA-512"},
    "SHA3-256", {iHexLength: 64, sEngine: "code", sCngId: "", iCodeOp: 7, iRate: 136, sExtension: "sha3-256", sTag: "SHA3-256", sDisplay: "SHA3-256"},
    "SHA3-512", {iHexLength: 128, sEngine: "code", sCngId: "", iCodeOp: 7, iRate: 72, sExtension: "sha3-512", sTag: "SHA3-512", sDisplay: "SHA3-512"},
    "BLAKE3", {iHexLength: 64, sEngine: "code", sCngId: "", iCodeOp: 0, iRate: 0, sExtension: "blake3", sTag: "BLAKE3", sDisplay: "BLAKE3"},
    "XXH3", {iHexLength: 16, sEngine: "code", sCngId: "", iCodeOp: 3, iRate: 0, sExtension: "xxh3", sTag: "XXH3", sDisplay: "XXH3-64"},
    "XXH128", {iHexLength: 32, sEngine: "code", sCngId: "", iCodeOp: 3, iRate: 0, sExtension: "xxh128", sTag: "XXH128", sDisplay: "XXH3-128"}
)
; checksum file extension -> algorithm (the searched extensions)
oExtensionAlgorithms := Map()
oExtensionAlgorithms.CaseSense := false
for sAlgorithmName, oAlgorithm in oAlgorithms
    oExtensionAlgorithms[oAlgorithm.sExtension] := sAlgorithmName

oApp := {sLang: "en", aRows: [], sRoot: "", lCancel: false, iLastTick: 0, aLocalized: [], aLocalizedLists: [], lBusy: false
    , sUnitStyle: "binary", sNumberStyle: "eu"   ; defaults: binary multiples (KiB, MiB...) and EU separators (1.234,56)
    , iMinBytes: 0, iMaxBytes: -1                 ; size filter in force (inclusive; -1 = no maximum)
    , lBulkCheck: false, oRules: "", oProgress: "", iFolderCount: 0
    , lUnlistedCollected: false                   ; the last search also listed the files without checksum
    , lExportKeep: true, sExportAlgorithm: "SHA256", lExportVerifyFirst: true}   ; last choices of the export dialog
; algorithms in the order offered by the export dialog
aAlgorithmOrder := ["CRC32", "MD5", "SHA1", "SHA256", "SHA512", "SHA3-256", "SHA3-512", "BLAKE3", "XXH3", "XXH128"]

; ----------------------------------------------------------------------------- GUI
sThisPcClsid := "::{20D04FE0-3AEA-1069-A2D8-08002B30309D}"   ; "This PC" (My Computer) shell folder
iPickerExpandTries := 0   ; fExpandPickerThisPc attempts while the folder picker opens
iPickerReachedAt := 0      ; fExpandPickerThisPc try at which the field's folder was reached (0 = not yet)
sPickerTargetName := ""    ; tree text of the folder the picker should show ("" = "This PC" mode)
; icon (windows): ChecksumSidecars.ico in the same folder as the script (the .exe carries its own)
if (!A_IsCompiled && FileExist(A_ScriptDir "\" sAppName ".ico"))
    TraySetIcon(A_ScriptDir "\" sAppName ".ico")
oMainWin := Gui("+Resize +MinSize1440x550")
oMainWin.SetFont("s9", "Segoe UI")
oUi := {}

foAddLocalized("Text", "x10 y14 w95", "lblFolder")
oUi.edFolder := oMainWin.AddEdit("x110 y10 w575 h23")
oUi.btnBrowse := oMainWin.AddButton("x690 y10 w30 h23", "...")
oUi.chkRecurse := foAddLocalized("Checkbox", "x730 y14 Checked", "chkRecurse")
oUi.btnStart := foAddLocalized("Button", "x905 y10 w150 h23 Default", "btnStart")
oUi.btnCancel := foAddLocalized("Button", "x1060 y10 w80 h23 Disabled", "btnCancel")

; size filter: inclusive min/max fields with "▲"/"▼" buttons that move the value one multiple up/down
foAddLocalized("Text", "x10 y46", "lblSizeFilter")
foAddLocalized("Text", "x+8 y46", "lblMinSize")
oUi.edMinSize := oMainWin.AddEdit("x+4 y42 w80 h21")
oUi.btnMinUp := oMainWin.AddButton("x+2 y41 w22 h23", "▲")
oUi.btnMinDown := oMainWin.AddButton("x+1 y41 w22 h23", "▼")
oUi.btnSizeSwap := oMainWin.AddButton("x+8 y41 w30 h23 Disabled", "⇄")   ; moves the only filled value to the other field
oUi.btnSizeSwap.SetFont("s12 bold")
foAddLocalized("Text", "x+8 y46", "lblMaxSize")
oUi.edMaxSize := oMainWin.AddEdit("x+4 y42 w80 h21")
oUi.btnMaxUp := oMainWin.AddButton("x+2 y41 w22 h23", "▲")
oUi.btnMaxDown := oMainWin.AddButton("x+1 y41 w22 h23", "▼")
foAddLocalized("Text", "x+14 y46", "lblSizeHint")

foAddLocalized("Text", "x10 y72", "lblRules")
; initial exclusions: system folders found at the root of every volume
oUi.edRules := oMainWin.AddEdit("x10 y90 w970 h80 Multi WantReturn -Wrap HScroll", "-System Volume Information\`r`n-$RECYCLE.BIN\")
oUi.btnRulesHelp := foAddLocalized("Button", "x990 y90 w150 h23", "btnRulesHelp")
oUi.btnRulesClear := foAddLocalized("Button", "x990 y116 w150 h23", "btnRulesClear")

oUi.chkShowSidecars := foAddLocalized("Checkbox", "x10 y180 Checked", "chkShowSidecars")
oUi.chkShowLists := foAddLocalized("Checkbox", "x+20 yp Checked", "chkShowLists")
oUi.chkShowUnlisted := foAddLocalized("Checkbox", "x+20 yp", "chkShowUnlisted")   ; off: files are only collected when on
oUi.chkShowMissing := foAddLocalized("Checkbox", "x+20 yp", "chkShowMissing")     ; off: entries whose file does not exist hidden
oUi.chkShowEqual := foAddLocalized("Checkbox", "x+20 yp Checked", "chkShowEqual")
oUi.chkSubSecond := foAddLocalized("Checkbox", "x10 y202", "chkSubSecond")   ; off: dates compared in whole seconds
oUi.chkVerifyOnline := foAddLocalized("Checkbox", "x+20 yp", "chkVerifyOnline")
oUi.chkExportDate := foAddLocalized("Checkbox", "x+20 yp Checked", "chkExportDate")
oUi.chkAlignDates := foAddLocalized("Checkbox", "x+20 yp Checked", "chkAlignDates")   ; on: "Start search" aligns sidecar dates

iGridTop := 226
aColumnTitles := []
for sColumnKey in aColumnKeys
    aColumnTitles.Push(fsLoc(sColumnKey))
aColumnTitles.Push("#", "bytes", "deltaSort")
oUi.lv := oMainWin.AddListView("x10 y" iGridTop " w1130 h300 Checked Grid", aColumnTitles)
; size and Δ columns are sorted through hidden "Float" columns (fOnGridColumnClick): "Integer" only handles
; 32-bit numbers, so files over 2 GiB would sort wrong
for iColumnNumber, sColumnWidth in [110, 90, 300, 260, 75, "85 Right NoSort", 150, 150, "120 NoSort", 200, "0 Integer", "0 Float", "0 Float"]
    oUi.lv.ModifyCol(iColumnNumber, sColumnWidth)

oUi.btnAll := foAddLocalized("Button", "x10 y562 w100 h28", "btnAll")
oUi.btnNone := foAddLocalized("Button", "x+5 yp w110 h28", "btnNone")
oUi.btnDates := foAddLocalized("Button", "x+5 yp w130 h28", "btnDates")
oUi.btnToggle := foAddLocalized("Button", "x+5 yp w140 h28 Disabled", "btnToggle")   ; flips the checks of the selected rows
oUi.btnVerify := foAddLocalized("Button", "x+20 yp w140 h28", "btnVerify")
oUi.btnCopyDate := foAddLocalized("Button", "x+5 yp w210 h28", "btnCopyDate")
oUi.btnExportSidecars := foAddLocalized("Button", "x+5 yp w160 h28", "btnExportSidecars")
; footer, right to left: language, number format, size units (no labels; placed by fOnSize)
oUi.ddlUnits := foAddLocalizedList("x1124 yp+3 w150", ["unitsBinary", "unitsSI"])
oUi.ddlNumbers := foAddLocalizedList("x1280 yp w110", ["numbersEU", "numbersUS"])
oUi.ddlLang := oMainWin.AddDropDownList("x1396 yp w100 Choose1", ["English", "Português"])
oUi.statusBar := oMainWin.AddStatusBar()
flEnablePathAutoComplete(oUi.edFolder)

oUi.btnBrowse.OnEvent("Click", fBrowseFolder)
oUi.btnStart.OnEvent("Click", fDoSearch)
oUi.btnCancel.OnEvent("Click", (*) => oApp.lCancel := true)
oUi.edFolder.OnEvent("Change", (*) => SetTimer(fUpdateButtonStates, -300))   ; a slow (network) path is not probed on every key
oUi.ddlUnits.OnEvent("Change", (*) => (fSetDisplayFormat(), fOnSizeFilterChanged()))   ; k/M/G change meaning
oUi.ddlNumbers.OnEvent("Change", (*) => fSetDisplayFormat())
oUi.ddlLang.OnEvent("Change", (*) => fSetLanguage(oUi.ddlLang.Value = 2 ? "pt" : "en"))
oUi.edMinSize.OnEvent("Change", (*) => (SetTimer(fOnSizeFilterChanged, -500), fUpdateSizeSwapButton()))   ; applied 500 ms after the last key
oUi.edMaxSize.OnEvent("Change", (*) => (SetTimer(fOnSizeFilterChanged, -500), fUpdateSizeSwapButton()))
oUi.btnSizeSwap.OnEvent("Click", fSwapSizeFields)
for oSizeEdit in [oUi.edMinSize, oUi.edMaxSize] {   ; thousands separators only while not being edited
    oSizeEdit.OnEvent("Focus", (poControl, *) => fOnSizeFieldFocus(poControl, true))
    oSizeEdit.OnEvent("LoseFocus", (poControl, *) => fOnSizeFieldFocus(poControl, false))
}
oUi.btnMinUp.OnEvent("Click", (*) => fStepSizeField(oUi.edMinSize, 1))
oUi.btnMinDown.OnEvent("Click", (*) => fStepSizeField(oUi.edMinSize, -1))
oUi.btnMaxUp.OnEvent("Click", (*) => fStepSizeField(oUi.edMaxSize, 1))
oUi.btnMaxDown.OnEvent("Click", (*) => fStepSizeField(oUi.edMaxSize, -1))
oUi.edRules.OnEvent("Change", (*) => SetTimer(fOnFiltersChanged, -600))   ; applied 600 ms after the last key
oUi.btnRulesHelp.OnEvent("Click", fShowRulesHelp)
oUi.btnRulesClear.OnEvent("Click", (*) => (oUi.edRules.Value := "", fOnFiltersChanged()))
oUi.chkShowSidecars.OnEvent("Click", fOnFiltersChanged)
oUi.chkShowLists.OnEvent("Click", fOnFiltersChanged)
oUi.chkShowUnlisted.OnEvent("Click", fOnShowUnlistedClick)
oUi.chkShowMissing.OnEvent("Click", fOnFiltersChanged)
oUi.chkShowEqual.OnEvent("Click", fOnFiltersChanged)
oUi.chkSubSecond.OnEvent("Click", (*) => (fRebuildGrid(), fUpdateButtonStates()))
oUi.btnAll.OnEvent("Click", (*) => fCheckRows("all"))
oUi.btnNone.OnEvent("Click", (*) => fCheckRows("none"))
oUi.btnDates.OnEvent("Click", (*) => fCheckRows("dates"))
oUi.btnToggle.OnEvent("Click", fToggleSelectedChecks)
oUi.btnVerify.OnEvent("Click", fDoVerify)
oUi.btnCopyDate.OnEvent("Click", fDoCopyDates)
oUi.btnExportSidecars.OnEvent("Click", fDoExportSidecars)
oUi.lv.OnEvent("ContextMenu", fGridContextMenu)
oUi.lv.OnEvent("ColClick", fOnGridColumnClick)
oUi.lv.OnEvent("ItemCheck", fUpdateButtonStates)
oUi.lv.OnEvent("ItemSelect", fOnGridSelect)
oUi.lv.OnNotify(-12, fOnGridCustomDraw)   ; NM_CUSTOMDRAW: alternating row background
oMainWin.OnEvent("Size", fOnSize)
oMainWin.OnEvent("DropFiles", fOnDrop)
oMainWin.OnEvent("Close", (*) => ExitApp())

fApplyLanguage()
fSetStatus(fsLoc("sbReady"))
oMainWin.Show("w1440 h720")
fSetupStatusVersion()
fScheduleRepaint()   ; first paint after the window shows
fParseCommandLine()
fUpdateButtonStates()

; ----------------------------------------------------------------------------- language
; Returns the UI text for a key in the current language, filling its {} placeholders.
;   psKey    - oStrings key, e.g. "btnStart" (unknown keys are returned as-is).
;   paParams - values for the placeholders; integers (counts, totals) get the thousands separator
;            of the selected number format, everything else is inserted as-is.
fsLoc(psKey, paParams*) {
    aTexts := oStrings.Has(psKey) ? oStrings[psKey] : [psKey, psKey]
    sTemplate := aTexts[oApp.sLang = "pt" ? 2 : 1]
    if !paParams.Length
        return sTemplate
    aDisplayParams := []
    for xParam in paParams
        aDisplayParams.Push(xParam is Integer ? fsFormatNumber(xParam) : xParam)
    return Format(sTemplate, aDisplayParams*)
}

; Renders a stored note in the current language.
;   paNote - array [key, param1, param2, ...]; params that are oStrings keys are translated too, which
;          lets the grid be re-translated after a language switch. "" renders as "".
fsNoteText(paNote) {
    if !IsObject(paNote)
        return ""
    aParams := []
    for iIndex, xParam in paNote
        if (iIndex > 1)
            aParams.Push(xParam is String && oStrings.Has(xParam) ? fsLoc(xParam) : xParam)
    return fsLoc(paNote[1], aParams*)
}

; Creates a main-window control with a translatable text and registers it for language switches.
; The control is created with the longer of the two translations, so its automatic size fits both.
;   psControlType - AHK control type: "Text", "Button", "Checkbox"...
;   psOptions     - AHK GUI options (position/size/state), e.g. "x10 y14 w95".
;   psKey         - oStrings key of the control's text.
foAddLocalized(psControlType, psOptions, psKey) {
    sLongest := StrLen(oStrings[psKey][1]) >= StrLen(oStrings[psKey][2]) ? oStrings[psKey][1] : oStrings[psKey][2]
    oControl := oMainWin.Add(psControlType, psOptions, sLongest)
    oControl.Text := fsLoc(psKey)
    oApp.aLocalized.Push([oControl, psKey])
    return oControl
}

; Creates a drop-down list whose items are translatable; the first item starts selected.
;   psOptions  - AHK GUI options for the control (position/size), e.g. "x+5 y42 w190".
;   paItemKeys - array of oStrings keys, one per item, in display order.
foAddLocalizedList(psOptions, paItemKeys) {
    aItemTexts := []
    for sItemKey in paItemKeys
        aItemTexts.Push(fsLoc(sItemKey))
    oDropDown := oMainWin.AddDropDownList(psOptions " Choose1", aItemTexts)
    oApp.aLocalizedLists.Push([oDropDown, paItemKeys])
    return oDropDown
}

; Switches the UI language and re-applies every text.
;   psLang - "en" or "pt".
fSetLanguage(psLang) {
    oApp.sLang := psLang
    fApplyLanguage()
    fSetStatus(fsLoc("sbLanguage"))
}

; Reads the size-unit (binary/SI) and number-format (EU/US) selectors, stores them in oApp and redraws
; every number in the window with the new format.
fSetDisplayFormat() {
    oApp.sUnitStyle := oUi.ddlUnits.Value = 2 ? "si" : "binary"
    oApp.sNumberStyle := oUi.ddlNumbers.Value = 2 ? "us" : "eu"
    fApplyLanguage()
    fSetStatus(fsLoc("sbFormat", fsFormatNumber(1234567.89, 2), fsFormatBytes(1536000000)))
}

; Re-applies all texts (controls, drop-down items, grid headers, title) and re-renders the grid rows,
; using the current language and number format.
fApplyLanguage() {
    for aPair in oApp.aLocalized
        aPair[1].Text := fsLoc(aPair[2])
    sCueText := fsLoc("sizeCueNone")
    for oSizeEdit in [oUi.edMinSize, oUi.edMaxSize]
        SendMessage(0x1501, 1, StrPtr(sCueText), oSizeEdit)   ; EM_SETCUEBANNER: grey "no limit" while empty
    for aPair in oApp.aLocalizedLists {   ; rebuilds the items keeping the selection
        oDropDown := aPair[1], iSelectedIndex := oDropDown.Value
        aItemTexts := []
        for sItemKey in aPair[2]
            aItemTexts.Push(fsLoc(sItemKey))
        oDropDown.Delete(), oDropDown.Add(aItemTexts), oDropDown.Value := iSelectedIndex
    }
    for iColumnNumber, sColumnKey in aColumnKeys
        oUi.lv.ModifyCol(iColumnNumber, , fsLoc(sColumnKey))
    oMainWin.Title := fsLoc("appTitle")
    if oApp.aRows.Length
        fRebuildGrid()
    else
        fApplyColumnLayout()
}

; ----------------------------------------------------------------------------- layout / window events
; Main window "Size" event: repositions/resizes the controls to the new client size.
;   poGuiObj - the window; piMinMax - -1 when minimized (nothing to do); piWidth/piHeight - client size in px.
fOnSize(poGuiObj, piMinMax, piWidth, piHeight) {
    if (piMinMax = -1)
        return
    oUi.edFolder.Move(, , piWidth - 575)
    oUi.btnBrowse.Move(piWidth - 460)
    oUi.chkRecurse.Move(piWidth - 420)
    oUi.btnStart.Move(piWidth - 245)
    oUi.btnCancel.Move(piWidth - 90)
    oUi.edRules.Move(, , piWidth - 180)
    oUi.btnRulesHelp.Move(piWidth - 160), oUi.btnRulesClear.Move(piWidth - 160)
    iButtonY := piHeight - 23 - 36
    oUi.lv.Move(, , piWidth - 20, iButtonY - iGridTop - 6)
    for oButton in [oUi.btnAll, oUi.btnNone, oUi.btnDates, oUi.btnToggle, oUi.btnVerify, oUi.btnCopyDate, oUi.btnExportSidecars]
        oButton.Move(, iButtonY)
    oUi.ddlLang.Move(piWidth - 110, iButtonY + 3)
    oUi.ddlNumbers.Move(piWidth - 110 - 6 - 110, iButtonY + 3)
    oUi.ddlUnits.Move(piWidth - 110 - 6 - 110 - 6 - 150, iButtonY + 3)
    fLayoutStatusParts(piWidth)
    fScheduleRepaint()   ; clear leftover fragments of moved controls
}

; ----------------------------------------------------------------------------- repaint after resize
; Repaints the whole main window (frame and every child control) a moment after the last size change, so
; moved buttons and labels leave no stale fragments behind (seen after maximize/restore, mostly over RDP).
; Debounced: each call restarts a 60 ms one-shot timer, so a drag-resize repaints once when it pauses.
; Only this window is repainted, never the whole screen.
fScheduleRepaint(*) {
    SetTimer(fRepaintMainWindow, -60)
}

; Timer target of fScheduleRepaint: RedrawWindow with RDW_INVALIDATE|RDW_ERASE|RDW_ALLCHILDREN|
; RDW_UPDATENOW|RDW_FRAME (0x585). Skipped while the window is hidden, minimized or already destroyed.
fRepaintMainWindow() {
    try {
        iHwnd := oMainWin.Hwnd
    } catch {
        return
    }
    if !DllCall("IsWindowVisible", "Ptr", iHwnd) || DllCall("IsIconic", "Ptr", iHwnd)
        return
    DllCall("RedrawWindow", "Ptr", iHwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x585)
}

; Main window "DropFiles" event: a dropped folder fills the folder field; a dropped file fills it with
; the file's folder.
;   poGuiObj - the window; poDroppedOn - control under the mouse; paFileList - array of full paths;
;   piPosX/piPosY - drop position (unused).
fOnDrop(poGuiObj, poDroppedOn, paFileList, piPosX, piPosY) {
    if oApp.lBusy
        return
    sDropped := paFileList[1]
    oUi.edFolder.Value := InStr(FileExist(sDropped), "D") ? sDropped : fsParentPath(sDropped)
    fUpdateButtonStates()
}

; Reads the command line (A_Args): the first existing folder fills the folder field (a file means its
; folder). This is also what happens when a folder is dropped onto the script icon in Explorer.
fParseCommandLine() {
    for sArgument in A_Args {
        sAttributes := FileExist(sArgument)
        if (sAttributes = "")
            continue
        oUi.edFolder.Value := InStr(sAttributes, "D") ? sArgument : fsParentPath(sArgument)
        break
    }
}

; Enables the Windows folder autocomplete (same as the Run dialog) on a path field.
;   poEditControl - single-line Edit control. Returns true on success.
flEnablePathAutoComplete(poEditControl) {
    static iComReady := DllCall("ole32\CoInitialize", "Ptr", 0)   ; requires COM on the UI thread
    return DllCall("shlwapi\SHAutoComplete", "Ptr", poEditControl.Hwnd, "UInt", 0x20 | 0x10000000, "Int") = 0
}

; "..." button: opens the folder tree (rooted at the desktop) starting at the folder typed in the field,
; or at its closest existing parent (selected, scrolled into view, not expanded; empty field: "This PC"
; expanded), and writes the chosen folder into the field.
fBrowseFolder(*) {
    global iPickerExpandTries, iPickerReachedAt, sPickerTargetName
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    sStartPath := fsPickerStartFolder(oUi.edFolder.Value)
    iPickerExpandTries := 0, iPickerReachedAt := 0
    if (sStartPath = "") {
        sStartPath := sThisPcClsid
        sPickerTargetName := ""   ; "" = "This PC" mode (expand it)
    } else {
        sPickerTargetName := fsShellDisplayName(sStartPath)   ; tree text of the folder to show
        if (sPickerTargetName = "")
            sPickerTargetName := "?"   ; unknown name: just bring the selection into view
    }
    SetTimer(fExpandPickerThisPc, 100)   ; runs while the picker is open
    ; "*" = initial selection only: the tree root stays the Desktop
    sChosen := DirSelect("*" sStartPath, 3, fsLoc("pickFolder"))
    SetTimer(fExpandPickerThisPc, 0)
    if (sChosen != "")
        oUi.edFolder.Value := sChosen
    fUpdateButtonStates()
}

; Returns the folder the picker should start at: the field's folder, or its nearest existing parent when it
; no longer exists, without the \\?\ prefix and shortened to a parent under 260 characters (the picker cannot
; select longer paths); "" when the field is empty or nothing of the path exists.
;   psText - the folder field's text.
fsPickerStartFolder(psText) {
    sPath := Trim(psText, " `t`"")
    if (SubStr(sPath, 1, 8) = "\\?\UNC\")
        sPath := "\\" SubStr(sPath, 9)
    else if (SubStr(sPath, 1, 4) = "\\?\")
        sPath := SubStr(sPath, 5)
    sPath := fsExistingAncestor(sPath)
    while (StrLen(sPath) >= 260) {
        sParentPath := fsParentPath(RTrim(sPath, "\"))
        if (sParentPath = "" || sParentPath = sPath)
            return ""
        sPath := sParentPath
    }
    return sPath
}

; Returns the name the shell shows for a folder (e.g. "Downloads", "Data (D:)"), or "".
;   psPath - existing folder.
fsShellDisplayName(psPath) {
    oInfo := Buffer(A_PtrSize + 8 + 2 * 260 + 2 * 80, 0)   ; SHFILEINFOW
    if !DllCall("Shell32\SHGetFileInfoW", "Str", psPath, "UInt", 0, "Ptr", oInfo, "UInt", oInfo.Size, "UInt", 0x200, "UPtr")   ; SHGFI_DISPLAYNAME
        return ""
    return StrGet(oInfo.Ptr + A_PtrSize + 8, 260)
}

; Timer while the folder picker is open (about 3 s at most).
;   "This PC" mode (sPickerTargetName = ""): once "This PC" is the selected tree item, expands it so the
;   drives show at once.
;   Folder mode: once the folder from the field is the selected item, collapses it (shown inside its
;   parent, not expanded) and scrolls it into view, for a few ticks (the picker may still expand it). The picker selects it but leaves the tree scrolled
;   to the top, so a folder deep in the tree (e.g. Downloads) looked like a start at the Desktop. On the
;   last try the current selection is scrolled into view anyway.
fExpandPickerThisPc() {
    global iPickerExpandTries, iPickerReachedAt
    static sThisPcName := ""
    if (sThisPcName = "")
        try sThisPcName := ComObject("Shell.Application").NameSpace(17).Title   ; 17 = ssfDRIVES (localized name)
    lLastTry := ++iPickerExpandTries >= 30
    if (iPickerExpandTries > 30) {
        SetTimer(, 0)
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
    sItemText := fsTreeItemText(hTree, hItem)
    if (sPickerTargetName = "") {
        if (sThisPcName != "" && sItemText != sThisPcName)
            return   ; the picker has not selected "This PC" yet
        SendMessage(0x1102, 2, hItem, hTree)   ; TVM_EXPAND, TVE_EXPAND
    } else {
        lReached := sPickerTargetName = "?" ? SendMessage(0x110A, 3, hItem, hTree) != 0   ; TVGN_PARENT: past the root
            : sItemText = sPickerTargetName
        if (iPickerReachedAt && !lReached) {   ; the user moved to another folder: leave the tree alone
            SetTimer(, 0)
            return
        }
        if (!lLastTry && !lReached)
            return   ; the picker has not reached the folder yet
        if (lReached) {
            SendMessage(0x1102, 1, hItem, hTree)   ; TVM_EXPAND, TVE_COLLAPSE: shown inside its parent
            SendMessage(0x1114, 0, hItem, hTree)   ; TVM_ENSUREVISIBLE
            ; the picker may still expand the item while it fills the tree: repeat for a few ticks
            if !iPickerReachedAt
                iPickerReachedAt := iPickerExpandTries
            if (!lLastTry && iPickerExpandTries - iPickerReachedAt < 4)
                return
            SetTimer(, 0)
            return
        }
    }
    SendMessage(0x1114, 0, hItem, hTree)   ; TVM_ENSUREVISIBLE
    SetTimer(, 0)
}

; Returns the text of a tree view item (the tree belongs to this process).
;   phTree - SysTreeView32 handle; phItem - item handle.
fsTreeItemText(phTree, phItem) {
    oItem := Buffer(16 + 6 * A_PtrSize, 0), oText := Buffer(2 * 260, 0)
    NumPut("UInt", 0x11, oItem, 0)                          ; TVIF_TEXT | TVIF_HANDLE
    NumPut("Ptr", phItem, oItem, A_PtrSize)                 ; hItem
    NumPut("Ptr", oText.Ptr, oItem, 8 + 2 * A_PtrSize)      ; pszText
    NumPut("Int", 260, oItem, 8 + 3 * A_PtrSize)            ; cchTextMax
    if !SendMessage(0x113E, 0, oItem, phTree)               ; TVM_GETITEMW
        return ""
    return StrGet(NumGet(oItem, 8 + 2 * A_PtrSize, "Ptr"))
}

; Returns the path itself when it is an existing folder, otherwise its closest existing parent folder
; ("" when none exists).
;   psPath - folder path as typed.
fsExistingAncestor(psPath) {
    psPath := RTrim(StrReplace(psPath, "/", "\"), "\")
    while (flHasDrivePrefix(psPath) || fiShareRootLength(psPath)) {   ; stops above a drive or a network share
        lDrive := StrLen(psPath) = 2 && flHasDrivePrefix(psPath)
        if InStr(FileExist(psPath (lDrive ? "\" : "")), "D")
            return lDrive ? psPath "\" : psPath
        sParentPath := fsParentPath(psPath)
        if (sParentPath = psPath)
            return ""
        psPath := sParentPath
    }
    return ""
}

; Shows a message in the status bar.
;   psMessage - text to show.
fSetStatus(psMessage) => oUi.statusBar.SetText(" " psMessage, 1)

; ----------------------------------------------------------------------------- status bar: version
; The last part of the status bar holds the version number, right-aligned. Over its text: tooltip "name
; version — date"; a click there copies the same text. The size grip (bottom-right corner) never counts.
fsVersionInfo() => sAppName " " sAppVersion " — " sAppDate

fSetupStatusVersion() {
    oUi.statusBar.OnEvent("Click", fOnStatusClick)
    OnMessage(0x200, fOnStatusMouseMove)   ; WM_MOUSEMOVE
}

; Sizes the parts: messages, then the version (as wide as its text), then an empty part under the size
; grip (right-aligned text in the last part would end under the grip and show only "1.").
;   piWidth - client width in GUI units (as the Size event gives it).
fLayoutStatusParts(piWidth) {
    fScale := A_ScreenDPI / 96
    iVersion := Round((fiStatusTextWidth(sAppVersion) + 16) / fScale)
    iGrip := Round((DllCall("GetSystemMetrics", "Int", 2) + 4) / fScale)   ; SM_CXVSCROLL: the size grip
    oUi.statusBar.SetParts(Max(50, piWidth - iVersion - iGrip), iVersion)   ; 3rd part: empty, under the size grip
    oUi.statusBar.SetText("`t`t" sAppVersion, 2)   ; two tabs = right-aligned
}

; Width in pixels of a text in the status bar's font.
fiStatusTextWidth(psText) {
    hWnd := oUi.statusBar.Hwnd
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
    hWnd := oUi.statusBar.Hwnd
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
    if (phWnd = oUi.statusBar.Hwnd)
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

; Shows progress in the status bar, at most every 150 ms so it does not slow the work down.
;   psText - full progress text (already translated).
fShowProgress(psText) {
    if (A_TickCount - oApp.iLastTick < 150)
        return
    oApp.iLastTick := A_TickCount
    fSetStatus(StrLen(psText) > 220 ? SubStr(psText, 1, 100) "…" SubStr(psText, -119) : psText)
}

; Enables/disables every input control around long operations (only Cancel stays active).
;   plBusy - true while searching/verifying/changing files, false afterwards.
fSetBusy(plBusy) {
    oApp.lBusy := plBusy
    for oControl in [oUi.edFolder, oUi.btnBrowse, oUi.chkRecurse, oUi.btnStart, oUi.ddlUnits, oUi.ddlNumbers, oUi.ddlLang
                  , oUi.edMinSize, oUi.btnMinUp, oUi.btnMinDown, oUi.btnSizeSwap, oUi.edMaxSize, oUi.btnMaxUp, oUi.btnMaxDown
                  , oUi.edRules, oUi.btnRulesHelp, oUi.btnRulesClear, oUi.chkShowSidecars, oUi.chkShowLists
                  , oUi.chkShowUnlisted, oUi.chkShowMissing, oUi.chkShowEqual, oUi.chkSubSecond
                  , oUi.chkVerifyOnline, oUi.chkExportDate, oUi.chkAlignDates, oUi.btnAll, oUi.btnNone, oUi.btnDates, oUi.btnToggle
                  , oUi.btnVerify, oUi.btnCopyDate, oUi.btnExportSidecars]
        oControl.Enabled := !plBusy
    oUi.btnCancel.Enabled := plBusy
    if !plBusy
        fUpdateButtonStates()   ; action buttons only where their requirements are met
}

; Enables each action button only when it can act, instead of showing a message box:
;   Start search - the folder field holds an existing folder;
;   Verify       - at least one checked row; Copy date - at least one checked sidecar;
;   Export       - at least one checked list entry or file without checksum; check buttons - rows in the grid;
;   Toggle       - selected rows; size "⇄" - exactly one size field filled.
; Does nothing while an operation runs or while many rows are being checked at once (lBulkCheck: one
; ItemCheck event per row).
fUpdateButtonStates(*) {
    if (oApp.lBusy || oApp.lBulkCheck)
        return
    oUi.btnStart.Enabled := flIsExistingFolder(oUi.edFolder.Value)
    oKindCounts := Map("sidecar", 0, "list", 0, "none", 0)
    for iIndex in faCheckedIndexes()
        oKindCounts[oApp.aRows[iIndex].sKind]++
    oUi.btnVerify.Enabled := oKindCounts["sidecar"] + oKindCounts["list"] > 0
    oUi.btnCopyDate.Enabled := oKindCounts["sidecar"] > 0
    oUi.btnExportSidecars.Enabled := oKindCounts["list"] + oKindCounts["none"] > 0
    lHasRows := oUi.lv.GetCount() > 0
    oUi.btnAll.Enabled := lHasRows, oUi.btnNone.Enabled := lHasRows, oUi.btnDates.Enabled := lHasRows
    oUi.btnToggle.Enabled := oUi.lv.GetNext(0) > 0
    fUpdateSizeSwapButton()
}

; Tells whether a path typed in the folder field is an existing folder (same rules as fsNormalizeRoot).
;   psPath - path as typed.
flIsExistingFolder(psPath) {
    sIgnoredError := ""
    return fsNormalizeRoot(psPath, &sIgnoredError) != ""
}

; Shows up to 20 read errors collected during a search in a message box.
;   paErrors - array of strings ("relative path — system message").
fShowErrors(paErrors) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    if !paErrors.Length
        return
    sMessage := ""
    for sErrorLine in paErrors {
        if (A_Index > 20) {
            sMessage .= "`n" fsLoc("andMore", paErrors.Length - 20)
            break
        }
        sMessage .= "`n• " sErrorLine
    }
    MsgBox(fsLoc("errsSearch") " (" paErrors.Length "):" sMessage, fsLoc("appTitle"), "Icon!")
}

; "Syntax..." button: explains the filter rules.
fShowRulesHelp(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    MsgBox(fsLoc("helpText"), fsLoc("appTitle") fsLoc("helpTitle"), "Iconi")
}

; ----------------------------------------------------------------------------- search
; "Start search" button: lists the checksum files under the folder (folder exclusions skipped), reads them,
; resolves their entries and fills the grid.
fDoSearch(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    sRoot := fsNormalizeRoot(oUi.edFolder.Value, &sErrorText)
    if (sRoot = "") {
        fSetStatus(StrReplace(sErrorText, "`n", " "))
        return
    }
    oApp.lCancel := false, oApp.iLastTick := 0
    oRules := foParseFilterRules(oUi.edRules.Value)
    aErrors := [], aRows := []
    oStats := {iSidecars: 0, iDatesDiffer: 0, iLists: 0, iListEntries: 0, iNoEntries: 0, iUnreadable: 0, iUnlisted: 0
        , iAligned: 0, iAlignFailed: 0}
    oApp.sRoot := sRoot   ; relative paths of the new rows are computed from it
    lCollectOthers := oUi.chkShowUnlisted.Value   ; other files are only listed when they will be shown
    aOtherFiles := []
    iStartTick := A_TickCount
    fSetBusy(true)
    try {
        aChecksumFiles := faFindChecksumFiles(sRoot, oUi.chkRecurse.Value, oRules, aErrors, lCollectOthers ? aOtherFiles : "")
        for oFound in aChecksumFiles {
            if (oApp.lCancel)
                break
            fShowProgress(fsLoc("progParse", A_Index, aChecksumFiles.Length, oFound.sRel))
            fAddChecksumFileRows(sRoot, oFound, aRows, oStats, aErrors)
        }
        if (oUi.chkAlignDates.Value && !oApp.lCancel)
            fAlignSidecarDates(aRows, oRules, oStats, aErrors)
        if (lCollectOthers && !oApp.lCancel)
            oStats.iUnlisted := fAddUnlistedRows(sRoot, aOtherFiles, aRows)
    } catch as oCaught {
        MsgBox(fsLoc("errSearch", oCaught.Message, oCaught.What, String(oCaught.Line), oCaught.Extra != "" ? "`n" oCaught.Extra : ""), fsLoc("appTitle"), "Iconx")
        return
    } finally {
        fSetBusy(false)
    }
    oUi.lv.Delete()   ; the old rows must not be read back into the new list (fSnapshotChecks)
    oApp.aRows := aRows
    oApp.lUnlistedCollected := lCollectOthers && !oApp.lCancel
    fRebuildGrid()
    fUpdateButtonStates()
    fSetStatus(fsLoc("searchDone", oApp.lCancel ? fsLoc("canceledTag") : "", oStats.iSidecars + oStats.iLists, oApp.iFolderCount
        , oStats.iSidecars, oStats.iDatesDiffer, oStats.iLists, oStats.iListEntries
        , (oStats.iNoEntries + oStats.iUnreadable ? fsLoc("searchSkipped", oStats.iNoEntries, oStats.iUnreadable) : "")
        . (oApp.lUnlistedCollected ? fsLoc("searchUnlisted", oStats.iUnlisted) : "")
        . (oStats.iAligned + oStats.iAlignFailed ? fsLoc("searchAligned", oStats.iAligned)
            . (oStats.iAlignFailed ? fsLoc("searchAlignFailed", oStats.iAlignFailed) : "") : "")
        , fsGridSummary(), fsFormatNumber((A_TickCount - iStartTick) / 1000, 1)))
    fShowErrors(aErrors)
}

; Lists the folder (and, with plRecurse, its subfolders, breadth first) and returns the checksum files
; found, as {sRel, sAlgorithm} (path relative to the root, algorithm given by the extension). Folder
; symlinks and junctions are not entered; folders matching a folder exclusion, and folders where no anchored
; include can match (see flFolderMayHoldIncludes), are skipped. The number of
; folders listed is left in oApp.iFolderCount.
;   psRoot    - normalized root folder (fsNormalizeRoot output); plRecurse - true to enter subfolders;
;   poRules   - foParseFilterRules output; paErrors - array that receives read errors (strings);
;   paOthers  - array that receives every other file as {sRel, iSize, tModifiedFiletime, iAttr}, or "" to
;               skip them (only needed for "Show files without checksum").
faFindChecksumFiles(psRoot, plRecurse, poRules, paErrors, paOthers := "") {
    aFound := [], aPending := [""], iPendingIndex := 0
    oApp.iFolderCount := 0
    oFindData := Buffer(592, 0)   ; WIN32_FIND_DATAW
    sRootLong := fsLongPath(psRoot)
    while (iPendingIndex < aPending.Length) {
        if (oApp.lCancel)
            break
        sRelDir := aPending[++iPendingIndex]
        sDirLong := sRelDir = "" ? sRootLong : sRootLong "\" sRelDir
        oApp.iFolderCount++
        hFindHandle := DllCall("FindFirstFileExW", "Str", sDirLong "\*", "Int", 1, "Ptr", oFindData, "Int", 0, "Ptr", 0, "UInt", 2, "Ptr")
        if (hFindHandle = -1) {
            iLastError := A_LastError
            if (iLastError != 2 && iLastError != 18)   ; not found / no more files: an empty folder
                paErrors.Push((sRelDir = "" ? fsLoc("rootLabel") : sRelDir) " — " OSError(iLastError).Message)
            continue
        }
        try {
            loop {
                sName := StrGet(oFindData.Ptr + 44, 260, "UTF-16")
                if (sName != "." && sName != "..") {
                    sRelPath := sRelDir = "" ? sName : sRelDir "\" sName
                    iAttributes := NumGet(oFindData, 0, "UInt")
                    if (iAttributes & 0x10) {
                        iReparseTag := (iAttributes & 0x400) ? NumGet(oFindData, 36, "UInt") : 0
                        ; MOUNT_POINT (junction), SYMLINK, LX_SYMLINK: not followed; cloud folders are
                        lIsLink := (iReparseTag = 0xA0000003 || iReparseTag = 0xA000000C || iReparseTag = 0xA000001D)
                        if (plRecurse && !lIsLink && !flFolderExcluded(sRelPath, sName, poRules)
                            && flFolderMayHoldIncludes(sRelPath, poRules.aInclude))
                            aPending.Push(sRelPath)
                    } else if ((sExtension := fsExtension(sName)) != "" && oExtensionAlgorithms.Has(sExtension))
                        aFound.Push({sRel: sRelPath, sAlgorithm: oExtensionAlgorithms[sExtension]})
                    else if IsObject(paOthers)   ; WIN32_FIND_DATAW: ftLastWriteTime at 20, nFileSizeHigh/Low at 28/32
                        paOthers.Push({sRel: sRelPath, iSize: (NumGet(oFindData, 28, "UInt") << 32) | NumGet(oFindData, 32, "UInt")
                            , tModifiedFiletime: NumGet(oFindData, 20, "Int64"), iAttr: iAttributes})
                }
            } until !DllCall("FindNextFileW", "Ptr", hFindHandle, "Ptr", oFindData)
        } finally {
            DllCall("FindClose", "Ptr", hFindHandle)
        }
        fShowProgress(fsLoc("progScan", oApp.iFolderCount, aFound.Length, sRelDir))
    }
    return aFound
}

; Reads one checksum file and appends one row per entry to paRows: a "sidecar" row when the file has a single
; entry whose file is in the same folder, otherwise "list" rows. Entries of original archives (lOriginal) do not
; count for that and are always "list" rows. Updates the counters in poStats and appends
; read errors to paErrors.
;   psRoot - search root; poFound - {sRel, sAlgorithm} from faFindChecksumFiles; paRows - row array;
;   poStats - counters {iSidecars, iDatesDiffer, iLists, iListEntries, iNoEntries, iUnreadable}; paErrors - errors.
fAddChecksumFileRows(psRoot, poFound, paRows, poStats, paErrors) {
    sSumPath := psRoot "\" poFound.sRel
    oParsed := foParseChecksumFile(sSumPath)
    if (oParsed.sError != "") {
        poStats.iUnreadable++
        paErrors.Push(poFound.sRel " — " oParsed.sError)
        return
    }
    if !oParsed.aEntries.Length {
        poStats.iNoEntries++
        return
    }
    sFolder := fsParentPath(sSumPath)
    aRefPaths := [], iOwnEntries := 0, sOwnPath := ""
    for oEntry in oParsed.aEntries {
        aRefPaths.Push(fsResolveReference(sSumPath, sFolder, oEntry.sName))
        if !oEntry.lOriginal
            iOwnEntries++, sOwnPath := aRefPaths[A_Index]
    }
    lSidecar := iOwnEntries = 1 && sOwnPath != "" && fsParentPath(sOwnPath) = sFolder
    oSumInfo := foQueryFile(sSumPath)
    for iEntry, oEntry in oParsed.aEntries {
        oRow := foMakeRow(lSidecar && !oEntry.lOriginal ? "sidecar" : "list", sSumPath, oSumInfo, oParsed.aEntries.Length, oEntry
            , aRefPaths[iEntry], poFound.sAlgorithm, oParsed.sNewline)
        oRow.lOriginal := oEntry.lOriginal
        paRows.Push(oRow)
        if flDatesDiffer(oRow)
            poStats.iDatesDiffer++
    }
    if lSidecar
        poStats.iSidecars++
    else
        poStats.iLists++, poStats.iListEntries += oParsed.aEntries.Length
}

; Builds a grid row object for one entry of a checksum file and returns it.
;   psKind - "sidecar" or "list"; psSumPath - full path of the checksum file; poSumInfo - foQueryFile of it;
;   piSumEntries - number of entries in it; poEntry - parsed line (foParseChecksumLine); psRefPath - full path
;   of the referenced file ("" = unknown); psExtensionAlgorithm - algorithm given by the checksum file's
;   extension; psNewline - line ending used by the checksum file.
foMakeRow(psKind, psSumPath, poSumInfo, piSumEntries, poEntry, psRefPath, psExtensionAlgorithm, psNewline) {
    oRefInfo := foQueryFile(psRefPath)
    return {sKind: psKind, sSumPath: psSumPath, sSumRel: fsRelativeToRoot(psSumPath), iSumEntries: piSumEntries
        , tSumModifiedFiletime: poSumInfo.tModifiedFiletime
        , sRefPath: psRefPath, sRefRel: psRefPath = "" ? "" : fsRelativeToRoot(psRefPath)
        , lRefInside: psRefPath != "" && fsRelativeToRoot(psRefPath) != psRefPath
        , lRefExists: oRefInfo.lExists, iRefSize: oRefInfo.iSize, tRefModifiedFiletime: oRefInfo.tModifiedFiletime, iRefAttr: oRefInfo.iAttr
        , sAlgorithm: fsResolveAlgorithm(psExtensionAlgorithm, poEntry.sTag, StrLen(poEntry.sHash)), sHash: poEntry.sHash
        , sStyle: poEntry.sStyle, sSeparator: poEntry.sSeparator, sTag: poEntry.sTag, sNewline: psNewline
        , aAction: "", aVerify: "", lHashBad: false, lCheck: false, lOriginal: false}
}

; Appends a "none" row (file without checksum) to paRows for every listed file that no checksum entry refers
; to, and returns how many were added. Filters are not applied here: the rows are filtered like any other.
;   psRoot - search root; paOthers - files from faFindChecksumFiles ({sRel, iSize, tModifiedFiletime, iAttr});
;   paRows - row array, already holding the checksum entries.
fAddUnlistedRows(psRoot, paOthers, paRows) {
    oReferenced := Map()
    oReferenced.CaseSense := false   ; Windows paths are case-insensitive
    for oRow in paRows
        if (oRow.sRefPath != "")
            oReferenced[oRow.sRefPath] := true
    iAddedCount := 0
    for oOther in paOthers {
        sRefPath := psRoot "\" oOther.sRel
        if oReferenced.Has(sRefPath)
            continue
        paRows.Push({sKind: "none", sSumPath: "", sSumRel: "", iSumEntries: 0, tSumModifiedFiletime: 0
            , sRefPath: sRefPath, sRefRel: oOther.sRel, lRefInside: true
            , lRefExists: true, iRefSize: oOther.iSize, tRefModifiedFiletime: oOther.tModifiedFiletime, iRefAttr: oOther.iAttr
            , sAlgorithm: "", sHash: "", sStyle: "gnu", sSeparator: "  ", sTag: "", sNewline: "`r`n"
            , aAction: "", aVerify: "", lHashBad: false, lCheck: false, lOriginal: false})
        iAddedCount++
    }
    return iAddedCount
}

; Resolves the file an entry refers to and returns its full path ("" when it cannot be known).
; A bare hash (no name) refers to the checksum file's name without its extension (movie.mkv.md5 -> movie.mkv);
; names may use \ or /, be relative to the checksum file's folder (with ..) or absolute; an absolute path that
; does not exist is looked up by name in the checksum file's folder (lists made on another machine).
;   psSumPath - full path of the checksum file; psFolder - its folder; psName - name as written in the line.
fsResolveReference(psSumPath, psFolder, psName) {
    if (psName = "") {
        iDot := InStr(psSumPath, ".", , -1)   ; last "." with no "\" after it
        return (iDot && !InStr(SubStr(psSumPath, iDot), "\")) ? SubStr(psSumPath, 1, iDot - 1) : ""
    }
    sName := StrReplace(psName, "/", "\")
    lAbsolute := (flHasDrivePrefix(sName) && SubStr(sName, 3, 1) = "\") || SubStr(sName, 1, 2) = "\\"
    if (!lAbsolute) {
        while (SubStr(sName, 1, 2) = ".\")
            sName := SubStr(sName, 3)
        sName := LTrim(sName, "\")
    }
    sCandidate := fsFullPath(lAbsolute ? sName : psFolder "\" sName)
    if (lAbsolute && (sCandidate = "" || !foQueryFile(sCandidate).lExists)) {
        sLocalPath := psFolder "\" fsFileName(sName)
        if foQueryFile(sLocalPath).lExists
            return sLocalPath
    }
    return sCandidate
}

; Returns the algorithm of an entry: its BSD tag when there is one (normalized: SHA-256 -> SHA256,
; XXH3_64 -> XXH3...), else the checksum file's extension algorithm when the hash has its length, else "".
;   psExtensionAlgorithm - algorithm given by the extension; psTag - BSD tag ("" = none);
;   piHexLength - number of hex digits of the hash.
fsResolveAlgorithm(psExtensionAlgorithm, psTag, piHexLength) {
    if (psTag != "") {
        sName := StrUpper(StrReplace(psTag, "_", "-"))
        sName := RegExReplace(sName, "^SHA-?(1|256|512)$", "SHA$1")
        sName := RegExReplace(sName, "^SHA3-?(256|512)$", "SHA3-$1")
        sName := RegExReplace(sName, "^CRC-?32$", "CRC32")
        sName := RegExReplace(sName, "^XXH3(?:-64)?$", "XXH3")
        sName := RegExReplace(sName, "^XXH3-128$", "XXH128")
        return oAlgorithms.Has(sName) && oAlgorithms[sName].iHexLength = piHexLength ? sName : ""
    }
    return oAlgorithms[psExtensionAlgorithm].iHexLength = piHexLength ? psExtensionAlgorithm : ""
}

; ----------------------------------------------------------------------------- checksum file parsing
; Reads and parses a checksum file. Returns {sError ("" = read), aEntries (foParseChecksumLine objects),
; iInvalid (lines not understood), sNewline (`r`n or `n, as used by the file), aOriginals (faParseOriginals
; objects)}. Each entry also gets lOriginal (flIsOriginalEntry). A bare hash is only accepted as the single
; entry of the file.
;   psPath - full path of the checksum file.
foParseChecksumFile(psPath) {
    oResult := {sError: "", aEntries: [], iInvalid: 0, sNewline: "`r`n", aOriginals: []}
    sText := fsReadTextFile(fsLongPath(psPath), &sError)
    if (sError != "") {
        oResult.sError := sError
        return oResult
    }
    oResult.sNewline := InStr(sText, "`r`n") || !InStr(sText, "`n") ? "`r`n" : "`n"
    lSfvFirst := SubStr(psPath, -4) = ".sfv"
    iBareCount := 0
    Loop Parse sText, "`n", "`r" {
        sTrimmed := Trim(A_LoopField)
        if (sTrimmed = "" || InStr(";#", SubStr(sTrimmed, 1, 1))) {
            for oOriginal in faParseOriginals(sTrimmed)
                oResult.aOriginals.Push(oOriginal)
            continue
        }
        oEntry := foParseChecksumLine(LTrim(A_LoopField), sTrimmed, lSfvFirst)
        if !oEntry {
            oResult.iInvalid++
            continue
        }
        iBareCount += oEntry.sStyle = "bare"
        oResult.aEntries.Push(oEntry)
    }
    if (iBareCount && oResult.aEntries.Length > 1) {   ; bare hashes only make sense alone
        aNamed := []
        for oEntry in oResult.aEntries
            if (oEntry.sStyle != "bare")
                aNamed.Push(oEntry)
        oResult.aEntries := aNamed, oResult.iInvalid += iBareCount
    }
    for oEntry in oResult.aEntries
        oEntry.lOriginal := flIsOriginalEntry(oEntry, oResult.aOriginals)
    return oResult
}

; Reads the comment line written by ArchiveRepacker about the original archives:
;   ; Original before ArchiveRepacker: name.zip | 123 bytes | Password … | MD5 … | SHA-1 … | SHA-256 … || older.rar | …
; ("|" cannot be part of a Windows file name; in a password it is written "\|", as in the password box; no
; Password field when there was none). Returns [{sName, iSize, sPassword, oHashes: Map(algorithm as displayed
; -> lowercase hash)}], empty for any other comment. No RegEx (PCRE -10 safe).
;   psLine - comment line without leading/trailing spaces.
faParseOriginals(psLine) {
    aFound := []
    if (SubStr(psLine, 1, StrLen(sOriginalMark)) != sOriginalMark)
        return aFound
    for sOriginal in StrSplit(SubStr(psLine, StrLen(sOriginalMark) + 1), " || ") {
        aFields := StrSplit(sOriginal, " | ")
        if (aFields.Length < 3 || aFields[1] = "")
            continue
        sSize := StrReplace(aFields[2], " bytes", "")
        oOriginal := {sName: aFields[1], iSize: IsDigit(sSize) && sSize != "" ? Integer(sSize) : -1, sPassword: "", oHashes: Map()}
        for iField, sField in aFields
            if (iField > 2 && SubStr(sField, 1, 9) == "Password ")
                oOriginal.sPassword := StrReplace(SubStr(sField, 10), "\|", "|")
            else if (iField > 2 && (iSpace := InStr(sField, " ")))
                oOriginal.oHashes[SubStr(sField, 1, iSpace - 1)] := StrLower(Trim(SubStr(sField, iSpace + 1)))
        aFound.Push(oOriginal)
    }
    return aFound
}

; Tells whether a checksum entry is the line of an original archive (same name and one of its hashes), kept
; for reference: that file is normally no longer in the folder.
;   poEntry - parsed entry; paOriginals - faParseOriginals objects.
flIsOriginalEntry(poEntry, paOriginals) {
    for oOriginal in paOriginals
        if (oOriginal.sName = poEntry.sName)
            for sDisplay, sHash in oOriginal.oHashes
                if (sHash = poEntry.sHash)
                    return true
    return false
}

; Parses one checksum line and returns {sName, sHash, sTag, sStyle, sSeparator}, or "" when it is not
; understood. Styles: "sfv" (name crc32), "bsd" (TAG (name) = hash), "gnu" (hash, separator, name; a leading
; "\" marks escaped names; xxhsum's "XXH3_" prefix is removed and becomes the tag) and "bare" (hash only).
;   psLine - line without leading spaces; psTrimmed - line without leading/trailing spaces;
;   plSfvFirst - true for .sfv files (the SFV form is tried first).
; Both lines are wrapped in Chr(1) marks (\x01 in the patterns) before RegEx: a name may start or end with a
; character that AutoHotkey's PCRE refuses at the edges of a subject (see flRegExSafe).
foParseChecksumLine(psLine, psTrimmed, plSfvFirst) {
    psLine := Chr(1) psLine Chr(1), psTrimmed := Chr(1) psTrimmed Chr(1)
    if (plSfvFirst && RegExMatch(psTrimmed, "^\x01(.+?)\s+([0-9A-Fa-f]{8})\x01$", &oMatch))
        return {sName: oMatch[1], sHash: oMatch[2], sTag: "", sStyle: "sfv", sSeparator: " "}
    if RegExMatch(psTrimmed, "^\x01([A-Za-z][A-Za-z0-9_/-]*) ?\((.*)\) ?= ?([0-9A-Fa-f]+)\x01$", &oMatch)
        return flValidHexLength(StrLen(oMatch[3])) ? {sName: oMatch[2], sHash: oMatch[3], sTag: oMatch[1], sStyle: "bsd", sSeparator: ""} : ""
    if RegExMatch(psLine, "^\x01(\\?)(XXH3_)?([0-9A-Fa-f]+)(  | \*| |\t)(.+)\x01$", &oMatch) && flValidHexLength(StrLen(oMatch[3])) {
        sName := RTrim(oMatch[5], " `t")
        if (oMatch[1] = "\")   ; GNU escaping: \\ -> \, \n -> new line, \r -> carriage return
            sName := StrReplace(StrReplace(StrReplace(StrReplace(sName, "\\", Chr(1)), "\n", "`n"), "\r", "`r"), Chr(1), "\")
        return {sName: sName, sHash: oMatch[3], sTag: oMatch[2] != "" ? "XXH3" : "", sStyle: "gnu", sSeparator: oMatch[4]}
    }
    if (RegExMatch(psTrimmed, "^\x01(XXH3_)?([0-9A-Fa-f]+)\x01$", &oMatch) && flValidHexLength(StrLen(oMatch[2])))
        return {sName: "", sHash: oMatch[2], sTag: oMatch[1] != "" ? "XXH3" : "", sStyle: "bare", sSeparator: "  "}
    if (!plSfvFirst && RegExMatch(psTrimmed, "^\x01(.+?)\s+([0-9A-Fa-f]{8})\x01$", &oMatch))
        return {sName: oMatch[1], sHash: oMatch[2], sTag: "", sStyle: "sfv", sSeparator: " "}
    return ""
}

; Tells whether a number of hex digits is the length of a supported digest (8, 16, 32, 40, 64 or 128).
;   piLength - number of hex digits.
flValidHexLength(piLength) => InStr(",8,16,32,40,64,128,", "," piLength ",") > 0

; Reads a whole text file (UTF-16 LE with BOM, UTF-8 with or without BOM, else ANSI) and returns its text;
; on failure returns "" and sets psError.
;   psPathLong - full long path; psError - output: error message ("" on success).
fsReadTextFile(psPathLong, &psError) {
    psError := ""
    hFileHandle := fhOpenForRead(psPathLong)
    if (hFileHandle = -1) {
        psError := OSError(A_LastError).Message
        return ""
    }
    try {
        iSize := 0
        DllCall("GetFileSizeEx", "Ptr", hFileHandle, "Int64*", &iSize)
        if (iSize > iMaxChecksumFileBytes) {
            psError := fsLoc("errTooLarge", fsFormatBytes(iSize))
            return ""
        }
        oData := Buffer(iSize + 2, 0)   ; two zero bytes terminate the text in any encoding
        if (iSize && !flReadAt(hFileHandle, 0, oData, iSize)) {
            psError := OSError(A_LastError).Message
            return ""
        }
    } finally {
        DllCall("CloseHandle", "Ptr", hFileHandle)
    }
    if (iSize >= 2 && NumGet(oData, 0, "UShort") = 0xFEFF)
        return StrGet(oData.Ptr + 2, "UTF-16")
    if (iSize >= 3 && NumGet(oData, 0, "UShort") = 0xBBEF && NumGet(oData, 2, "UChar") = 0xBF)
        return StrGet(oData.Ptr + 3, "UTF-8")
    ; MB_ERR_INVALID_CHARS: 0 when the bytes are not valid UTF-8 (then the ANSI code page is used)
    lValidUtf8 := !iSize || DllCall("MultiByteToWideChar", "UInt", 65001, "UInt", 8, "Ptr", oData, "Int", iSize, "Ptr", 0, "Int", 0)
    return StrGet(oData, lValidUtf8 ? "UTF-8" : "CP0")
}

; Creates a new text file (never replaces an existing one) holding psText in UTF-8 without BOM.
; Returns "" or an error message.
;   psPathLong - full long path of the new file; psText - its content.
fsWriteNewTextFile(psPathLong, psText) {
    iByteCount := StrPut(psText, "UTF-8") - 1
    oData := Buffer(iByteCount + 1)
    StrPut(psText, oData, "UTF-8")
    ; GENERIC_WRITE, no sharing, CREATE_NEW, FILE_ATTRIBUTE_NORMAL
    hFileHandle := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x40000000, "UInt", 0, "Ptr", 0, "UInt", 1, "UInt", 0x80, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return OSError(A_LastError).Message
    iWritten := 0
    lSucceeded := DllCall("WriteFile", "Ptr", hFileHandle, "Ptr", oData, "UInt", iByteCount, "UInt*", &iWritten, "Ptr", 0) && iWritten = iByteCount
    iLastError := A_LastError
    DllCall("CloseHandle", "Ptr", hFileHandle)
    if lSucceeded
        return ""
    DllCall("DeleteFileW", "Str", psPathLong)   ; no half-written sidecar
    return OSError(iLastError).Message
}

; ----------------------------------------------------------------------------- filters
; Parses the filter box. Returns {aInclude, aExclude}, arrays of rules {sRegex, lDirOnly, lAnchored}.
; Plain lines include, lines starting with - or ! exclude; # and ; start comments.
;   psText - filter box text.
foParseFilterRules(psText) {
    oRules := {aInclude: [], aExclude: []}
    Loop Parse psText, "`n", "`r" {
        sLine := Trim(A_LoopField)
        if (sLine = "" || InStr("#;", SubStr(sLine, 1, 1)))
            continue
        lExclude := InStr("-!", SubStr(sLine, 1, 1)) > 0
        if lExclude
            sLine := Trim(SubStr(sLine, 2))
        if (oRule := foMakeRule(sLine))
            (lExclude ? oRules.aExclude : oRules.aInclude).Push(oRule)
    }
    return oRules
}

; Converts one rule text into {sRegex, sPattern, lDirOnly, lAnchored}, or "" when it is empty.
; A trailing \ or / makes a FOLDER rule; a \ in the middle (or at the start) anchors it to the searched folder,
; otherwise it matches names at any level.
;   psPattern - rule text without the -/! prefix, e.g. "*.mkv", "\2024\", "docs\*.iso".
foMakeRule(psPattern) {
    sPattern := StrReplace(psPattern, "/", "\")
    lDirOnly := SubStr(sPattern, -1) = "\"
    sPattern := RTrim(sPattern, "\")
    lAnchored := InStr(sPattern, "\") > 0
    sPattern := LTrim(sPattern, "\")
    return sPattern = "" ? "" : {sRegex: "i)^" fsPatternToRegex(sPattern) "$", sPattern: sPattern, lDirOnly: lDirOnly, lAnchored: lAnchored}
}

; Converts a wildcard pattern (*, ?, **) into an equivalent regular expression (without anchors).
;   psPattern - rule text without leading/trailing backslashes, e.g. "docs\*.iso".
fsPatternToRegex(psPattern) {
    sRegex := "", iPosition := 1, iLength := StrLen(psPattern)
    while (iPosition <= iLength) {
        sCharacter := SubStr(psPattern, iPosition, 1)
        if (sCharacter = "*") {
            if (SubStr(psPattern, iPosition + 1, 1) = "*") {
                if (SubStr(psPattern, iPosition + 2, 1) = "\")
                    sRegex .= "(?:.*\\)?", iPosition += 3   ; **\ = zero or more folders
                else
                    sRegex .= ".*", iPosition += 2
                continue
            }
            sRegex .= "[^\\]*"
        } else if (sCharacter = "?")
            sRegex .= "[^\\]"
        else if InStr("\.^$+()[]{}|", sCharacter)
            sRegex .= "\" sCharacter
        else
            sRegex .= sCharacter
        iPosition++
    }
    return sRegex
}

; Tells whether a rule matches a file path: file rules test the name (or the whole relative path when
; anchored); folder rules test every folder the file is in (its name, or its relative path when anchored).
;   poRule - foMakeRule output; psRelPath - file path relative to the searched folder (or full path when outside).
flRuleMatches(poRule, psRelPath) {
    if (psRelPath = "")
        return false
    aParts := StrSplit(psRelPath, "\")
    if !poRule.lDirOnly
        return flRuleTest(poRule, poRule.lAnchored ? psRelPath : aParts[aParts.Length])
    sPrefix := ""
    Loop aParts.Length - 1 {
        sPrefix .= (A_Index > 1 ? "\" : "") aParts[A_Index]
        if flRuleTest(poRule, poRule.lAnchored ? sPrefix : aParts[A_Index])
            return true
    }
    return false
}

; Tells whether a name or relative path matches one rule. Uses the rule's RegEx; when PCRE refuses the
; subject (see flRegExSafe), falls back to flWildcardMatch, which gives the same answer without PCRE.
;   poRule - foMakeRule output; psSubject - name or relative path.
flRuleTest(poRule, psSubject) {
    if flRegExSafe(psSubject)
        try return RegExMatch(psSubject, poRule.sRegex) > 0
    return flWildcardMatch(psSubject, poRule.sPattern, 1, 1)
}

; Built-in wildcard matcher, equivalent to fsPatternToRegex: * = any text without "\", ? = one
; character other than "\", **\ = zero or more folders, ** = any text; the whole subject must match;
; letters compare case-insensitively.
;   psText - subject; psPattern - rule text; piText/piPattern - 1-based positions (recursion).
flWildcardMatch(psText, psPattern, piText, piPattern) {
    iTextLength := StrLen(psText), iPatternLength := StrLen(psPattern)
    while (piPattern <= iPatternLength) {
        sCharacter := SubStr(psPattern, piPattern, 1)
        if (sCharacter = "*") {
            if (SubStr(psPattern, piPattern + 1, 1) = "*") {
                if (SubStr(psPattern, piPattern + 2, 1) = "\") {   ; **\ = zero or more folders
                    if flWildcardMatch(psText, psPattern, piText, piPattern + 3)
                        return true
                    iSlash := piText
                    while (iSlash := InStr(psText, "\", , iSlash)) {
                        if flWildcardMatch(psText, psPattern, iSlash + 1, piPattern + 3)
                            return true
                        iSlash++
                    }
                    return false
                }
                Loop iTextLength - piText + 2   ; ** = any text, "\" included
                    if flWildcardMatch(psText, psPattern, piText + A_Index - 1, piPattern + 2)
                        return true
                return false
            }
            iNext := piText   ; * = any text without "\"
            loop {
                if flWildcardMatch(psText, psPattern, iNext, piPattern + 1)
                    return true
                if (iNext > iTextLength || SubStr(psText, iNext, 1) = "\")
                    return false
                iNext++
            }
        }
        if (piText > iTextLength)
            return false
        sTextCharacter := SubStr(psText, piText, 1)
        if (sCharacter = "?" ? sTextCharacter = "\" : StrCompare(sTextCharacter, sCharacter, "Locale") != 0)
            return false
        piText++, piPattern++
    }
    return piText > iTextLength
}

; Tells whether a folder found while searching matches a folder exclusion (it is then not entered).
;   psRelPath - folder path relative to the root; psName - folder name; poRules - foParseFilterRules output.
flFolderExcluded(psRelPath, psName, poRules) {
    for oRule in poRules.aExclude
        if (oRule.lDirOnly && flRuleTest(oRule, oRule.lAnchored ? psRelPath : psName))
            return true
    return false
}

; Tells whether a folder can hold something the includes keep, so the search can skip the folders that cannot.
; True when there are no includes, when one is not anchored (it matches names at any level), when the folder
; matches a folder include or is inside one, or when the folder path matches the leading parts of an
; anchored include (a part with ** spans any number of folders, so it always counts as a match).
; E.g. with only \_2026*\ : "_2026a" and "_2026a\sub" -> true, "Other" -> false (its subfolders are not searched).
;   psRelPath - folder path relative to the root; paIncludes - aInclude of foParseFilterRules.
flFolderMayHoldIncludes(psRelPath, paIncludes) {
    if !paIncludes.Length
        return true
    aFolderParts := StrSplit(psRelPath, "\")
    for oRule in paIncludes {
        if !oRule.lAnchored
            return true
        aRuleParts := StrSplit(oRule.sPattern, "\")
        for sFolderPart in aFolderParts {
            if (A_Index > aRuleParts.Length)
                break   ; every part of the rule matched a folder above: inside an included folder
            if InStr(aRuleParts[A_Index], "**")
                return true
            if !flWildcardMatch(sFolderPart, aRuleParts[A_Index], 1, 1)
                continue 2   ; this rule cannot match in this folder
        }
        if (oRule.lDirOnly || aFolderParts.Length < aRuleParts.Length)
            return true   ; folder rule: this folder or one above it matches; file rule: the file can be deeper
    }
    return false
}

; Tells whether a row passes the filters: type check boxes ("Show sidecars", "Show list entries", "Show
; files without checksum"), "Show missing files", "Show sidecars with equal dates", size range and filter rules
; (neither its file nor its checksum file matches an exclusion and, when there are inclusions, one of them matches).
;   poRow - row object.
flRowVisible(poRow) {
    if !(poRow.sKind = "sidecar" ? oUi.chkShowSidecars.Value : poRow.sKind = "list" ? oUi.chkShowLists.Value : oUi.chkShowUnlisted.Value)
        return false
    if (!poRow.lRefExists && !oUi.chkShowMissing.Value)
        return false
    if (!oUi.chkShowEqual.Value && poRow.sKind = "sidecar" && poRow.lRefExists && !fiRowDelta(poRow))
        return false
    if (poRow.lRefExists && (poRow.iRefSize < oApp.iMinBytes || (oApp.iMaxBytes >= 0 && poRow.iRefSize > oApp.iMaxBytes)))
        return false
    for oRule in oApp.oRules.aExclude
        if (flRuleMatches(oRule, poRow.sRefRel) || flRuleMatches(oRule, poRow.sSumRel))
            return false
    if !oApp.oRules.aInclude.Length
        return true
    for oRule in oApp.oRules.aInclude
        if (flRuleMatches(oRule, poRow.sRefRel) || flRuleMatches(oRule, poRow.sSumRel))
            return true
    return false
}

; Filter box (600 ms after the last key), "Clear filters" and the type check boxes: refilters the grid.
fOnFiltersChanged(*) {
    if (oApp.lBusy || !oApp.aRows.Length)
        return
    fRebuildGrid()
    fUpdateButtonStates()
    fSetStatus(fsGridSummary())
}

; "Show files without checksum" check box: refilters the grid; when it is turned on and the last search did
; not list the other files, says that a new search is needed.
fOnShowUnlistedClick(*) {
    if (oUi.chkShowUnlisted.Value && !oApp.lUnlistedCollected && oApp.aRows.Length && !oApp.lBusy) {
        fSetStatus(fsLoc("sbSearchAgain"))
        return
    }
    fOnFiltersChanged()
}

; Adds a filter line from the grid context menu and refilters the grid. The same pattern with the opposite
; meaning (include vs. exclude) is removed first, so the menu can also undo an earlier choice.
;   psRule - pattern, e.g. "*.mkv"; plExclude - true to add it as an exclusion ("-" prefix).
fAddFilterLine(psRule, plExclude, *) {
    aKept := [], lPresent := false
    Loop Parse oUi.edRules.Value, "`n", "`r" {
        sLine := Trim(A_LoopField)
        if (sLine = "")
            continue
        lLineExclude := InStr("-!", SubStr(sLine, 1, 1)) > 0
        if ((lLineExclude ? Trim(SubStr(sLine, 2)) : sLine) = psRule) {
            if (lLineExclude != plExclude)
                continue   ; opposite rule: removed
            lPresent := true
        }
        aKept.Push(sLine)
    }
    if !lPresent
        aKept.Push((plExclude ? "-" : "") psRule)
    oUi.edRules.Value := fsJoinArray(aKept, "`r`n")
    fRebuildGrid()
    fUpdateButtonStates()
    fSetStatus(fsLoc("sbRuleAdded", (plExclude ? "-" : "") psRule, fsGridSummary()))
}

; Returns the context-menu filter suggestions for a row: [[label key, pattern], ...] for the file's name,
; extension and folder and the checksum file's name, extension and folder.
;   poRow - row object.
faRuleSuggestions(poRow) {
    aSuggestions := []
    if (poRow.sRefPath != "") {
        sRefName := fsFileName(poRow.sRefPath)
        aSuggestions.Push(["ctxRefName", sRefName])
        if ((sExtension := fsExtension(sRefName, 2)) != "")
            aSuggestions.Push(["ctxRefExt", "*." sExtension])
    }
    sRefDir := poRow.lRefInside ? fsParentPath(poRow.sRefRel) : ""
    if (sRefDir != "" && sRefDir != poRow.sRefRel)
        aSuggestions.Push(["ctxRefDir", "\" sRefDir "\"])
    if (poRow.sSumPath = "")   ; file without checksum
        return aSuggestions
    sSumName := fsFileName(poRow.sSumPath)
    aSuggestions.Push(["ctxSumName", sSumName])
    if ((sExtension := fsExtension(sSumName, 2)) != "")
        aSuggestions.Push(["ctxSumExt", "*." sExtension])
    sSumDir := fsParentPath(poRow.sSumRel)
    if (sSumDir != poRow.sSumRel && sSumDir != sRefDir)
        aSuggestions.Push(["ctxSumDir", "\" sSumDir "\"])
    return aSuggestions
}

; ----------------------------------------------------------------------------- grid
; Refills the grid with the rows that pass the filters, keeping the check state of every row (rows hidden by
; a filter come back with their state). Returns the number of rows shown.
fRebuildGrid() {
    fSnapshotChecks()
    oApp.oRules := foParseFilterRules(oUi.edRules.Value)
    oApp.lBulkCheck := true
    oUi.lv.Opt("-Redraw")
    oUi.lv.Delete()
    for iIndex, oRow in oApp.aRows
        if flRowVisible(oRow)
            oUi.lv.Add(oRow.lCheck ? "Check" : "", faRowFields(oRow, iIndex)*)
    oUi.lv.Opt("+Redraw")
    oApp.lBulkCheck := false
    fApplyColumnLayout()
    return oUi.lv.GetCount()
}

; Stores the check state of every row shown in the grid in its row object (lCheck).
fSnapshotChecks() {
    Loop oUi.lv.GetCount()
        oApp.aRows[Integer(oUi.lv.GetText(A_Index, iIndexColumn))].lCheck := false
    for iIndex in faCheckedIndexes()
        oApp.aRows[iIndex].lCheck := true
}

; Returns the oApp.aRows indexes of the checked grid rows, in grid order.
faCheckedIndexes() {
    aIndexes := [], iGridRow := 0
    while (iGridRow := oUi.lv.GetNext(iGridRow, "C"))
        aIndexes.Push(Integer(oUi.lv.GetText(iGridRow, iIndexColumn)))
    return aIndexes
}

; Returns a Map from oApp.aRows index to grid row number, for updating rows during an operation (the grid
; must not be sorted meanwhile: "+NoSort").
foGridRowMap() {
    oRowMap := Map()
    Loop oUi.lv.GetCount()
        oRowMap[Integer(oUi.lv.GetText(A_Index, iIndexColumn))] := A_Index
    return oRowMap
}

; Redraws one row in the grid, when it is shown.
;   piIndex - index in oApp.aRows; poRowMap - foGridRowMap output.
fRefreshRow(piIndex, poRowMap) {
    if poRowMap.Has(piIndex)
        oUi.lv.Modify(poRowMap[piIndex], "", faRowFields(oApp.aRows[piIndex], piIndex)*)
}

; Returns the grid cells of a row: status, type, file, checksum file, algorithm, size, the two modified
; dates, Δ (checksum − file, sidecars only), hash check, and the hidden index and byte columns.
;   poRow - row object; piIndex - its index in oApp.aRows.
faRowFields(poRow, piIndex) {
    lFraction := oUi.chkSubSecond.Value
    sDeltaText := ""
    if (poRow.sKind = "sidecar" && poRow.lRefExists)
        sDeltaText := fsFormatDelta(fiRowDelta(poRow), lFraction)
    return [fsNoteText(faRowStatus(poRow))
        , poRow.lOriginal ? fsLoc("kindOriginal") : poRow.sKind = "sidecar" ? fsLoc("kindSidecar") : poRow.sKind = "list" ? fsLoc("kindList", poRow.iSumEntries) : fsLoc("kindNone")
        , poRow.sRefRel, poRow.sSumRel, fsAlgorithmText(poRow)
        , poRow.lRefExists ? fsFormatBytes(poRow.iRefSize) : ""
        , poRow.lRefExists ? fsFileTimeToText(poRow.tRefModifiedFiletime, lFraction) : ""
        , poRow.sSumPath != "" ? fsFileTimeToText(poRow.tSumModifiedFiletime, lFraction) : ""
        , sDeltaText, fsNoteText(poRow.aVerify), piIndex, poRow.lRefExists ? poRow.iRefSize : -1, ""]
}

; Returns the status note of a row: the outcome of the last action on it, otherwise its state (file missing,
; dates equal/different for sidecars, "listed" for list entries).
;   poRow - row object.
faRowStatus(poRow) {
    if IsObject(poRow.aAction)
        return poRow.aAction
    if (poRow.sKind = "none")
        return ["stNoChecksum"]
    if !poRow.lRefExists
        return [poRow.lOriginal ? "stOriginalGone" : "stRefMissing"]
    if (poRow.sKind = "list")
        return ["stListed"]
    return [fiRowDelta(poRow) ? "stDatesDiffer" : "stDatesEqual"]
}

; Returns the algorithm shown for a row, e.g. "SHA-256", or "? (n hex digits)" when unknown.
;   poRow - row object.
fsAlgorithmText(poRow) => poRow.sAlgorithm != "" ? oAlgorithms[poRow.sAlgorithm].sDisplay
    : poRow.sHash = "" ? "" : fsLoc("algoUnknown", StrLen(poRow.sHash))

; Returns the modified-date difference of a sidecar row (checksum − file) in 100 ns units, in whole seconds
; unless "Consider fractions of a second" is checked.
;   poRow - row object.
fiRowDelta(poRow) => fiTimeDelta(poRow.tRefModifiedFiletime, poRow.tSumModifiedFiletime, oUi.chkSubSecond.Value)

; Tells whether a row is a sidecar whose modified date differs from its file's.
;   poRow - row object.
flDatesDiffer(poRow) => poRow.sKind = "sidecar" && poRow.lRefExists && fiRowDelta(poRow) != 0

; Returns the grid summary text, e.g. "12 row(s) shown, 3 hidden by the filters (size: no limits)".
fsGridSummary() => fsLoc("gridShown", oUi.lv.GetCount(), oApp.aRows.Length - oUi.lv.GetCount(), fsSizeRangeText())

; Fits the grid columns to their content, header and a sample of their usual text (paths are capped so
; the other columns stay visible).
fApplyColumnLayout() {
    lFraction := oUi.chkSubSecond.Value
    sDateSample := fsFileTimeToText(133000000000000000, lFraction)
    fFitColumn(1, fsLoc("stDatesDiffer"))
    fFitColumn(2, fsLoc("kindList", 9999))
    fFitColumn(3, "", 420)
    fFitColumn(4, "", 360)
    fFitColumn(5, "SHA3-512")
    fFitColumn(iSizeColumn, fsFormatBytes(1047552))
    fFitColumn(7, sDateSample)
    fFitColumn(8, sDateSample)
    fFitColumn(iDeltaColumn, fsFormatDelta(-1234 * 864000000000 - 863990000000, lFraction))
    fFitColumn(10, fsLoc("vfOk"), 600)
}

; Sets a grid column to the largest of: its content, its header and a sample of the text it will show,
; optionally capped.
;   piColumn - 1-based column number; psSample - typical (widest) cell text ("" = none);
;   piMaxWidth - largest width in pixels (0 = no cap).
fFitColumn(piColumn, psSample, piMaxWidth := 0) {
    oUi.lv.ModifyCol(piColumn, "Auto")      ; fits the content
    iContentWidth := SendMessage(0x101D, piColumn - 1, 0, oUi.lv)   ; LVM_GETCOLUMNWIDTH
    oUi.lv.ModifyCol(piColumn, "AutoHdr")   ; fits the header
    iHeaderWidth := SendMessage(0x101D, piColumn - 1, 0, oUi.lv)
    iSampleWidth := psSample = "" ? 0 : SendMessage(0x1057, 0, StrPtr(psSample), oUi.lv) + 12   ; LVM_GETSTRINGWIDTHW + padding
    iWidth := Max(iContentWidth, iHeaderWidth, iSampleWidth)
    if (piMaxWidth && iWidth > piMaxWidth)
        iWidth := Max(piMaxWidth, iHeaderWidth)
    ; LVM_SETCOLUMNWIDTH takes real pixels (ModifyCol would rescale a number by the screen DPI)
    SendMessage(0x101E, piColumn - 1, iWidth, oUi.lv)
}

; Grid custom draw (NM_CUSTOMDRAW): paints every other row with a background slightly darker than the
; system window color. Rows are striped by their position on screen, so sorting keeps the alternation;
; selected rows keep the normal system highlight.
;   poListView - the grid; piParam - pointer to an NMLVCUSTOMDRAW structure.
; Returns the custom-draw flags expected by the ListView for each drawing stage.
fOnGridCustomDraw(poListView, piParam) {
    static iStripeColor := fiStripeColor()
    iDrawStage := NumGet(piParam, 24, "UInt")              ; NMCUSTOMDRAW.dwDrawStage (after the 24-byte NMHDR)
    if (iDrawStage = 0x1)                                   ; CDDS_PREPAINT: ask for one notification per row
        return 0x20                                         ; CDRF_NOTIFYITEMDRAW
    if (iDrawStage = 0x10001) {                             ; CDDS_ITEMPREPAINT
        iRow := NumGet(piParam, 56, "UPtr")                 ; NMCUSTOMDRAW.dwItemSpec = row index (0-based, on screen)
        lSelected := SendMessage(0x102C, iRow, 0x2, poListView)   ; LVM_GETITEMSTATE, LVIS_SELECTED
        if (Mod(iRow, 2) = 1 && !lSelected)
            NumPut("UInt", iStripeColor, piParam, 84)       ; NMLVCUSTOMDRAW.clrTextBk
        return 0x2                                          ; CDRF_NEWFONT: use the changed colors
    }
    return 0                                                ; CDRF_DODEFAULT
}

; Returns the stripe color: the system window background (COLOR_WINDOW) about 5% darker, as a COLORREF.
fiStripeColor() {
    iWindowColor := DllCall("GetSysColor", "Int", 5, "UInt")   ; COLOR_WINDOW
    iRed := iWindowColor & 0xFF, iGreen := (iWindowColor >> 8) & 0xFF, iBlue := (iWindowColor >> 16) & 0xFF
    return Round(iRed * 0.95) | (Round(iGreen * 0.95) << 8) | (Round(iBlue * 0.95) << 16)
}

; Grid "ColClick" event, toggling ascending/descending (first click: ascending); other columns use the
; grid's built-in sorting.
;   * Size column: sorts by the exact bytes kept in a hidden "Float" column (64-bit safe).
;   * Δ column: sorts by the signed date difference; rows without one always stay at the end.
;   poListView - the grid; piColumnNumber - clicked column (1-based).
fOnGridColumnClick(poListView, piColumnNumber) {
    static oDescendingByColumn := Map()
    if (oApp.lBusy || (piColumnNumber != iSizeColumn && piColumnNumber != iDeltaColumn))
        return
    lDescending := !oDescendingByColumn.Get(piColumnNumber, true)
    oDescendingByColumn[piColumnNumber] := lDescending
    if (piColumnNumber = iSizeColumn) {
        poListView.ModifyCol(iBytesColumn, lDescending ? "SortDesc" : "Sort")
        return
    }
    sNoDeltaKey := lDescending ? "-99999999999999999999" : "99999999999999999999"   ; beyond any 100 ns delta
    poListView.Opt("-Redraw")
    Loop poListView.GetCount() {
        oRow := oApp.aRows[Integer(poListView.GetText(A_Index, iIndexColumn))]
        poListView.Modify(A_Index, "Col" iDeltaSortColumn, oRow.sKind = "sidecar" && oRow.lRefExists ? fiRowDelta(oRow) : sNoDeltaKey)
    }
    poListView.ModifyCol(iDeltaSortColumn, lDescending ? "SortDesc" : "Sort")
    poListView.Opt("+Redraw")
}

; Check buttons: "all" checks every row shown, "none" unchecks them, "dates" checks only the sidecars whose
; date differs from their file's.
;   psMode - "all", "none" or "dates".
fCheckRows(psMode) {
    oApp.lBulkCheck := true
    oUi.lv.Opt("-Redraw")
    if (psMode = "dates") {
        Loop oUi.lv.GetCount()
            oUi.lv.Modify(A_Index, flDatesDiffer(oApp.aRows[Integer(oUi.lv.GetText(A_Index, iIndexColumn))]) ? "Check" : "-Check")
    } else
        oUi.lv.Modify(0, psMode = "all" ? "Check" : "-Check")
    oUi.lv.Opt("+Redraw")
    oApp.lBulkCheck := false
    fUpdateButtonStates()
}

; "Toggle selected" button: flips the check box of every selected row.
fToggleSelectedChecks(*) {
    oApp.lBulkCheck := true
    oUi.lv.Opt("-Redraw")
    iGridRow := 0
    while (iGridRow := oUi.lv.GetNext(iGridRow))
        oUi.lv.Modify(iGridRow, (SendMessage(0x102C, iGridRow - 1, 0xF000, oUi.lv) >> 12) = 2 ? "-Check" : "Check")   ; LVM_GETITEMSTATE
    oUi.lv.Opt("+Redraw")
    oApp.lBulkCheck := false
    fUpdateButtonStates()
}

; Grid "ItemSelect" event: "Toggle selected" is enabled only while some row is selected.
fOnGridSelect(*) {
    if !(oApp.lBusy || oApp.lBulkCheck)
        oUi.btnToggle.Enabled := oUi.lv.GetNext(0) > 0
}

; Grid context menu: include/exclude submenus with the row's names, extensions and folders, copy paths and
; the listed hash, show the files in Explorer and open the checksum file in Notepad.
;   poListView - the grid; piRow - clicked row (0 = none); plIsRightClick - unused; piPosX/piPosY - position.
fGridContextMenu(poListView, piRow, plIsRightClick, piPosX, piPosY) {
    if (!piRow || oApp.lBusy)
        return
    oRow := oApp.aRows[Integer(poListView.GetText(piRow, iIndexColumn))]
    oIncludeMenu := Menu(), oExcludeMenu := Menu()
    for aSuggestion in faRuleSuggestions(oRow) {
        sLabel := StrReplace(fsLoc(aSuggestion[1], aSuggestion[2]), "&", "&&")   ; & would mark an accelerator
        oIncludeMenu.Add(sLabel, fAddFilterLine.Bind(aSuggestion[2], false))
        oExcludeMenu.Add(sLabel, fAddFilterLine.Bind(aSuggestion[2], true))
    }
    oContextMenu := Menu()
    oContextMenu.Add(fsLoc("ctxInclude"), oIncludeMenu)
    oContextMenu.Add(fsLoc("ctxExclude"), oExcludeMenu)
    oContextMenu.Add()
    lHasSum := oRow.sSumPath != ""   ; false for files without checksum
    if (oRow.sRefPath != "")
        oContextMenu.Add(fsLoc("ctxCopyRef"), (*) => A_Clipboard := oRow.sRefPath)
    if lHasSum {
        oContextMenu.Add(fsLoc("ctxCopySum"), (*) => A_Clipboard := oRow.sSumPath)
        oContextMenu.Add(fsLoc("ctxCopyHash"), (*) => A_Clipboard := oRow.sHash)
    }
    oContextMenu.Add()
    if (oRow.sRefPath != "")
        oContextMenu.Add(fsLoc("ctxShowRef"), (*) => fShowInExplorer(oRow.sRefPath))
    if lHasSum {
        oContextMenu.Add(fsLoc("ctxShowSum"), (*) => fShowInExplorer(oRow.sSumPath))
        oContextMenu.Add(fsLoc("ctxOpenSum"), (*) => Run('notepad.exe "' oRow.sSumPath '"'))
    }
    oContextMenu.Show(piPosX, piPosY)
}

; Opens Explorer with the item selected (or the closest existing parent folder).
;   psPath - full path (normal form, no \\?\ prefix).
fShowInExplorer(psPath) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    while (psPath != "" && DllCall("GetFileAttributesW", "Str", fsApiPath(psPath), "UInt") = 0xFFFFFFFF) {
        sParentPath := fsParentPath(psPath)
        if (sParentPath = psPath)
            return
        psPath := sParentPath
    }
    if (StrLen(psPath) > 259) {
        A_Clipboard := psPath
        MsgBox(fsLoc("pathTooLongExplorer", StrLen(psPath)), fsLoc("appTitle"), "Icon!")
        return
    }
    Run('explorer.exe /select,"' psPath '"')
}

; ----------------------------------------------------------------------------- size filter
; Parses a size field: a plain byte count or a number with a multiple suffix (k, m, g, t, p, any case;
; forms like "KiB" or "MB" are accepted too). The number is read first with the separators of the selected
; number format (thousands groups of exactly 3 digits); otherwise, without thousands separators, with ","
; or "." as the decimal mark. The multiples follow the "Size units" selector (binary 1024 or SI 1000).
; Returns {lOk, lEmpty, fNumber (the typed number), iUnit (0 = bytes, 1 = k ... 5 = P), iBytes}.
;   psText - field text.
foParseSize(psText) {
    psText := Trim(psText)
    if (psText = "")
        return {lOk: true, lEmpty: true, fNumber: 0, iUnit: 0, iBytes: -1}
    lUseUS := oApp.sNumberStyle = "us"
    sThousandsRegex := lUseUS ? "," : "\.", sDecimalRegex := lUseUS ? "\." : ","
    ; group 1: grouped number in the selected format; group 2: plain number; group 3: multiple
    if !flRegExSafe(psText) || !RegExMatch(psText, "i)^(?:(\d{1,3}(?:" sThousandsRegex "\d{3})+(?:" sDecimalRegex "\d+)?)|(\d+(?:[.,]\d+)?|[.,]\d+))"
        . "\s*(?:([kmgtp])i?b?|b?)$", &oMatch)
        return {lOk: false, lEmpty: false, fNumber: 0, iUnit: 0, iBytes: -1}
    if (oMatch[1] != "")
        sNumber := StrReplace(StrReplace(oMatch[1], lUseUS ? "," : "."), ",", ".")   ; drops the thousands separators
    else
        sNumber := StrReplace(oMatch[2], ",", ".")
    fNumber := Number(sNumber)
    iUnit := oMatch[3] = "" ? 0 : InStr("kmgtp", oMatch[3])
    iBase := oApp.sUnitStyle = "si" ? 1000 : 1024
    fByteCount := fNumber * (iBase ** iUnit)
    iBytes := fByteCount >= 9.2e18 ? 0x7FFFFFFFFFFFFFFF : Round(fByteCount)   ; beyond any real file size
    return {lOk: true, lEmpty: false, fNumber: fNumber, iUnit: iUnit, iBytes: iBytes}
}

; Reads both size fields. Returns {lOk, sError, iMinBytes (0 = no minimum), iMaxBytes (-1 = no maximum)};
; lOk is false (with the reason in sError) when a field is invalid or the minimum exceeds the maximum.
foReadSizeFilter() {
    oMinSize := foParseSize(oUi.edMinSize.Value), oMaxSize := foParseSize(oUi.edMaxSize.Value)
    sError := !oMinSize.lOk ? fsLoc("errMinSize", Trim(oUi.edMinSize.Value))
            : !oMaxSize.lOk ? fsLoc("errMaxSize", Trim(oUi.edMaxSize.Value)) : ""
    iMinBytes := (oMinSize.lOk && !oMinSize.lEmpty) ? oMinSize.iBytes : 0
    iMaxBytes := (oMaxSize.lOk && !oMaxSize.lEmpty) ? oMaxSize.iBytes : -1
    if (sError = "" && iMaxBytes >= 0 && iMinBytes > iMaxBytes)
        sError := fsLoc("errSizeRange")
    return {lOk: sError = "", sError: sError, iMinBytes: iMinBytes, iMaxBytes: iMaxBytes}
}

; Returns a size-field text for a number and a multiple, in the selected number format (foParseSize reads
; it back), with no trailing zeros and the multiple in lowercase, e.g. "1.331,2m", "1,5g", "256".
;   pfNumber - value in the multiple; piUnit - 0 = bytes, 1 = k, 2 = m, 3 = g, 4 = t, 5 = p;
;   plGrouped - true to include thousands separators (field without focus), false while it is edited.
fsSizeFieldText(pfNumber, piUnit, plGrouped := true) {
    sPlain := RTrim(RTrim(Format("{:.10f}", pfNumber), "0"), ".")   ; keeps any typed decimals
    iPointPosition := InStr(sPlain, ".")
    iDecimals := iPointPosition ? StrLen(sPlain) - iPointPosition : 0
    aSuffixes := ["", "k", "m", "g", "t", "p"]
    sNumber := fsFormatNumber(pfNumber, iDecimals)
    if !plGrouped   ; only the decimal mark: removes the thousands separators
        sNumber := oApp.sNumberStyle = "us" ? StrReplace(sNumber, ",") : StrReplace(sNumber, ".")
    return sNumber aSuffixes[piUnit + 1]
}

; Size field "Focus"/"LoseFocus" events: removes the thousands separators while the field is edited and
; puts them back (with the multiple normalized to lowercase) when it loses the focus; an empty or invalid
; text is left as typed. On focus the whole text is selected.
;   poSizeEdit - edMinSize or edMaxSize; plFocused - true on "Focus", false on "LoseFocus".
fOnSizeFieldFocus(poSizeEdit, plFocused) {
    oParsed := foParseSize(poSizeEdit.Value)
    if (!oParsed.lOk || oParsed.lEmpty)
        return
    sNewText := fsSizeFieldText(oParsed.fNumber, oParsed.iUnit, !plFocused)
    if (sNewText != poSizeEdit.Value)
        poSizeEdit.Value := sNewText
    if (plFocused)
        SendMessage(0xB1, 0, -1, poSizeEdit)   ; EM_SETSEL: selects all
}

; "▲"/"▼" buttons of a size field: moves the value one multiple up (bytes → k → m → g → t → p) or down,
; keeping exactly the same size. It only acts when the new number is an exact whole number, tenth or
; quarter (whole bytes when going down to bytes), with no rounding; otherwise nothing happens.
;   poSizeEdit - edMinSize or edMaxSize; piDirection - +1 (▲, larger multiple) or -1 (▼, smaller multiple).
fStepSizeField(poSizeEdit, piDirection) {
    oParsed := foParseSize(poSizeEdit.Value)
    if (!oParsed.lOk || oParsed.lEmpty)
        return
    iNewUnit := oParsed.iUnit + piDirection
    if (iNewUnit < 0 || iNewUnit > 5)
        return
    ; works in hundredths (integers) so the tests are exact
    iHundredths := Round(oParsed.fNumber * 100)
    if (Abs(oParsed.fNumber * 100 - iHundredths) > 1e-6)
        return
    iBase := oApp.sUnitStyle = "si" ? 1000 : 1024
    if (piDirection > 0) {
        if Mod(iHundredths, iBase)   ; the larger multiple would need more than 2 decimals
            return
        iNewHundredths := iHundredths // iBase
    } else {
        iNewHundredths := iHundredths * iBase
        if (iNewUnit = 0 && Mod(iNewHundredths, 100))   ; bytes must be whole
            return
    }
    if (Mod(iNewHundredths, 10) && Mod(iNewHundredths, 25))   ; neither a tenth nor a quarter
        return
    poSizeEdit.Value := fsSizeFieldText(iNewHundredths / 100, iNewUnit)
    fOnSizeFilterChanged()
}

; Enables the size "⇄" button only while exactly one of the two size fields is filled.
fUpdateSizeSwapButton() {
    if !oApp.lBusy
        oUi.btnSizeSwap.Enabled := (Trim(oUi.edMinSize.Value) = "") != (Trim(oUi.edMaxSize.Value) = "")
}

; Size "⇄" button: moves the value of the only filled size field to the other one and applies the filter.
fSwapSizeFields(*) {
    sMinText := oUi.edMinSize.Value
    oUi.edMinSize.Value := oUi.edMaxSize.Value
    oUi.edMaxSize.Value := sMinText
    fUpdateSizeSwapButton()
    fOnSizeFilterChanged()
}

; Returns the size filter as text, e.g. "≥ 1,00 MiB", "≤ 1,50 GiB", "1,00 MiB – 1,50 GiB" or "no limits".
fsSizeRangeText() {
    if !(oApp.iMinBytes > 0 || oApp.iMaxBytes >= 0)
        return fsLoc("sizeRangeNone")
    if (oApp.iMaxBytes < 0)
        return "≥ " fsFormatBytes(oApp.iMinBytes)
    if (oApp.iMinBytes <= 0)
        return "≤ " fsFormatBytes(oApp.iMaxBytes)
    return fsFormatBytes(oApp.iMinBytes) " – " fsFormatBytes(oApp.iMaxBytes)
}

; Size fields changed (500 ms after the last key, a "▲"/"▼"/"⇄" button or the "Size units" selector):
; stores the new filter and refilters the grid. An invalid field is reported in the status bar and keeps
; the filter in force unchanged.
fOnSizeFilterChanged(*) {
    if (oApp.lBusy)
        return
    oFilter := foReadSizeFilter()
    if !oFilter.lOk {
        fSetStatus(oFilter.sError)
        return
    }
    if (oFilter.iMinBytes = oApp.iMinBytes && oFilter.iMaxBytes = oApp.iMaxBytes)
        return
    oApp.iMinBytes := oFilter.iMinBytes, oApp.iMaxBytes := oFilter.iMaxBytes
    if oApp.aRows.Length {
        fRebuildGrid()
        fUpdateButtonStates()
    }
    fSetStatus(fsGridSummary())
}

; ----------------------------------------------------------------------------- verify hashes
; "Verify hashes" button: computes the hash of the file of every checked row (smallest file first, each
; file read once per algorithm) and compares it with the listed one; rows that cannot be checked get the
; reason. The grid shows the progress live.
fDoVerify(*) {
    aCheckedIndexes := faCheckedIndexes()
    if !aCheckedIndexes.Length
        return
    oRowMap := foGridRowMap()
    aTargets := [], iTotalBytes := 0, iOkCount := 0, iBadCount := 0, iSkippedCount := 0
    for iIndex in aCheckedIndexes {
        oRow := oApp.aRows[iIndex]
        fRefreshRefInfo(oRow)
        oRow.aVerify := oRow.sKind = "none" ? ["vfNoHash"]
            : !oRow.lRefExists ? ["vfMissing"]
            : oRow.sAlgorithm = "" ? ["vfUnsupported", fsAlgorithmText(oRow)]
            : flIsOnlineOnly(oRow.iRefAttr) && !oUi.chkVerifyOnline.Value ? ["vfOnline"] : ""
        if IsObject(oRow.aVerify) {
            iSkippedCount++
            fRefreshRow(iIndex, oRowMap)
        } else
            aTargets.Push(iIndex), iTotalBytes += oRow.iRefSize
    }
    aTargets := faSortIndexesBySize(aTargets)
    oDigests := Map()   ; "path|algorithm" -> digest, so a file listed several times is read once
    oDigests.CaseSense := false
    oApp.lCancel := false, oApp.iLastTick := 0
    oApp.oProgress := {iPosition: 0, iTotal: aTargets.Length, iTotalBytes: iTotalBytes, sHeaderKey: "progVerify"}
    iStartTick := A_TickCount
    oUi.lv.Opt("+NoSort")   ; row numbers must not move while rows are updated
    fSetBusy(true)
    try {
        for iIndex in aTargets {
            oRow := oApp.aRows[iIndex]
            if (oApp.lCancel) {
                oRow.aVerify := ["vfCanceled"], iSkippedCount++
                fRefreshRow(iIndex, oRowMap)
                continue
            }
            oApp.oProgress.iPosition := A_Index
            oRow.aVerify := ["vfChecking"]
            fRefreshRow(iIndex, oRowMap)
            sDigestKey := oRow.sRefPath "|" oRow.sAlgorithm
            sError := ""
            if oDigests.Has(sDigestKey)
                sDigest := oDigests[sDigestKey]
            else
                sDigest := (aDigests := faHashFile(oRow.sRefPath, [oRow.sAlgorithm], oRow.sRefRel, &sError)) ? aDigests[1] : ""
            if (sDigest = "") {
                oRow.aVerify := sError = "canceled" ? ["vfCanceled"] : sError = "unsupported" ? ["vfUnsupported", fsAlgorithmText(oRow)]
                    : ["vfError", sError = "" ? "errHashFailed" : sError]
                iSkippedCount++
            } else {
                oDigests[sDigestKey] := sDigest
                oRow.lHashBad := sDigest != StrLower(oRow.sHash)
                oRow.aVerify := oRow.lHashBad ? ["vfBad", sDigest] : ["vfOk"]
                if oRow.lHashBad
                    iBadCount++
                else
                    iOkCount++
            }
            fRefreshRow(iIndex, oRowMap)
        }
    } finally {
        oUi.lv.Opt("-NoSort")
        fSetBusy(false)
    }
    fApplyColumnLayout()
    fSetStatus(fsLoc("verifyDone", oApp.lCancel ? fsLoc("canceledTag") : "", iOkCount, iBadCount, iSkippedCount
        , fsFormatNumber((A_TickCount - iStartTick) / 1000, 1)))
}

; Returns the row indexes ordered by file size, smallest first (stable merge sort), so the "file X of Y"
; counter moves quickly through the many small files.
;   paIndexes - indexes in oApp.aRows.
faSortIndexesBySize(paIndexes) {
    if (paIndexes.Length < 2)
        return paIndexes.Clone()
    iMiddle := paIndexes.Length // 2
    aLeft := [], aRight := []
    for iPosition, iIndex in paIndexes {
        if (iPosition <= iMiddle)
            aLeft.Push(iIndex)
        else
            aRight.Push(iIndex)
    }
    aLeft := faSortIndexesBySize(aLeft), aRight := faSortIndexesBySize(aRight)
    aMerged := [], iLeft := 1, iRight := 1
    while (iLeft <= aLeft.Length && iRight <= aRight.Length) {
        if (oApp.aRows[aRight[iRight]].iRefSize < oApp.aRows[aLeft[iLeft]].iRefSize)
            aMerged.Push(aRight[iRight++])
        else
            aMerged.Push(aLeft[iLeft++])
    }
    while (iLeft <= aLeft.Length)
        aMerged.Push(aLeft[iLeft++])
    while (iRight <= aRight.Length)
        aMerged.Push(aRight[iRight++])
    return aMerged
}

; Shows hashing progress in the status bar (file X of Y, total size, hash % of the current file), headed by
; oApp.oProgress.sHeaderKey ("progVerify" or "progHashing").
;   psLabel - current file text; pfFilePercent - hash progress 0-100.
fVerifyProgress(psLabel, pfFilePercent) {
    if (A_TickCount - oApp.iLastTick < 150)
        return
    oApp.iLastTick := A_TickCount
    oProgress := oApp.oProgress
    sHeader := fsLoc(oProgress.sHeaderKey, oProgress.iPosition, oProgress.iTotal
        , fsFormatNumber((oProgress.iPosition - 1) * 100 / Max(oProgress.iTotal, 1)), fsFormatBytes(oProgress.iTotalBytes))
    fSetStatus(sHeader " — " (StrLen(psLabel) > 90 ? "…" SubStr(psLabel, -89) : psLabel) fsLoc("progHash", fsFormatNumber(pfFilePercent)))
}

; Computes one or more hashes of a file in a single read and returns them in lowercase hex, as an array in
; the order of paAlgorithms, or "" with the reason in psError ("canceled", "unsupported" or a system message).
;   psPath - full path; paAlgorithms - keys of oAlgorithms; psLabel - progress text; psError - output.
faHashFile(psPath, paAlgorithms, psLabel, &psError) {
    psError := ""
    hFileHandle := fhOpenForRead(fsLongPath(psPath))
    if (hFileHandle = -1) {
        psError := OSError(A_LastError).Message
        return ""
    }
    try {
        iSize := 0
        DllCall("GetFileSizeEx", "Ptr", hFileHandle, "Int64*", &iSize)
        aAlgorithmObjects := []
        for sAlgorithm in paAlgorithms
            aAlgorithmObjects.Push(oAlgorithms[sAlgorithm])
        return faHashHandle(hFileHandle, aAlgorithmObjects, psLabel, iSize, &psError)
    } finally {
        DllCall("CloseHandle", "Ptr", hFileHandle)
    }
}

; Hashes a whole open file with one or more algorithms at once (each block read is fed to every hasher),
; with progress and cancel support; returns the array of hex digests or "" with the reason in psError.
;   phFileHandle - handle from fhOpenForRead; paAlgorithmObjects - oAlgorithms entries; psLabel - progress
;   text; piTotalBytes - file size (for the percentage); psError - output: "canceled", "unsupported" or a message.
faHashHandle(phFileHandle, paAlgorithmObjects, psLabel, piTotalBytes, &psError) {
    static oChunk := Buffer(1024 * 1024)
    aHashers := []
    try {
        for oAlgorithm in paAlgorithmObjects {
            if !(oHasher := foHasherStart(oAlgorithm)) {
                psError := "unsupported"
                return ""
            }
            aHashers.Push(oHasher)
        }
        iBytesDone := 0
        loop {
            if (oApp.lCancel) {
                psError := "canceled"
                return ""
            }
            iBytesRead := 0
            if !DllCall("ReadFile", "Ptr", phFileHandle, "Ptr", oChunk, "UInt", oChunk.Size, "UInt*", &iBytesRead, "Ptr", 0) {
                psError := OSError(A_LastError).Message
                return ""
            }
            if (iBytesRead = 0)
                break
            for oHasher in aHashers
                if !flHasherUpdate(oHasher, oChunk, iBytesRead)
                    return ""
            iBytesDone += iBytesRead
            fVerifyProgress(psLabel, piTotalBytes ? iBytesDone * 100 / piTotalBytes : 100)
        }
        aDigests := []
        for oHasher in aHashers {
            if ((sDigest := fsHasherFinish(oHasher)) = "")
                return ""
            aDigests.Push(sDigest)
        }
        return aDigests
    } finally {
        for oHasher in aHashers
            if (oHasher.hHashObject)
                DllCall("bcrypt\BCryptDestroyHash", "Ptr", oHasher.hHashObject)
    }
}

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

; ----------------------------------------------------------------------------- copy dates
; "Copy mod. date to sidecars" button: writes each checked sidecar's file modified date to the sidecar
; (only its modified date), after a confirmation. The file's date is read again first and the sidecar's
; date is read back afterwards.
fDoCopyDates(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    aCheckedIndexes := faCheckedIndexes(), aSidecarIndexes := []
    for iIndex in aCheckedIndexes
        if (oApp.aRows[iIndex].sKind = "sidecar")
            aSidecarIndexes.Push(iIndex)
    if !aSidecarIndexes.Length
        return
    if (MsgBox(fsLoc("confirmCopy", aSidecarIndexes.Length), fsLoc("appTitle"), "YesNo Icon? Default2") != "Yes")
        return
    iCopiedCount := 0, iDiffersCount := 0, iFailedCount := 0
    oRowMap := foGridRowMap()
    oUi.lv.Opt("+NoSort")
    fSetBusy(true)
    try {
        for iIndex in aSidecarIndexes {
            oRow := oApp.aRows[iIndex]
            fRefreshRefInfo(oRow)
            if !oRow.lRefExists {
                oRow.aAction := ["stCopyFailed", "stRefMissing"], iFailedCount++
            } else if ((sError := fsSetModifiedTime(fsLongPath(oRow.sSumPath), oRow.tRefModifiedFiletime)) != "") {
                oRow.aAction := ["stCopyFailed", sError], iFailedCount++
            } else {
                oRow.tSumModifiedFiletime := foQueryFile(oRow.sSumPath).tModifiedFiletime
                if (iDelta := fiRowDelta(oRow)) {   ; e.g. FAT/exFAT keep modified times in 2 s steps
                    oRow.aAction := ["stDateCopiedDiffers", fsFormatDelta(iDelta, oUi.chkSubSecond.Value)], iDiffersCount++
                } else
                    oRow.aAction := ["stDateCopied"], iCopiedCount++
            }
            fRefreshRow(iIndex, oRowMap)
        }
    } finally {
        oUi.lv.Opt("-NoSort")
        fSetBusy(false)
    }
    fApplyColumnLayout()
    fSetStatus(fsLoc("copyDone", iCopiedCount, iDiffersCount, iFailedCount, aCheckedIndexes.Length - aSidecarIndexes.Length))
}

; "Align sidecar dates on search": gives every sidecar row (single entry, file in the same folder) whose file
; exists and passes the size filter and the filter rules the creation and modified dates of its file, when
; either differs (compared to the 100 ns). List files are never changed. Marks the rows ("Dates aligned on
; search" or the failure), keeps poStats.iDatesDiffer in step and counts iAligned/iAlignFailed.
;   paRows - rows of the search; poRules - foParseFilterRules output of the search; poStats - search counters;
;   paErrors - receives "<sidecar> — <error>" for each failure.
fAlignSidecarDates(paRows, poRules, poStats, paErrors) {
    aCandidates := []
    for oRow in paRows
        if (oRow.sKind = "sidecar" && oRow.lRefExists && flRowPassesSizeAndRules(oRow, poRules))
            aCandidates.Push(oRow)
    for iNumber, oRow in aCandidates {
        if (oApp.lCancel)
            break
        fShowProgress(fsLoc("progAlign", iNumber, aCandidates.Length, oRow.sSumRel))
        oRefInfo := foQueryFile(oRow.sRefPath), oSumInfo := foQueryFile(oRow.sSumPath)
        if (!oRefInfo.lExists || !oSumInfo.lExists)
            continue
        if (oRefInfo.tModifiedFiletime = oSumInfo.tModifiedFiletime && oRefInfo.tCreatedFiletime = oSumInfo.tCreatedFiletime)
            continue
        lDifferedBefore := flDatesDiffer(oRow)
        sError := fsSetFileTimes(fsLongPath(oRow.sSumPath), oRefInfo.tCreatedFiletime, oRefInfo.tModifiedFiletime)
        if (sError != "") {
            oRow.aAction := ["stAlignFailed", sError], poStats.iAlignFailed++
            paErrors.Push(oRow.sSumRel " — " sError)
            continue
        }
        oRow.tRefModifiedFiletime := oRefInfo.tModifiedFiletime
        oRow.tSumModifiedFiletime := foQueryFile(oRow.sSumPath).tModifiedFiletime   ; FAT/exFAT: 2 s steps
        oRow.aAction := ["stDatesAligned"], poStats.iAligned++
        if (lDifferedBefore && !flDatesDiffer(oRow))
            poStats.iDatesDiffer--
    }
}

; Tells whether a row passes the size filter and the filter rules (not the type/state check boxes).
;   poRow - row object; poRules - foParseFilterRules output.
flRowPassesSizeAndRules(poRow, poRules) {
    if (poRow.lRefExists && (poRow.iRefSize < oApp.iMinBytes || (oApp.iMaxBytes >= 0 && poRow.iRefSize > oApp.iMaxBytes)))
        return false
    for oRule in poRules.aExclude
        if (flRuleMatches(oRule, poRow.sRefRel) || flRuleMatches(oRule, poRow.sSumRel))
            return false
    if !poRules.aInclude.Length
        return true
    for oRule in poRules.aInclude
        if (flRuleMatches(oRule, poRow.sRefRel) || flRuleMatches(oRule, poRow.sSumRel))
            return true
    return false
}

; Sets the creation and modified dates of a file or link (not its target). Returns "" or an error message.
;   psPathLong - full long path; ptCreatedFiletime/ptModifiedFiletime - new dates (FILETIME integers, UTC).
fsSetFileTimes(psPathLong, ptCreatedFiletime, ptModifiedFiletime) {
    ; FILE_WRITE_ATTRIBUTES, share all, OPEN_EXISTING, BACKUP_SEMANTICS | OPEN_REPARSE_POINT
    hFileHandle := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x100, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return OSError(A_LastError).Message
    oCreatedTime := Buffer(8), oModifiedTime := Buffer(8)
    NumPut("Int64", ptCreatedFiletime, oCreatedTime)
    NumPut("Int64", ptModifiedFiletime, oModifiedTime)
    lSucceeded := DllCall("SetFileTime", "Ptr", hFileHandle, "Ptr", oCreatedTime, "Ptr", 0, "Ptr", oModifiedTime)
    iLastError := A_LastError
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return lSucceeded ? "" : OSError(iLastError).Message
}

; Sets only the modified date of a file or link (not its target). Returns "" or an error message.
;   psPathLong - full long path; ptModifiedFiletime - new modified date (FILETIME integer, UTC).
fsSetModifiedTime(psPathLong, ptModifiedFiletime) {
    ; FILE_WRITE_ATTRIBUTES, share all, OPEN_EXISTING, BACKUP_SEMANTICS | OPEN_REPARSE_POINT
    hFileHandle := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x100, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return OSError(A_LastError).Message
    oModifiedTime := Buffer(8)
    NumPut("Int64", ptModifiedFiletime, oModifiedTime)
    lSucceeded := DllCall("SetFileTime", "Ptr", hFileHandle, "Ptr", 0, "Ptr", 0, "Ptr", oModifiedTime)
    iLastError := A_LastError
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return lSucceeded ? "" : OSError(iLastError).Message
}

; ----------------------------------------------------------------------------- export sidecars
; "Export sidecars..." button: asks (foAskExportOptions) whether the checked list entries keep the algorithm and
; hash of their checksum list or get a new hash with the chosen algorithm (optionally verifying the listed
; hash first); checked files without checksum always get a new hash. Then creates for each row an independent
; sidecar next to its file (<file>.<algorithm extension>) holding only its line, never replacing an existing
; file; optionally gives it the file's modified date; adds the new sidecars to the grid. Files are hashed
; smallest first, with progress and Cancel.
fDoExportSidecars(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    aCheckedIndexes := faCheckedIndexes(), aExportIndexes := [], iListCount := 0, iUnlistedCount := 0
    for iIndex in aCheckedIndexes {
        sKind := oApp.aRows[iIndex].sKind
        if (sKind = "sidecar")
            continue
        aExportIndexes.Push(iIndex)
        if (sKind = "list")
            iListCount++
        else
            iUnlistedCount++
    }
    if !aExportIndexes.Length
        return
    lSetDate := oUi.chkExportDate.Value
    oOptions := foAskExportOptions(iListCount, iUnlistedCount, lSetDate)
    if !oOptions.lOk
        return
    iCreatedCount := 0, iExistingCount := 0, iNotExportedCount := 0, iFailedCount := 0
    oTargets := Map()   ; sidecar paths already handled in this export
    oTargets.CaseSense := false
    oPlans := Map()     ; row index -> {sAlgorithm, sTargetPath, lKeep, lVerifyFirst, aHashAlgorithms}
    aPlanIndexes := [], iHashCount := 0, iTotalBytes := 0
    ; first pass: decides what each row gets, without reading any file content
    for iIndex in aExportIndexes {
        oRow := oApp.aRows[iIndex]
        fRefreshRefInfo(oRow)
        lKeep := oRow.sKind = "list" && oOptions.lKeep
        lVerifyFirst := oRow.sKind = "list" && !lKeep && oOptions.lVerifyFirst
        sAlgorithm := lKeep ? oRow.sAlgorithm : oOptions.sNewAlgorithm
        if !oRow.lRefExists {
            oRow.aAction := ["stExportFailed", "stRefMissing"], iFailedCount++
            continue
        }
        if ((lKeep || lVerifyFirst) && oRow.sAlgorithm = "") {
            oRow.aAction := ["stExportUnknown"], iNotExportedCount++
            continue
        }
        if (oRow.lHashBad) {   ; a failed verification: its content is not trusted, whatever the algorithm
            oRow.aAction := ["stExportHashBad"], iNotExportedCount++
            continue
        }
        if (!lKeep && flIsOnlineOnly(oRow.iRefAttr) && !oUi.chkVerifyOnline.Value) {
            oRow.aAction := ["stExportOnline"], iNotExportedCount++
            continue
        }
        sTargetPath := oRow.sRefPath "." oAlgorithms[sAlgorithm].sExtension
        if oTargets.Has(sTargetPath) {
            oRow.aAction := ["stExportDuplicate"], iNotExportedCount++
            continue
        }
        oTargets[sTargetPath] := true
        if (DllCall("GetFileAttributesW", "Str", fsLongPath(sTargetPath), "UInt") != 0xFFFFFFFF) {
            oRow.aAction := [lKeep && flSidecarHasHash(sTargetPath, oRow.sHash) ? "stExistsSame" : "stExistsOther", fsFileName(sTargetPath)]
            iExistingCount++
            continue
        }
        aHashAlgorithms := []   ; new hash first, then the listed algorithm when it must be verified and differs
        if !lKeep {
            aHashAlgorithms.Push(sAlgorithm)
            if (lVerifyFirst && oRow.sAlgorithm != sAlgorithm)
                aHashAlgorithms.Push(oRow.sAlgorithm)
            iHashCount++, iTotalBytes += oRow.iRefSize
        }
        oPlans[iIndex] := {sAlgorithm: sAlgorithm, sTargetPath: sTargetPath, lKeep: lKeep, lVerifyFirst: lVerifyFirst, aHashAlgorithms: aHashAlgorithms}
        aPlanIndexes.Push(iIndex)
    }
    ; second pass: hashes (when needed) and writes the sidecars
    oRowMap := foGridRowMap()
    oApp.lCancel := false, oApp.iLastTick := 0
    oApp.oProgress := {iPosition: 0, iTotal: iHashCount, iTotalBytes: iTotalBytes, sHeaderKey: "progHashing"}
    iStartTick := A_TickCount
    oUi.lv.Opt("+NoSort")   ; row numbers must not move while rows are updated
    fSetBusy(true)
    try {
        for iIndex in faSortIndexesBySize(aPlanIndexes) {
            oRow := oApp.aRows[iIndex], oPlan := oPlans[iIndex]
            if (oApp.lCancel) {
                oRow.aAction := ["stExportCanceled"], iNotExportedCount++
                fRefreshRow(iIndex, oRowMap)
                continue
            }
            sName := fsFileName(oRow.sRefPath)
            if oPlan.lKeep {
                sHash := oRow.sHash
                sLine := fsSidecarLine(oRow, sName)
                oEntry := {sName: sName, sHash: sHash, sTag: oRow.sTag, sStyle: oRow.sStyle, sSeparator: oRow.sSeparator}
            } else {
                oApp.oProgress.iPosition++
                oRow.aAction := ["stHashing"]
                fRefreshRow(iIndex, oRowMap)
                sError := ""
                aDigests := faHashFile(oRow.sRefPath, oPlan.aHashAlgorithms, oRow.sRefRel, &sError)
                if !aDigests {
                    if (sError = "canceled")
                        oRow.aAction := ["stExportCanceled"], iNotExportedCount++
                    else
                        oRow.aAction := ["stExportFailed", sError = "" ? "errHashFailed" : sError], iFailedCount++
                    fRefreshRow(iIndex, oRowMap)
                    continue
                }
                if oPlan.lVerifyFirst {   ; the listed algorithm's digest is the last one (the only one when it is the same)
                    sListedDigest := aDigests[aDigests.Length]
                    oRow.lHashBad := sListedDigest != StrLower(oRow.sHash)
                    oRow.aVerify := oRow.lHashBad ? ["vfBad", sListedDigest] : ["vfOk"]
                    if oRow.lHashBad {
                        oRow.aAction := ["stExportHashBad"], iNotExportedCount++
                        fRefreshRow(iIndex, oRowMap)
                        continue
                    }
                }
                sHash := aDigests[1]
                sLine := fsNewSidecarLine(oPlan.sAlgorithm, sHash, sName)
                lSfv := oPlan.sAlgorithm = "CRC32"
                oEntry := {sName: sName, sHash: sHash, sTag: oPlan.sAlgorithm = "XXH3" ? "XXH3" : "", sStyle: lSfv ? "sfv" : "gnu", sSeparator: lSfv ? " " : "  "}
            }
            sTargetPath := oPlan.sTargetPath, sTargetName := fsFileName(sTargetPath)
            if ((sError := fsWriteNewTextFile(fsLongPath(sTargetPath), sLine oRow.sNewline)) != "") {
                oRow.aAction := ["stExportFailed", sError], iFailedCount++
                fRefreshRow(iIndex, oRowMap)
                continue
            }
            iCreatedCount++
            sDateError := lSetDate ? fsSetModifiedTime(fsLongPath(sTargetPath), oRow.tRefModifiedFiletime) : ""
            oRow.aAction := sDateError = "" ? ["stExported", sTargetName] : ["stExportedNoDate", sDateError]
            oNewRow := foMakeRow("sidecar", sTargetPath, foQueryFile(sTargetPath), 1, oEntry, oRow.sRefPath, oPlan.sAlgorithm, oRow.sNewline)
            if oPlan.lKeep {
                oNewRow.aAction := ["stNewSidecar", fsFileName(oRow.sSumPath)]
                if IsObject(oRow.aVerify)
                    oNewRow.aVerify := oRow.aVerify
            } else {
                oNewRow.aAction := ["stNewSidecarHash", oAlgorithms[oPlan.sAlgorithm].sDisplay]
                oNewRow.aVerify := ["vfOk"]   ; computed from the file just now
            }
            oApp.aRows.Push(oNewRow)
            fRefreshRow(iIndex, oRowMap)
        }
    } finally {
        oUi.lv.Opt("-NoSort")
        fSetBusy(false)
    }
    fRebuildGrid()
    fUpdateButtonStates()
    fSetStatus(fsLoc("exportDone", oApp.lCancel ? fsLoc("canceledTag") : "", iCreatedCount, iExistingCount, iNotExportedCount, iFailedCount
        , aCheckedIndexes.Length - aExportIndexes.Length, fsFormatNumber((A_TickCount - iStartTick) / 1000, 1)))
}

; Export dialog (modal): for checked list entries, keep the algorithm and hash of the checksum list or compute
; a new hash with the chosen algorithm (optionally verifying the listed hash first); files without checksum
; always use the chosen algorithm. The choices are remembered for the next export. Returns {lOk, lKeep,
; sNewAlgorithm (oAlgorithms key), lVerifyFirst}; lOk is false when the dialog was canceled.
;   piListCount - checked list entries; piUnlistedCount - checked files without checksum;
;   plSetDate - true when "Exported sidecars get the file's date" is checked (mentioned in the dialog).
foAskExportOptions(piListCount, piUnlistedCount, plSetDate) {
    oResult := {lOk: false, lKeep: false, sNewAlgorithm: oApp.sExportAlgorithm, lVerifyFirst: false}
    oDialog := Gui("+Owner" oMainWin.Hwnd " -MinimizeBox -MaximizeBox", fsLoc("appTitle") fsLoc("expTitle"))
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("xm w500", fsLoc("expIntro", piListCount + piUnlistedCount))
    rdoKeep := "", rdoNew := "", chkVerifyFirst := ""
    if piListCount {
        oDialog.AddText("xm y+14 w500", fsLoc("expListHeader", piListCount))
        rdoKeep := oDialog.AddRadio("xm+12 y+6 w488 Group" (oApp.lExportKeep ? " Checked" : ""), fsLoc("expKeep"))
        rdoNew := oDialog.AddRadio("xm+12 y+4 w488" (oApp.lExportKeep ? "" : " Checked"), fsLoc("expNew"))
        chkVerifyFirst := oDialog.AddCheckbox("xm+30 y+4 w470" (oApp.lExportVerifyFirst ? " Checked" : ""), fsLoc("expVerifyFirst"))
        rdoKeep.OnEvent("Click", fSyncState)
        rdoNew.OnEvent("Click", fSyncState)
    }
    aAlgorithmNames := [], iChosen := 1
    for sAlgorithm in aAlgorithmOrder {
        aAlgorithmNames.Push(oAlgorithms[sAlgorithm].sDisplay "  (." oAlgorithms[sAlgorithm].sExtension ")")
        if (sAlgorithm = oApp.sExportAlgorithm)
            iChosen := A_Index
    }
    oDialog.AddText("xm y+16", fsLoc("expAlgorithm"))
    ddlAlgorithm := oDialog.AddDropDownList("x+8 yp-3 w200 Choose" iChosen, aAlgorithmNames)
    if piUnlistedCount
        oDialog.AddText("xm y+10 w500", fsLoc("expUnlistedNote", piUnlistedCount))
    if plSetDate
        oDialog.AddText("xm y+8 w500", fsLoc("expDateNote"))
    btnOk := oDialog.AddButton("xm y+18 w120 h26 Default", fsLoc("btnExport"))
    btnCancel := oDialog.AddButton("x+8 yp w120 h26", fsLoc("btnCancel"))
    btnOk.OnEvent("Click", (*) => fCloseDialog(true))
    btnCancel.OnEvent("Click", (*) => fCloseDialog(false))
    oDialog.OnEvent("Close", (*) => fCloseDialog(false))
    oDialog.OnEvent("Escape", (*) => fCloseDialog(false))
    fSyncState()
    wDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")   ; modal: the main window waits for the answer
    oDialog.Show()
    WinWaitClose(wDialog)
    return oResult

    ; Algorithm list: enabled when some row gets a new hash; "verify first": only with "new hash".
    fSyncState(*) {
        lListNew := piListCount && rdoNew.Value
        ddlAlgorithm.Enabled := lListNew || piUnlistedCount > 0
        if piListCount
            chkVerifyFirst.Enabled := lListNew
    }

    ; Closes the dialog; with plOk, stores the choices in oResult and remembers them in oApp.
    ;   plOk - true for "Export", false for "Cancel", Escape or the close button.
    fCloseDialog(plOk) {
        if plOk {
            oResult.lOk := true
            oResult.sNewAlgorithm := aAlgorithmOrder[ddlAlgorithm.Value]
            oApp.sExportAlgorithm := oResult.sNewAlgorithm
            if piListCount {
                oResult.lKeep := rdoKeep.Value = 1
                oResult.lVerifyFirst := !oResult.lKeep && chkVerifyFirst.Value = 1
                oApp.lExportKeep := oResult.lKeep, oApp.lExportVerifyFirst := chkVerifyFirst.Value = 1
            }
        }
        oMainWin.Opt("-Disabled")   ; before closing, so the focus returns to the main window
        oDialog.Destroy()
    }
}

; Returns the line of a sidecar with a newly computed hash: SFV "name HASH" for CRC-32, xxhsum's
; "XXH3_hash  name" for XXH3-64, GNU "hash  name" for the other algorithms.
;   psAlgorithm - oAlgorithms key; psHash - lowercase hex digest; psName - file name written in the line.
fsNewSidecarLine(psAlgorithm, psHash, psName) {
    if (psAlgorithm = "CRC32")
        return psName " " StrUpper(psHash)
    return (psAlgorithm = "XXH3" ? "XXH3_" : "") psHash "  " psName
}

; Returns the line of a new sidecar for a list entry, in the list's format: BSD "TAG (name) = hash",
; SFV "name hash" or GNU "hash<separator>name" (with xxhsum's "XXH3_" prefix when the list had it).
;   poRow - list row; psName - file name written in the line.
fsSidecarLine(poRow, psName) {
    if (poRow.sStyle = "bsd")
        return poRow.sTag " (" psName ") = " poRow.sHash
    if (poRow.sStyle = "sfv")
        return psName " " poRow.sHash
    return (poRow.sTag = "XXH3" ? "XXH3_" : "") poRow.sHash (poRow.sSeparator != "" ? poRow.sSeparator : "  ") psName
}

; Tells whether an existing checksum file lists a given hash (case-insensitive).
;   psPath - full path of the existing file; psHash - hash in hex.
flSidecarHasHash(psPath, psHash) {
    for oEntry in foParseChecksumFile(psPath).aEntries
        if (oEntry.sHash = psHash)
            return true
    return false
}

; ----------------------------------------------------------------------------- file system utilities
; Reads the current size, modified date and attributes of a row's file into the row.
;   poRow - row object.
fRefreshRefInfo(poRow) {
    oInfo := foQueryFile(poRow.sRefPath)
    poRow.lRefExists := oInfo.lExists, poRow.iRefSize := oInfo.iSize
    poRow.tRefModifiedFiletime := oInfo.tModifiedFiletime, poRow.iRefAttr := oInfo.iAttr
}

; Reads a file's attributes, size and modified date. Returns {lExists, iSize, tModifiedFiletime, iAttr};
; lExists is false for missing items and for folders.
;   psPath - full path without the \\?\ prefix ("" = none).
foQueryFile(psPath) {
    oInfo := {lExists: false, iSize: -1, tModifiedFiletime: 0, tCreatedFiletime: 0, iAttr: 0}
    if (psPath = "")
        return oInfo
    oData := Buffer(36, 0)   ; WIN32_FILE_ATTRIBUTE_DATA
    if !DllCall("GetFileAttributesExW", "Str", fsLongPath(psPath), "Int", 0, "Ptr", oData)
        return oInfo
    iAttributes := NumGet(oData, 0, "UInt")
    if (iAttributes & 0x10)
        return oInfo
    oInfo.lExists := true, oInfo.iAttr := iAttributes
    oInfo.tModifiedFiletime := NumGet(oData, 20, "Int64")
    oInfo.tCreatedFiletime := NumGet(oData, 4, "Int64")   ; ftCreationTime
    oInfo.iSize := (NumGet(oData, 28, "UInt") << 32) | NumGet(oData, 32, "UInt")
    return oInfo
}

; Tells whether file attributes mark an online-only file (OneDrive/Dropbox/Google Drive placeholder).
;   piAttributes - Win32 file attribute bits.
flIsOnlineOnly(piAttributes) => !!(piAttributes & iOnlineMask)

; Opens a file for sequential reading and returns the handle (-1 on failure).
;   psPathLong - full long path.
fhOpenForRead(psPathLong) => DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x80000000, "UInt", 7, "Ptr", 0, "UInt", 3
    , "UInt", 0x0A000000, "Ptr", 0, "Ptr")   ; SEQUENTIAL_SCAN | BACKUP_SEMANTICS

; Reads a block of bytes at a file position; returns true only if the whole block was read.
;   phFileHandle - handle from fhOpenForRead; piOffset - byte position; poTarget - Buffer that receives the
;   data; piByteCount - number of bytes to read.
flReadAt(phFileHandle, piOffset, poTarget, piByteCount) {
    iBytesRead := 0
    if !DllCall("SetFilePointerEx", "Ptr", phFileHandle, "Int64", piOffset, "Ptr", 0, "UInt", 0)
        return false
    return DllCall("ReadFile", "Ptr", phFileHandle, "Ptr", poTarget, "UInt", piByteCount, "UInt*", &iBytesRead, "Ptr", 0) && iBytesRead = piByteCount
}

; Normalizes and validates a root folder: full path, no trailing backslash, existing folder, within the
; ~32,767-character limit. Returns the path, or "" with the reason in psErrorText.
;   psPath - folder as typed (relative, \\?\ and / forms accepted); psErrorText - output: error message.
fsNormalizeRoot(psPath, &psErrorText) {
    psErrorText := ""
    psPath := Trim(psPath, " `t`"")
    if (psPath = "") {
        psErrorText := fsLoc("errEnterFolder")
        return ""
    }
    if (SubStr(psPath, 1, 8) = "\\?\UNC\")
        psPath := "\\" SubStr(psPath, 9)
    else if (SubStr(psPath, 1, 4) = "\\?\")
        psPath := SubStr(psPath, 5)
    sFullPath := fsFullPath(StrReplace(psPath, "/", "\"))
    if (sFullPath = "") {
        psErrorText := fsLoc("errInvalidPath", psPath, OSError(A_LastError).Message)
        return ""
    }
    sFullPath := RTrim(sFullPath, "\")
    if (StrLen(sFullPath) > 32000) {
        psErrorText := fsLoc("errPathLimit")
        return ""
    }
    iAttributes := DllCall("GetFileAttributesW", "Str", fsApiPath(sFullPath), "UInt")
    if (iAttributes = 0xFFFFFFFF) {
        psErrorText := fsLoc("errFolderNotFound", sFullPath, OSError(A_LastError).Message)
        return ""
    }
    if !(iAttributes & 0x10) {
        psErrorText := fsLoc("errNotFolder", sFullPath)
        return ""
    }
    return sFullPath
}

; Returns the absolute form of a path (".", ".." and relative parts resolved), or "" when invalid.
;   psPath - path without the \\?\ prefix.
fsFullPath(psPath) {
    iRequired := DllCall("GetFullPathNameW", "Str", psPath, "UInt", 0, "Ptr", 0, "Ptr", 0, "UInt")
    if !iRequired
        return ""
    oFullBuffer := Buffer(iRequired * 2 + 2, 0)
    DllCall("GetFullPathNameW", "Str", psPath, "UInt", iRequired + 1, "Ptr", oFullBuffer, "Ptr", 0, "UInt")
    return StrGet(oFullBuffer)
}

; Converts a path to its long form: "C:\x" -> "\\?\C:\x", "\\server\share\x" -> "\\?\UNC\server\share\x".
;   psPath - full path without the \\?\ prefix.
fsLongPath(psPath) => SubStr(psPath, 1, 2) = "\\" ? "\\?\UNC\" SubStr(psPath, 3) : "\\?\" psPath

; Long form for calls on the item itself (drive/share roots need a trailing backslash).
;   psPath - full path without the \\?\ prefix.
fsApiPath(psPath) {
    sLongForm := fsLongPath(psPath)
    if ((StrLen(psPath) = 2 && flHasDrivePrefix(psPath)) || ((iShareLength := fiShareRootLength(psPath)) && iShareLength = StrLen(psPath)))
        sLongForm .= "\"
    return sLongForm
}

; Returns the folder part of a path ("C:\a\b.txt" -> "C:\a"; a path without "\" is returned as-is).
;   psPath - path.
fsParentPath(psPath) => (iSlash := InStr(psPath, "\", , -1)) ? SubStr(psPath, 1, iSlash - 1) : psPath

; Returns the last component of a path ("C:\a\b.txt" -> "b.txt").
;   psPath - path.
fsFileName(psPath) => SubStr(psPath, InStr(psPath, "\", , -1) + 1)

; Returns the extension of a name: the text after its last "." ("" when there is none, when the name ends
; with "." or when the "." is before position piMinDot).
;   psName - file name; piMinDot - 2 to ignore a name that only starts with "." (".hidden").
fsExtension(psName, piMinDot := 1) => ((iDot := InStr(psName, ".", , -1)) && iDot >= piMinDot) ? SubStr(psName, iDot + 1) : ""

; Tells whether a path starts with a drive letter and a colon ("C:...").
;   psPath - path.
flHasDrivePrefix(psPath) => SubStr(psPath, 2, 1) = ":" && InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZ", SubStr(psPath, 1, 1))

; Returns the length of the "\\server\share" part at the start of a path, 0 when there is none.
;   psPath - path.
fiShareRootLength(psPath) {
    if (SubStr(psPath, 1, 2) != "\\")
        return 0
    iSlash := InStr(psPath, "\", , 3)
    if (iSlash <= 3 || SubStr(psPath, iSlash + 1, 1) = "" || SubStr(psPath, iSlash + 1, 1) = "\")
        return 0
    iEnd := InStr(psPath, "\", , iSlash + 1)
    return iEnd ? iEnd - 1 : StrLen(psPath)
}

; Tells whether RegExMatch/RegExReplace accept a text as subject. AutoHotkey's PCRE replaces UTF-16
; validation with a quick check of the first and last character that uses the wrong mask, so it throws
; "execution error -10" on valid text that starts with U+DC00-U+DFFF or U+FC00-U+FFFF (e.g. the fullwidth
; "＜" U+FF1C, even U+FFFD) or ends with U+D800-U+DBFF or U+F800-U+FBFF.
;   psText - subject.
flRegExSafe(psText) {
    iLength := StrLen(psText)
    return !iLength || ((NumGet(StrPtr(psText), 0, "UShort") & 0xDC00) != 0xDC00
        && (NumGet(StrPtr(psText), (iLength - 1) * 2, "UShort") & 0xDC00) != 0xD800)
}

; Returns a path relative to the searched folder, or the path itself when it is outside it.
;   psPath - full path.
fsRelativeToRoot(psPath) {
    sPrefix := oApp.sRoot "\"
    return (StrLen(psPath) > StrLen(sPrefix) && SubStr(psPath, 1, StrLen(sPrefix)) = sPrefix) ? SubStr(psPath, StrLen(sPrefix) + 1) : psPath
}

; ----------------------------------------------------------------------------- formatting
; Formats a byte count in multiples: binary (KiB, MiB, GiB... base 1024) or SI (kB, MB, GB... base 1000)
; depending on the selector, with about 3 significant digits.
;   piByteCount - integer number of bytes (>= 0).
fsFormatBytes(piByteCount) {
    lUseSI := oApp.sUnitStyle = "si"
    iBase := lUseSI ? 1000 : 1024
    aUnitNames := lUseSI ? ["B", "kB", "MB", "GB", "TB", "PB", "EB"] : ["B", "KiB", "MiB", "GiB", "TiB", "PiB", "EiB"]
    if (piByteCount < iBase)
        return fsFormatNumber(piByteCount) " B"
    fScaled := piByteCount, iUnitIndex := 1
    while (fScaled >= iBase && iUnitIndex < aUnitNames.Length)
        fScaled /= iBase, iUnitIndex++
    iDecimals := fScaled < 10 ? 2 : fScaled < 100 ? 1 : 0   ; about 3 significant digits
    return fsFormatNumber(fScaled, iDecimals) " " aUnitNames[iUnitIndex]
}

; Formats a number with the given decimals and the selected separators (EU: 1.234.567,89 - US: 1,234,567.89).
;   pfValue - number; piDecimals - digits after the decimal mark (default 0).
fsFormatNumber(pfValue, piDecimals := 0) {
    sPlainText := Format("{:." piDecimals "f}", pfValue)
    sSignText := ""
    if (SubStr(sPlainText, 1, 1) = "-")
        sSignText := "-", sPlainText := SubStr(sPlainText, 2)
    iPointPosition := InStr(sPlainText, ".")
    sIntegerDigits := iPointPosition ? SubStr(sPlainText, 1, iPointPosition - 1) : sPlainText
    sFractionDigits := iPointPosition ? SubStr(sPlainText, iPointPosition + 1) : ""
    lUseUS := oApp.sNumberStyle = "us"
    sIntegerDigits := RegExReplace(sIntegerDigits, "\d(?=(\d{3})+$)", "$0" (lUseUS ? "," : "."))
    return sSignText sIntegerDigits (sFractionDigits != "" ? (lUseUS ? "." : ",") sFractionDigits : "")
}

; Converts a FILETIME (UTC) to local time text "yyyy-mm-dd hh:mm:ss[.fffffff]", using the daylight saving
; rules of that date.
;   ptFileTime - 64-bit integer (100 ns units since 1601-01-01 UTC); <= 0 returns "".
;   plFraction - true to append the fraction of a second (7 digits), false for whole seconds.
fsFileTimeToText(ptFileTime, plFraction := true) {
    if (ptFileTime <= 0)
        return ""
    oFileTimeBuffer := Buffer(8), oSystemTime := Buffer(16), oLocalTime := Buffer(16)
    NumPut("Int64", ptFileTime, oFileTimeBuffer)
    if !DllCall("FileTimeToSystemTime", "Ptr", oFileTimeBuffer, "Ptr", oSystemTime)
        return "?"
    if !DllCall("SystemTimeToTzSpecificLocalTime", "Ptr", 0, "Ptr", oSystemTime, "Ptr", oLocalTime)
        oLocalTime := oSystemTime
    sWholeSeconds := Format("{:04}-{:02}-{:02} {:02}:{:02}:{:02}"
        , NumGet(oLocalTime, 0, "UShort"), NumGet(oLocalTime, 2, "UShort"), NumGet(oLocalTime, 6, "UShort")
        , NumGet(oLocalTime, 8, "UShort"), NumGet(oLocalTime, 10, "UShort"), NumGet(oLocalTime, 12, "UShort"))
    return plFraction ? sWholeSeconds Format(".{:07}", Mod(ptFileTime, 10000000)) : sWholeSeconds
}

; Difference between two FILETIMEs in 100 ns units (second - first). With plSubSecond false, both times are
; truncated to whole seconds first, so fractions of a second never count.
;   ptFirstTime/ptSecondTime - 64-bit FILETIME integers; plSubSecond - true to keep the fractions.
fiTimeDelta(ptFirstTime, ptSecondTime, plSubSecond) => plSubSecond ? ptSecondTime - ptFirstTime
    : (ptSecondTime // 10000000 - ptFirstTime // 10000000) * 10000000

; Formats a time difference as signed "Xd Xh Xm Xs", leaving out the parts that are zero (e.g. "+3h",
; "-1d 2h 5s"); "0s" when there is no difference. Days use the thousands separator of the number format.
;   piDelta100ns - difference in 100 ns units; plFraction - true to keep the fraction of a second.
fsFormatDelta(piDelta100ns, plFraction := true) {
    sSignText := piDelta100ns < 0 ? "-" : "+"
    iTotal100ns := Abs(piDelta100ns)
    iWholeSeconds := iTotal100ns // 10000000
    iFraction100ns := plFraction ? Mod(iTotal100ns, 10000000) : 0
    iDays := iWholeSeconds // 86400
    iHours := Mod(iWholeSeconds, 86400) // 3600
    iMinutes := Mod(iWholeSeconds, 3600) // 60
    iSeconds := Mod(iWholeSeconds, 60)
    aParts := []
    if (iDays)
        aParts.Push(fsFormatNumber(iDays) "d")
    if (iHours)
        aParts.Push(iHours "h")
    if (iMinutes)
        aParts.Push(iMinutes "m")
    if (iFraction100ns)   ; seconds with their fraction (up to 7 digits, trailing zeros dropped)
        aParts.Push(iSeconds (oApp.sNumberStyle = "us" ? "." : ",") RTrim(Format("{:07}", iFraction100ns), "0") "s")
    else if (iSeconds)
        aParts.Push(iSeconds "s")
    return aParts.Length ? sSignText fsJoinArray(aParts, " ") : "0s"
}

; Joins the items of an array with a separator and returns the text.
;   paItems - array of values; psSeparator - text placed between items.
fsJoinArray(paItems, psSeparator) {
    sJoined := ""
    for xItem in paItems
        sJoined .= (A_Index > 1 ? psSeparator : "") xItem
    return sJoined
}
