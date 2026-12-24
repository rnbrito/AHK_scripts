#Requires AutoHotkey v2.0
#SingleInstance Off
; =============================================================================
;  TimestampSync — copies modified/created dates from one folder tree (source)
;  to another tree with an equivalent structure (destination).
;
;  Version 1.7.1 — 2026-10-18
;
;  Command line:
;    TimestampSync.ahk [source_folder] [destination_folder] [listing.tsv]
;    TimestampSync.ahk /src <folder> /dst <folder> [/restore <state.ini>]
;    Without switches, the 1st folder is the source and the 2nd the destination;
;    a file is loaded as a listing. Dropping folders onto the script icon in
;    Explorer works the same way (the "↑↓" button swaps them if needed).
;
;  Workflow:
;    1. Scan source  -> builds the listing (relative path, size, dates)
;                       and writes a temporary copy to %TEMP%.
;       (or) Load a previously exported listing (the source does not need
;            to be reachable).
;    2. Compare with the destination -> grid of differences, filled live.
;    3. Apply timestamps to the checked items.
;
;  Features:
;    Interface
;    * English or Portuguese UI ("Language / Idioma" selector); always starts
;      in English. All UI texts live in the STRINGS table.
;    * Grid filled live during the comparison, with status, relative path,
;      type, sizes, source/destination dates and notes columns (including the
;      difference Δ = destination − source); sortable by column.
;    * Sizes shown in multiples, binary (KiB, MiB, GiB… base 1024, default) or
;      SI (kB, MB, GB… base 1000); size columns sort by the exact byte count,
;      and exports include the exact bytes.
;    * Number format selector for every number in the UI: EU/global (1.234,56,
;      default) or US (1,234.56). Dates stay in ISO format.
;    * Status bar progress (items, differences, file X of Y while checking
;      content, hash %) and a Cancel button.
;    * Drag and drop onto the window: one folder (source, or destination when
;      dropped on its field), two folders (source + destination) or a listing
;      file. "↑↓" button swaps source and destination.
;    * Source/destination fields autocomplete folder paths while typing (the
;      same Windows autocomplete as the Run dialog).
;    * Every control, path fields included, is disabled while a scan,
;      comparison or apply is running (only Cancel stays active).
;    * Grid context menu: copy paths, show in Explorer.
;    * Export the grid results as TSV.
;    * Own icon (TimestampSync.ico), also used when compiling with Ahk2Exe.
;
;    Listing
;    * Recursive scan of the source; dates stored as FILETIME (UTC, 100 ns
;      precision); temporary listing in %TEMP% and TSV export/load to compare
;      later without access to the source.
;
;    Comparison
;    * Detects differences in dates (modified and/or created, with a tolerance
;      in ms), size (with the exact bytes in the notes), type, items missing
;      from the destination and items that exist only in the destination.
;      Defaults: only the modified date is compared; created date, folders,
;      missing items, destination-only items and online-only files are off.
;    * Optional content check when dates differ: first and last 512 bytes and,
;      if equal, a full hash (SHA-256/SHA-512 via CNG).
;
;    Exclusions
;    * Text box with patterns (one per line; folders end with \ or /;
;      wildcards * ? **; name rules or rules anchored to the root).
;    * Visual selection before the scan ("+ Files...", "+ Folder...") and
;      after it ("Review as tree...": unchecking items creates the rules).
;    * Volume root (C:\, D:\, volume mounted in a folder) as source: the
;      exclusions \System Volume Information\ and \$RECYCLE.BIN\ are pre-filled.
;    * "Include online-only files" (unchecked by default): OneDrive/Dropbox/
;      Google Drive placeholders (RECALL_ON_DATA_ACCESS/RECALL_ON_OPEN/OFFLINE).
;      Reading/changing dates does not download the file; the content check
;      never reads online-only files.
;
;    Paths and links
;    * Every file system access uses the \\?\ (or \\?\UNC\) prefix — paths up
;      to ~32,767 characters, regardless of the LongPathsEnabled setting.
;    * File symlinks, folder symlinks and junctions are ALWAYS changed on the
;      link itself (FILE_FLAG_OPEN_REPARSE_POINT); the target is never touched,
;      whether it is valid or not.
;    * "Follow folder symlinks/junctions": descends into the linked folders
;      (with cycle protection). Off: the link is listed as an item.
;    * "Follow file symlinks": the compared size is the target file's size
;      (the dates are still the link's own).
;
;    Permissions
;    * As administrator, enables SeBackupPrivilege/SeRestorePrivilege (changes
;      items without explicit write permission). The "Restart as
;      administrator..." button reopens the script through UAC, keeping the
;      window state (paths are passed on the command line).
;
;  Listing format (UTF-8, TAB-separated):
;    "#key<TAB>value" lines = metadata
;    type  relative_path  size  ctime  mtime  attributes  reparse_tag
;    type: F=file D=folder LF=file symlink LD=folder symlink J=junction
; =============================================================================

;@Ahk2Exe-SetMainIcon TimestampSync.ico
; Icon (tray + windows): TimestampSync.ico in the same folder as the script
if (!A_IsCompiled && FileExist(A_ScriptDir "\TimestampSync.ico"))
    TraySetIcon(A_ScriptDir "\TimestampSync.ico")

; ----------------------------------------------------------------------------- UI texts [English, Portuguese]
STRINGS := Map(
    "appTitle", ["TimestampSync — file timestamp transfer", "TimestampSync — transferência de datas de arquivos"],
    "adminTitle", ["   [Administrator]", "   [Administrador]"],
    "lblSource", ["Source folder:", "Pasta de origem:"],
    "lblListing", ["Listing:", "Listagem:"],
    "lblDest", ["Destination folder:", "Pasta de destino:"],
    "btnScan", ["1. Scan source", "1. Escanear origem"],
    "listingNone", ["(none — scan the source or load a listing)", "(nenhuma — escaneie a origem ou carregue uma listagem)"],
    "btnLoad", ["Load...", "Carregar..."],
    "btnExport", ["Export...", "Exportar..."],
    "btnCompare", ["2. Compare with destination", "2. Comparar com destino"],
    "chkFollowDir", ["Follow folder symlinks/junctions", "Seguir symlinks/junctions de pastas"],
    "chkFollowFile", ["Follow file symlinks (target size)", "Seguir symlinks de arquivos (tamanho do alvo)"],
    "chkDirs", ["Include folders", "Incluir pastas"],
    "chkExtras", ["List items only in destination", "Listar itens só no destino"],
    "chkMissing", ["List items missing from destination", "Listar itens inexistentes no destino"],
    "chkMod", ["Modified date", "Data de modificação"],
    "chkCre", ["Created date", "Data de criação"],
    "lblTol", ["Tolerance (ms):", "Tolerância (ms):"],
    "btnCancel", ["Cancel", "Cancelar"],
    "chkOnline", ["Include online-only files (OneDrive/Dropbox/Google Drive)", "Incluir arquivos somente online (OneDrive/Dropbox/Google Drive)"],
    "chkContent", ["If dates differ, check the content:", "Se as datas diferirem, verificar o conteúdo:"],
    "btnAdmin", ["Restart as administrator...", "Reexecutar como administrador..."],
    "lblExcl", ["Scan exclusions — one pattern per line; folders end with \ or / (see `"Syntax...`").", "Exclusões da varredura — um padrão por linha; pastas terminam com \ ou / (veja `"Sintaxe...`")."],
    "btnExclFiles", ["+ Files...", "+ Arquivos..."],
    "btnExclDir", ["+ Folder...", "+ Pasta..."],
    "btnExclTree", ["Review as tree...", "Revisar em árvore..."],
    "btnExclHelp", ["Syntax...", "Sintaxe..."],
    "colStatus", ["Status", "Status"],
    "colPath", ["Relative path", "Caminho relativo"],
    "colKind", ["Type", "Tipo"],
    "colSizeSrc", ["Source size", "Tam. origem"],
    "colSizeDst", ["Dest. size", "Tam. destino"],
    "colModSrc", ["Modified (source)", "Modificação origem"],
    "colModDst", ["Modified (dest.)", "Modificação destino"],
    "colCreSrc", ["Created (source)", "Criação origem"],
    "colCreDst", ["Created (dest.)", "Criação destino"],
    "colNotes", ["Notes (Δ = dest. − source)", "Obs. (Δ = destino − origem)"],
    "btnAll", ["Check all", "Marcar todos"],
    "btnNone", ["Uncheck all", "Desmarcar todos"],
    "btnDates", ["Check dates ≠ only", "Marcar só datas ≠"],
    "btnApply", ["3. Apply timestamps to checked", "3. Aplicar timestamps aos marcados"],
    "btnExportRes", ["Export results...", "Exportar resultado..."],
    "sbAdminPriv", ["Administrator: backup/restore privileges enabled.", "Administrador: privilégios de backup/restauração ativos."],
    "sbAdminNoPriv", ["Administrator, but the backup/restore privileges could not be enabled.", "Administrador, mas não foi possível ativar os privilégios de backup/restauração."],
    "sbNotAdmin", ["Not elevated: items without write permission cannot be changed (use `"Restart as administrator...`").", "Sem privilégios de administrador: itens sem permissão de escrita não poderão ser alterados (use `"Reexecutar como administrador...`")."],
    "sbLanguage", ["Interface language: English", "Idioma da interface: português"],
    "pickSource", ["Select the SOURCE folder", "Selecione a pasta de ORIGEM"],
    "pickDest", ["Select the DESTINATION folder", "Selecione a pasta de DESTINO"],
    "progressItems", ["{}: {} items — {}", "{}: {} itens — {}"],
    "scanning", ["Scanning source", "Escaneando origem"],
    "scanningExtras", ["Scanning destination (extras)", "Escaneando destino (extras)"],
    "comparing", ["Comparing ({} difference(s) so far)", "Comparando ({} divergência(s) até agora)"],
    "applying", ["Applying", "Aplicando"],
    "errScan", ["Scan error:`n{}`n`n{} (line {}){}", "Erro ao escanear:`n{}`n`n{} (linha {}){}"],
    "scanCanceled", ["Scan canceled — previous listing kept.", "Escaneamento cancelado — listagem anterior mantida."],
    "tempSaved", [" Temporary listing: {}", " Listagem temporária: {}"],
    "tempFailed", [" (failed to write the temporary listing: {})", " (falha ao gravar listagem temporária: {})"],
    "scanDone", ["{} items scanned in {} s ({} excluded by rules{}).", "{} itens escaneados em {} s ({} excluído(s) pelas regras{})."],
    "scanOnlineSkipped", [", {} online-only skipped", ", {} somente online ignorado(s)"],
    "errsSource", ["Source items/folders that could not be read", "Itens/pastas da origem que não puderam ser lidos"],
    "errsDest", ["Destination folders that could not be read", "Pastas do destino que não puderam ser lidas"],
    "andMore", ["… and {} more", "… e mais {}"],
    "rootLabel", ["(root)", "(raiz)"],
    "listingInfo", ["{} items: {} files, {} folders, {} file symlinks, {} folder links/junctions{} — source: {} ({})", "{} itens: {} arquivos, {} pastas, {} symlinks de arquivo, {} links de pasta/junctions{} — origem: {} ({})"],
    "listingExcl", [" — {} excluded by the current rules", " — {} excluído(s) pelas regras atuais"],
    "errLinkTarget", ["{} — link target unreachable", "{} — alvo do link inacessível"],
    "noteLinkNotFollowed", ["link target unreachable — not followed", "alvo do link inacessível — não seguido"],
    "noteCycle", ["cycle detected — not followed", "ciclo detectado — não seguido"],
    "noteSymlinkTarget", ["symlink target unreachable", "alvo do symlink inacessível"],
    "noListing", ["There is no listing to export.", "Não há listagem para exportar."],
    "exportListingTitle", ["Export listing", "Exportar listagem"],
    "listingFilter", ["Listing (*.tsv)", "Listagem (*.tsv)"],
    "listingFilterOpen", ["Listing (*.tsv; *.txt)", "Listagem (*.tsv; *.txt)"],
    "listingFileName", ["timestamp_listing_", "listagem_timestamps_"],
    "listingExported", ["Listing exported: {} — {} items{}", "Listagem exportada: {} — {} itens{}"],
    "excludedByRules", [" ({} excluded by rules)", " ({} excluído(s) pelas regras)"],
    "errExport", ["Export failed:`n{}", "Falha ao exportar:`n{}"],
    "loadListingTitle", ["Load listing", "Carregar listagem"],
    "errRead", ["Could not read the file:`n{}", "Não foi possível ler o arquivo:`n{}"],
    "notListing", ["The file does not look like a TimestampSync listing.", "O arquivo não parece ser uma listagem do TimestampSync."],
    "listingLoaded", ["Listing loaded: {} — {} items{}", "Listagem carregada: {} — {} itens{}"],
    "invalidLines", [", {} invalid line(s) ignored", ", {} linha(s) inválida(s) ignorada(s)"],
    "needSourceForPick", ["Enter a valid source folder — the chosen items must be inside it.`n`n{}", "Informe uma pasta de origem válida — os itens escolhidos precisam estar dentro dela.`n`n{}"],
    "pickExclFiles", ["Select files to EXCLUDE (inside the source)", "Selecione arquivos a EXCLUIR (dentro da origem)"],
    "filesOutside", ["{} file(s) outside the source folder were ignored.", "{} arquivo(s) fora da pasta de origem foram ignorados."],
    "filesAdded", ["{} file(s) added to the exclusions.", "{} arquivo(s) adicionados às exclusões."],
    "pickExclDir", ["Select a folder to EXCLUDE (inside the source)", "Selecione uma pasta a EXCLUIR (dentro da origem)"],
    "dirMustBeInside", ["The folder must be INSIDE the source folder (and not the root itself).", "A pasta precisa estar DENTRO da pasta de origem (e não ser a própria raiz)."],
    "dirAdded", ["Folder added to the exclusions: {}", "Pasta adicionada às exclusões: {}"],
    "helpTitle", [" — exclusion syntax", " — sintaxe das exclusões"],
    "helpText", ["One rule per line (case-insensitive):`n`n"
        . "• Ends with \ or /  →  FOLDER rule (excludes the folder and all its contents).`n"
        . "   No trailing slash  →  FILE rule (includes file symlinks).`n`n"
        . "• No \ in the middle  →  matches the NAME at any level:`n"
        . "      *.tmp      Thumbs.db      ~$*      node_modules\      .git\`n`n"
        . "• With \ (or starting with \)  →  path relative to the source root:`n"
        . "      \backup\      \a.txt      docs\*.bak      photos\2020\`n`n"
        . "• Wildcards:  *  anything except \     ?  one character     **  anything, including \`n"
        . "      **\cache\   (cache folder at any depth — same as  cache\ )`n"
        . "      \proj\**\*.obj   (*.obj at any level below \proj)`n`n"
        . "• Lines starting with # or `; are comments.`n`n"
        . "Rules apply when scanning the source and are re-applied when comparing and exporting "
        . "(and when scanning destination extras). Removing a rule only brings items back after a new scan.`n"
        . "`"+ Files...`" / `"+ Folder...`" pick items before the scan; `"Review as tree...`" "
        . "lets you uncheck items after the scan.",
        "Uma regra por linha (maiúsculas/minúsculas são indiferentes):`n`n"
        . "• Termina com \ ou /  →  regra de PASTA (exclui a pasta e todo o conteúdo).`n"
        . "   Sem barra no final  →  regra de ARQUIVO (inclui symlinks de arquivo).`n`n"
        . "• Sem \ no meio  →  vale para o NOME em qualquer nível:`n"
        . "      *.tmp      Thumbs.db      ~$*      node_modules\      .git\`n`n"
        . "• Com \ (ou começando com \)  →  caminho relativo à raiz da origem:`n"
        . "      \backup\      \a.txt      docs\*.bak      fotos\2020\`n`n"
        . "• Curingas:  *  qualquer coisa exceto \     ?  um caractere     **  qualquer coisa, inclusive \`n"
        . "      **\cache\   (pasta cache em qualquer profundidade — igual a  cache\ )`n"
        . "      \proj\**\*.obj   (*.obj em qualquer nível abaixo de \proj)`n`n"
        . "• Linhas iniciadas por # ou `; são comentários.`n`n"
        . "As regras valem na varredura da origem e também são reaplicadas ao comparar e ao exportar "
        . "(e na varredura de extras do destino). Remover uma regra só traz itens de volta após nova varredura.`n"
        . "`"+ Arquivos...`" / `"+ Pasta...`" escolhem itens antes da varredura; `"Revisar em árvore...`" "
        . "permite desmarcar itens depois da varredura."],
    "needListing", ["Scan the source or load a listing first.", "Escaneie a origem ou carregue uma listagem primeiro."],
    "treeTitle", ["Review listing — UNCHECK what should be excluded", "Revisar listagem — DESMARQUE o que deve ser excluído"],
    "treeHint", ["Unchecking a folder excludes all of its contents. Folders load when expanded.", "Desmarcar uma pasta exclui todo o seu conteúdo. Pastas são carregadas ao expandir."],
    "treeCheckAll", ["Check all", "Marcar tudo"],
    "treeUncheckAll", ["Uncheck all", "Desmarcar tudo"],
    "treeApply", ["Apply exclusions", "Aplicar exclusões"],
    "treeApplied", ["{} exclusion rule(s) added from the tree review.", "{} regra(s) de exclusão adicionada(s) pela revisão em árvore."],
    "sameAsSource", ["The destination is the same folder as the listing's source. Continue?", "O destino é a mesma pasta de origem da listagem. Continuar?"],
    "compareDone", ["{}{} difference(s) in {} items checked ({} excluded) — dates: {}, content ≠: {}, size: {}, type: {}, missing: {}, only in destination: {}, errors: {}{} ({} s)", "{}{} divergência(s) em {} itens verificados ({} excluídos) — datas: {}, conteúdo ≠: {}, tamanho: {}, tipo: {}, inexistentes: {}, só no destino: {}, erros: {}{} ({} s)"],
    "canceledTag", ["[CANCELED] ", "[CANCELADO] "],
    "notListed", ["{} (not listed)", "{} (não listados)"],
    "contentChecked", [" — content checked in {} file(s){}", " — conteúdo verificado em {} arquivo(s){}"],
    "sourceUnreachableTag", [" (source unreachable!)", " (origem inacessível!)"],
    "stOnlyDest", ["Only in destination", "Só existe no destino"],
    "stDestError", ["Error reading destination", "Erro ao ler destino"],
    "stMissing", ["Missing from destination", "Inexistente no destino"],
    "stType", ["Type ≠", "Tipo ≠"],
    "stSize", ["Size ≠", "Tamanho ≠"],
    "stMod", ["Modified ≠", "Modificação ≠"],
    "stCre", ["Created ≠", "Criação ≠"],
    "stContent", ["Content ≠", "Conteúdo ≠"],
    "stEqual", ["Equal", "Igual"],
    "deltaMod", ["Δmod {}", "Δmod {}"],
    "deltaCre", ["Δcre {}", "Δcri {}"],
    "stApplied", ["✔ Applied", "✔ Aplicado"],
    "stStill", [" — still: {}", " — ainda: {}"],
    "stAppliedDiffers", ["⚠ Applied, but differs: {}", "⚠ Aplicado, mas difere: {}"],
    "stApplyFailed", ["✖ ERROR applying", "✖ ERRO ao aplicar"],
    "noteFsResolution", ["file system date resolution? (adjust the tolerance)", "resolução de datas do sistema de arquivos? (ajuste a tolerância)"],
    "stChecking", ["⏳ Checking content…", "⏳ Verificando conteúdo…"],
    "noteLongSrc", ["long path in source ({})", "caminho longo na origem ({})"],
    "noteLongDst", ["long path in destination ({})", "caminho longo no destino ({})"],
    "noteSrc", ["source: {}", "origem: {}"],
    "noteDst", ["destination: {}", "destino: {}"],
    "noteSrcOnline", ["source is online-only", "origem somente online"],
    "noteDstOnline", ["destination is online-only", "destino somente online"],
    "ctSrcUnreachable", ["content not checked: source unreachable", "conteúdo não verificado: origem inacessível"],
    "ctOnline", ["content not checked: online-only (avoids download)", "conteúdo não verificado: somente online (evita download)"],
    "ctOpenSrc", ["content not checked (source): {}", "conteúdo não verificado (origem): {}"],
    "ctOpenDst", ["content not checked (destination): {}", "conteúdo não verificado (destino): {}"],
    "ctSizeNow", ["content ≠ (current size differs)", "conteúdo ≠ (tamanho atual difere)"],
    "ctEmpty", ["content equal (empty)", "conteúdo igual (vazio)"],
    "ctReadFail", ["content not checked: read failure", "conteúdo não verificado: falha de leitura"],
    "ctHead", ["content ≠ (first 512 bytes)", "conteúdo ≠ (512 bytes iniciais)"],
    "ctTail", ["content ≠ (last 512 bytes)", "conteúdo ≠ (512 bytes finais)"],
    "ctBytes", ["content equal (byte by byte)", "conteúdo igual (comparado byte a byte)"],
    "ctHashFail", ["content not checked: hash failure", "conteúdo não verificado: falha no hash"],
    "ctCanceled", ["content not checked (canceled)", "conteúdo não verificado (cancelado)"],
    "ctEqualHash", ["content equal ({})", "conteúdo igual ({})"],
    "ctDiffHash", ["content ≠ ({})", "conteúdo ≠ ({})"],
    "progContent", ["Checking content — file {} of {} ({}%, {} in total)", "Verificando conteúdo — arquivo {} de {} ({}%, {} no total)"],
    "progContentShort", ["Checking content", "Verificando conteúdo"],
    "progHash", [" — hash {}%", " — hash {}%"],
    "hashSrcTag", [" (source)", " (origem)"],
    "hashDstTag", [" (destination)", " (destino)"],
    "volumeDefaults", ["Volume root: default exclusions added (System Volume Information, $RECYCLE.BIN). Remove them from the box to include them.", "Raiz de volume: exclusões padrão adicionadas (System Volume Information, $RECYCLE.BIN). Remova-as da caixa se quiser incluí-las."],
    "errSaveState", ["Could not save the current state:`n{}", "Não foi possível salvar o estado atual:`n{}"],
    "elevationCanceled", ["Elevation canceled — continuing without administrator privileges.", "Elevação cancelada — continuando sem privilégios de administrador."],
    "needCompare", ["Run the comparison first.", "Faça a comparação primeiro."],
    "needDateKind", ["Check at least one date (modified and/or created) to transfer.", "Marque ao menos uma data (modificação e/ou criação) para transferir."],
    "noneChecked", ["No items checked.", "Nenhum item marcado."],
    "whatBoth", ["modified and created", "modificação e criação"],
    "whatMod", ["modified", "modificação"],
    "whatCre", ["created", "criação"],
    "confirmApply", ["Apply the listing's {} dates to {} item(s) in:`n`n{}`n`nSymlinks and junctions are changed on the link itself (the target is not touched).`n`nContinue?", "Aplicar as datas de {} da listagem em {} item(ns) de:`n`n{}`n`nSymlinks e junctions são alterados no próprio link (o alvo não é tocado).`n`nContinuar?"],
    "applySummary", ["{}Applied: {}   Applied but still different: {}   Failures: {}   Skipped (no source/destination): {}", "{}Aplicados: {}   Aplicados mas ainda diferentes: {}   Falhas: {}   Ignorados (sem origem/destino): {}"],
    "emptyGrid", ["The grid is empty.", "A grade está vazia."],
    "exportResultsTitle", ["Export results", "Exportar resultado"],
    "resultsFileName", ["comparison_results_", "resultado_comparacao_"],
    "resultsExported", ["Results exported: {}", "Resultado exportado: {}"],
    "menuCopyRel", ["Copy relative path", "Copiar caminho relativo"],
    "menuCopyDst", ["Copy full destination path", "Copiar caminho completo no destino"],
    "menuShowDst", ["Show in Explorer (destination)", "Mostrar no Explorer (destino)"],
    "menuShowSrc", ["Show in Explorer (source)", "Mostrar no Explorer (origem)"],
    "pathTooLongExplorer", ["Path too long for Explorer ({} characters). Copied to the clipboard.", "Caminho longo demais para o Explorer ({} caracteres). Copiado para a área de transferência."],
    "errEnterFolder", ["Enter a folder.", "Informe uma pasta."],
    "errInvalidPath", ["Invalid path:`n{}`n{}", "Caminho inválido:`n{}`n{}"],
    "errPathLimit", ["The path exceeds the Windows limit (~32,767 characters).", "Caminho excede o limite do Windows (~32.767 caracteres)."],
    "errFolderNotFound", ["Folder not found or inaccessible:`n{}`n{}", "Pasta não encontrada ou inacessível:`n{}`n{}"],
    "errNotFolder", ["Not a folder:`n{}", "Não é uma pasta:`n{}"],
    "kindFile", ["file", "arquivo"],
    "kindDir", ["folder", "pasta"],
    "kindFileLink", ["file symlink", "symlink arq."],
    "kindDirLink", ["folder symlink", "symlink pasta"],
    "kindJunction", ["junction", "junction"],
    "lblUnits", ["Size units:", "Unidades de tamanho:"],
    "unitsBinary", ["Binary (KiB, MiB, GiB…)", "Binário (KiB, MiB, GiB…)"],
    "unitsSI", ["SI (kB, MB, GB…)", "SI (kB, MB, GB…)"],
    "lblNumbers", ["Number format:", "Formato numérico:"],
    "numbersEU", ["EU/global (1.234,56)", "UE/global (1.234,56)"],
    "numbersUS", ["US (1,234.56)", "EUA (1,234.56)"],
    "sbFormat", ["Display format — example: {} / {}", "Formato de exibição — exemplo: {} / {}"],
    "noteSizeBytes", ["bytes: {} → {}", "bytes: {} → {}"],
    "colBytesSrc", ["Source bytes", "Bytes origem"],
    "colBytesDst", ["Dest. bytes", "Bytes destino"]
)
COLUMN_KEYS := ["colStatus", "colPath", "colKind", "colSizeSrc", "colSizeDst", "colModSrc", "colModDst", "colCreSrc", "colCreDst", "colNotes"]
COLUMN_INDEX := 11       ; hidden column with the result index (survives grid sorting)
SRC_BYTES_COLUMN := 12   ; hidden columns with the exact sizes in bytes (sorting and export)
DST_BYTES_COLUMN := 13

TEMP_LIST := A_Temp "\TimestampSync_listagem.tsv"
; default exclusions when the chosen root is a volume root (C:\, D:\, mount folder...)
VOLUME_EXCLUDES := ["\System Volume Information\", "\$RECYCLE.BIN\"]
; "online-only" files (Files On-Demand): RECALL_ON_DATA_ACCESS | RECALL_ON_OPEN | OFFLINE
ONLINE_MASK := 0x400000 | 0x40000 | 0x1000
; check boxes saved/restored when restarting as administrator
STATE_CHECKBOXES := ["chkFollowDir", "chkFollowFile", "chkDirs", "chkExtras", "chkMissing", "chkMod", "chkCre", "chkOnline", "chkContent"]

App := {lang: "en", list: [], meta: Map(), results: [], opts: "", dstRoot: "", cancel: false, lastTick: 0
    , scanRules: [], scanExcluded: 0, lastExcluded: 0, scanOnline: false, scanOnlineExcluded: 0
    , contentProgress: "", localized: [], localizedLists: [], busy: false
    , unitStyle: "binary", numberStyle: "eu"}   ; defaults: binary multiples (KiB, MiB...) and EU separators (1.234,56)
App.privileges := EnablePrivilege("SeBackupPrivilege") && EnablePrivilege("SeRestorePrivilege")

; ----------------------------------------------------------------------------- GUI
MainWin := Gui("+Resize +MinSize1020x630")
MainWin.SetFont("s9", "Segoe UI")
Ui := {}

AddLocalized("Text", "x10 y14 w115", "lblSource")
Ui.edSrc := MainWin.AddEdit("x130 y10 w500 h23")
Ui.btnSrc := MainWin.AddButton("x635 y10 w30 h23", "...")
Ui.btnScan := AddLocalized("Button", "x670 y10 w180 h23", "btnScan")

AddLocalized("Text", "x10 y46 w80", "lblListing")
Ui.btnSwap := MainWin.AddButton("x95 y42 w30 h23", "↑↓")   ; swaps source and destination
Ui.edList := MainWin.AddEdit("x130 y42 w500 h23 ReadOnly")
Ui.btnLoad := AddLocalized("Button", "x635 y42 w105 h23", "btnLoad")
Ui.btnExport := AddLocalized("Button", "x745 y42 w105 h23", "btnExport")

AddLocalized("Text", "x10 y78 w115", "lblDest")
Ui.edDst := MainWin.AddEdit("x130 y74 w500 h23")
Ui.btnDst := MainWin.AddButton("x635 y74 w30 h23", "...")
Ui.btnCompare := AddLocalized("Button", "x670 y74 w180 h23 Default", "btnCompare")

Ui.chkFollowDir := AddLocalized("Checkbox", "x10 y110", "chkFollowDir")
Ui.chkFollowFile := AddLocalized("Checkbox", "x+20 yp", "chkFollowFile")
Ui.chkDirs := AddLocalized("Checkbox", "x+20 yp", "chkDirs")
Ui.chkExtras := AddLocalized("Checkbox", "x+20 yp", "chkExtras")
Ui.chkMissing := AddLocalized("Checkbox", "x+20 yp", "chkMissing")

Ui.chkMod := AddLocalized("Checkbox", "x10 y136 Checked", "chkMod")
Ui.chkCre := AddLocalized("Checkbox", "x+20 yp", "chkCre")
AddLocalized("Text", "x+25 yp", "lblTol")
Ui.edTol := MainWin.AddEdit("x+5 yp-3 w60 h21 Number", "0")
Ui.btnCancel := AddLocalized("Button", "x+25 yp-1 w90 h23 Disabled", "btnCancel")
Ui.lblLang := MainWin.AddText("x900 y140", "Language / Idioma:")
Ui.ddlLang := MainWin.AddDropDownList("x+5 y136 w100 Choose1", ["English", "Português"])

Ui.chkOnline := AddLocalized("Checkbox", "x10 y164", "chkOnline")
Ui.chkContent := AddLocalized("Checkbox", "x+20 yp", "chkContent")
Ui.ddlHash := MainWin.AddDropDownList("x+5 yp-3 w80 Choose1", ["SHA-256", "SHA-512"])
Ui.btnAdmin := AddLocalized("Button", "x900 yp-1 w230 h23", "btnAdmin")
if (A_IsAdmin)
    Ui.btnAdmin.Visible := false

AddLocalized("Text", "x10 y194", "lblUnits")
Ui.ddlUnits := AddLocalizedList("x+5 y190 w190", ["unitsBinary", "unitsSI"])
AddLocalized("Text", "x+25 y194", "lblNumbers")
Ui.ddlNumbers := AddLocalizedList("x+5 y190 w190", ["numbersEU", "numbersUS"])

AddLocalized("Text", "x10 y218", "lblExcl")
Ui.edExcl := MainWin.AddEdit("x10 y236 w800 h96 Multi WantReturn -Wrap HScroll")
Ui.btnExclFiles := AddLocalized("Button", "x815 y236 w150 h23", "btnExclFiles")
Ui.btnExclDir := AddLocalized("Button", "x815 y260 w150 h23", "btnExclDir")
Ui.btnExclTree := AddLocalized("Button", "x815 y284 w150 h23", "btnExclTree")
Ui.btnExclHelp := AddLocalized("Button", "x815 y308 w150 h23", "btnExclHelp")

GRID_TOP := 340
columnTitles := []
for columnKey in COLUMN_KEYS
    columnTitles.Push(Loc(columnKey))
columnTitles.Push("#", "bytesSrc", "bytesDst")
Ui.lv := MainWin.AddListView("x10 y" GRID_TOP " w900 h300 Checked Grid", columnTitles)
; size columns show multiples (text): sorting uses the hidden byte columns (OnGridColumnClick)
for columnNumber, columnWidth in [170, 330, 100, "95 Right NoSort", "95 Right NoSort", 180, 180, 180, 180, 260, "0 Integer", "0 Integer", "0 Integer"]
    Ui.lv.ModifyCol(columnNumber, columnWidth)

Ui.btnAll := AddLocalized("Button", "x10 y470 w110 h28", "btnAll")
Ui.btnNone := AddLocalized("Button", "x+5 yp w120 h28", "btnNone")
Ui.btnDates := AddLocalized("Button", "x+5 yp w130 h28", "btnDates")
Ui.btnApply := AddLocalized("Button", "x+15 yp w260 h28", "btnApply")
Ui.btnExportRes := AddLocalized("Button", "x750 yp w150 h28", "btnExportRes")
Ui.statusBar := MainWin.AddStatusBar()
EnablePathAutoComplete(Ui.edSrc), EnablePathAutoComplete(Ui.edDst)

Ui.btnSrc.OnEvent("Click", (*) => (BrowseInto(Ui.edSrc, Loc("pickSource")), EnsureVolumeDefaults(Ui.edSrc.Value)))
Ui.btnDst.OnEvent("Click", (*) => BrowseInto(Ui.edDst, Loc("pickDest")))
Ui.btnSwap.OnEvent("Click", SwapPaths)
Ui.btnScan.OnEvent("Click", DoScan)
Ui.btnLoad.OnEvent("Click", DoLoad)
Ui.btnExport.OnEvent("Click", DoExport)
Ui.btnCompare.OnEvent("Click", DoCompare)
Ui.btnCancel.OnEvent("Click", (*) => App.cancel := true)
Ui.btnAll.OnEvent("Click", (*) => Ui.lv.Modify(0, "Check"))
Ui.btnNone.OnEvent("Click", (*) => Ui.lv.Modify(0, "-Check"))
Ui.btnDates.OnEvent("Click", MarkDates)
Ui.btnApply.OnEvent("Click", DoApply)
Ui.btnExportRes.OnEvent("Click", DoExportResults)
Ui.lv.OnEvent("ContextMenu", ResultContextMenu)
Ui.lv.OnEvent("ColClick", OnGridColumnClick)
Ui.ddlUnits.OnEvent("Change", (*) => SetDisplayFormat())
Ui.ddlNumbers.OnEvent("Change", (*) => SetDisplayFormat())
Ui.btnExclFiles.OnEvent("Click", ExclAddFiles)
Ui.btnExclDir.OnEvent("Click", ExclAddDir)
Ui.btnExclTree.OnEvent("Click", ReviewTree)
Ui.btnExclHelp.OnEvent("Click", ExclHelp)
Ui.btnAdmin.OnEvent("Click", RelaunchAdmin)
Ui.ddlLang.OnEvent("Change", (*) => SetLanguage(Ui.ddlLang.Value = 2 ? "pt" : "en"))
Ui.edSrc.OnEvent("LoseFocus", (*) => EnsureVolumeDefaults(Ui.edSrc.Value))
MainWin.OnEvent("Size", OnSize)
MainWin.OnEvent("DropFiles", OnDrop)
MainWin.OnEvent("Close", (*) => ExitApp())

ApplyLanguage()
SetStatus(Loc(A_IsAdmin ? (App.privileges ? "sbAdminPriv" : "sbAdminNoPriv") : "sbNotAdmin"))
MainWin.Show("w1150 h800")

ParseCommandLine()

; ----------------------------------------------------------------------------- language
; Returns the UI text for a key in the current language, filling its {} placeholders.
;   key    - STRINGS key, e.g. "btnScan" (unknown keys are returned as-is).
;   params - values for the placeholders; integers (counts, totals) get the thousands separator
;            of the selected number format, everything else is inserted as-is.
Loc(key, params*) {
    texts := STRINGS.Has(key) ? STRINGS[key] : [key, key]
    template := texts[App.lang = "pt" ? 2 : 1]
    if !params.Length
        return template
    displayParams := []
    for param in params
        displayParams.Push(param is Integer ? FormatNumber(param) : param)
    return Format(template, displayParams*)
}

; Creates a drop-down list whose items are translatable; the first item starts selected.
;   options  - AHK GUI options for the control (position/size), e.g. "x+5 y190 w190".
;   itemKeys - array of STRINGS keys, one per item, in display order.
AddLocalizedList(options, itemKeys) {
    itemTexts := []
    for itemKey in itemKeys
        itemTexts.Push(Loc(itemKey))
    dropDown := MainWin.AddDropDownList(options " Choose1", itemTexts)
    App.localizedLists.Push([dropDown, itemKeys])
    return dropDown
}

; Reads the size-unit (binary/SI) and number-format (EU/US) selectors, stores them in App
; and redraws every number in the window with the new format.
SetDisplayFormat() {
    App.unitStyle := Ui.ddlUnits.Value = 2 ? "si" : "binary"
    App.numberStyle := Ui.ddlNumbers.Value = 2 ? "us" : "eu"
    ApplyLanguage()
    SetStatus(Loc("sbFormat", FormatNumber(1234567.89, 2), FormatBytes(1536000000)))
}

; Creates a main-window control with a translatable text and registers it for language switches.
; The control is created with the longer of the two translations, so its automatic size fits both.
;   controlType - AHK control type: "Text", "Button", "Checkbox"...
;   options     - AHK GUI options (position/size/state), e.g. "x10 y14 w115".
;   key         - STRINGS key of the control's text.
AddLocalized(controlType, options, key) {
    longest := StrLen(STRINGS[key][1]) >= StrLen(STRINGS[key][2]) ? STRINGS[key][1] : STRINGS[key][2]
    control := MainWin.Add(controlType, options, longest)
    control.Text := Loc(key)
    App.localized.Push([control, key])
    return control
}

; Renders a stored note in the current language.
;   note - array [key, param1, param2, ...]; params that are STRINGS keys are translated too,
;          which lets the grid be re-translated after a language switch.
NoteText(note) {
    params := []
    for index, param in note
        if (index > 1)
            params.Push(param is String && STRINGS.Has(param) ? Loc(param) : param)
    return Loc(note[1], params*)
}

; Switches the UI language and re-applies every text.
;   lang - "en" or "pt".
SetLanguage(lang) {
    App.lang := lang
    ApplyLanguage()
    SetStatus(Loc("sbLanguage"))
}

; Re-applies all texts (controls, drop-down items, grid headers, title, listing summary) and
; re-renders the rows already in the grid, using the current language and number format.
ApplyLanguage() {
    for pair in App.localized
        pair[1].Text := Loc(pair[2])
    for pair in App.localizedLists {   ; rebuilds the items keeping the selection
        dropDown := pair[1], selectedIndex := dropDown.Value
        itemTexts := []
        for itemKey in pair[2]
            itemTexts.Push(Loc(itemKey))
        dropDown.Delete(), dropDown.Add(itemTexts), dropDown.Value := selectedIndex
    }
    for columnNumber, columnKey in COLUMN_KEYS
        Ui.lv.ModifyCol(columnNumber, , Loc(columnKey))
    MainWin.Title := Loc("appTitle") (A_IsAdmin ? Loc("adminTitle") : "")
    if App.list.Length
        UpdateListingInfo()
    else
        Ui.edList.Value := Loc("listingNone")
    if (App.results.Length && App.opts) {   ; re-translates statuses/notes already shown
        Ui.lv.Opt("-Redraw")
        Loop Ui.lv.GetCount() {
            result := App.results[Integer(Ui.lv.GetText(A_Index, COLUMN_INDEX))]
            Evaluate(result, App.opts)
            Ui.lv.Modify(A_Index, "", RowFields(result)*)
        }
        Ui.lv.Opt("+Redraw")
    }
}

; ----------------------------------------------------------------------------- layout / GUI events
; Main window "Size" event: repositions/resizes the controls to the new client size.
;   guiObj - the window; minMax - -1 when minimized (nothing to do); width/height - client size in px.
OnSize(guiObj, minMax, width, height) {
    if (minMax = -1)
        return
    editWidth := width - 360
    buttonX := 130 + editWidth + 5
    for editControl in [Ui.edSrc, Ui.edList, Ui.edDst]
        editControl.Move(, , editWidth)
    Ui.btnSrc.Move(buttonX), Ui.btnScan.Move(buttonX + 35)
    Ui.btnLoad.Move(buttonX), Ui.btnExport.Move(buttonX + 110)
    Ui.btnDst.Move(buttonX), Ui.btnCompare.Move(buttonX + 35)
    Ui.lblLang.Move(width - 230), Ui.ddlLang.Move(width - 110)
    Ui.btnAdmin.Move(width - 240)
    Ui.edExcl.Move(, , width - 180)
    for button in [Ui.btnExclFiles, Ui.btnExclDir, Ui.btnExclTree, Ui.btnExclHelp]
        button.Move(width - 160)
    buttonY := height - 23 - 36
    Ui.lv.Move(, , width - 20, buttonY - GRID_TOP - 6)
    for button in [Ui.btnAll, Ui.btnNone, Ui.btnDates, Ui.btnApply]
        button.Move(, buttonY)
    Ui.btnExportRes.Move(width - 160, buttonY)
}

; Main window "DropFiles" event. Two folders: 1st = source, 2nd = destination (the "↑↓" button
; swaps them); one folder: destination if dropped on its field, otherwise source; a file: loaded as
; a listing.
;   guiObj - the window; droppedOn - control under the mouse ("" if none);
;   fileList - array of full paths; posX/posY - drop position (unused).
OnDrop(guiObj, droppedOn, fileList, posX, posY) {
    droppedFolders := [], droppedFiles := []
    for droppedPath in fileList {
        if InStr(FileExist(droppedPath), "D")
            droppedFolders.Push(droppedPath)
        else
            droppedFiles.Push(droppedPath)
    }
    targetHwnd := IsObject(droppedOn) ? droppedOn.Hwnd : 0
    if (droppedFolders.Length >= 2)   ; two folders: 1st = source, 2nd = destination (the ↑↓ button swaps them)
        SetPaths(droppedFolders[1], droppedFolders[2])
    else if (droppedFolders.Length = 1 && targetHwnd = Ui.edDst.Hwnd)
        Ui.edDst.Value := droppedFolders[1]
    else if (droppedFolders.Length = 1)
        SetPaths(droppedFolders[1], "")
    if (droppedFiles.Length)
        LoadListingFile(droppedFiles[1])
}

; Enables the Windows folder autocomplete (same as the Run dialog) on a path field.
;   editControl - single-line Edit control. Returns true on success.
EnablePathAutoComplete(editControl) {
    static comReady := DllCall("ole32\CoInitialize", "Ptr", 0)   ; requires COM on the UI thread
    return DllCall("shlwapi\SHAutoComplete", "Ptr", editControl.Hwnd, "UInt", 0x20 | 0x10000000, "Int") = 0
}

; Fills the source and/or destination fields; an empty value leaves that field unchanged.
;   srcPath/dstPath - folder paths as typed by the user (any form accepted by NormalizeRoot).
SetPaths(srcPath, dstPath) {
    if (srcPath != "")
        Ui.edSrc.Value := srcPath, EnsureVolumeDefaults(srcPath)
    if (dstPath != "")
        Ui.edDst.Value := dstPath
}

; "↑↓" button: swaps the source and destination fields (useful when drag and drop or the
; command line delivered them in the opposite order).
SwapPaths(*) {
    previousSrc := Ui.edSrc.Value
    Ui.edSrc.Value := Ui.edDst.Value
    Ui.edDst.Value := previousSrc
    EnsureVolumeDefaults(Ui.edSrc.Value)
}

; Reads the command line (A_Args): "/src <folder>", "/dst <folder>", "/restore <state.ini>";
; without switches the 1st folder is the source, the 2nd the destination and a file is loaded as a
; listing. This is also what happens when folders are dropped onto the script icon in Explorer.
ParseCommandLine() {
    stateFile := "", srcPath := "", dstPath := "", positionalFolders := [], listingFile := ""
    argumentIndex := 1
    while (argumentIndex <= A_Args.Length) {
        argument := A_Args[argumentIndex]
        hasValue := argumentIndex < A_Args.Length
        if (argument = "/restore" && hasValue)
            stateFile := A_Args[++argumentIndex]
        else if (argument = "/src" && hasValue)
            srcPath := CleanArgumentPath(A_Args[++argumentIndex])
        else if (argument = "/dst" && hasValue)
            dstPath := CleanArgumentPath(A_Args[++argumentIndex])
        else if InStr(FileExist(CleanArgumentPath(argument)), "D")
            positionalFolders.Push(CleanArgumentPath(argument))
        else if FileExist(argument)
            listingFile := argument
        argumentIndex++
    }
    if (stateFile != "")
        RestoreState(stateFile)
    if (listingFile != "")
        LoadListingFile(listingFile)
    if (srcPath = "" && positionalFolders.Length >= 1)
        srcPath := positionalFolders[1]
    if (dstPath = "" && positionalFolders.Length >= 2)
        dstPath := positionalFolders[2]
    SetPaths(srcPath, dstPath)
}

; Cleans a path received on the command line and returns it.
; Undoes the "\." added by QuoteArgument ("C:\." -> "C:\") and fixes drive roots received as D:"
; (a trailing backslash that escaped the closing quote).
;   path - one command-line argument.
CleanArgumentPath(path) {
    if (SubStr(path, -2) = "\.")
        return SubStr(path, 1, -1)
    if (SubStr(path, -1) = '"') {
        path := RTrim(path, '"')
        return SubStr(path, -1) = "\" ? path : path "\"
    }
    return path
}

; Opens the folder picker and writes the chosen folder into a field.
;   editControl - Edit control that receives the path (its current text is the starting folder).
;   prompt      - text shown in the picker.
BrowseInto(editControl, prompt) {
    startPath := Trim(editControl.Value)
    chosen := DirSelect(startPath != "" ? "*" startPath : "", 3, prompt)
    if (chosen != "")
        editControl.Value := chosen
}

; Shows a message in the status bar.
SetStatus(message) => Ui.statusBar.SetText(" " message)

; Enables/disables every input control around long operations (only Cancel stays active).
;   busy - true while scanning/comparing/applying, false afterwards.
SetBusy(busy) {
    App.busy := busy
    for control in [Ui.edSrc, Ui.edDst, Ui.btnSrc, Ui.btnSwap, Ui.btnScan, Ui.btnLoad, Ui.btnExport, Ui.btnDst, Ui.btnCompare, Ui.btnAll, Ui.btnNone
                  , Ui.btnDates, Ui.btnApply, Ui.btnExportRes, Ui.chkFollowDir, Ui.chkFollowFile, Ui.chkDirs
                  , Ui.chkExtras, Ui.chkMissing, Ui.chkMod, Ui.chkCre, Ui.edTol, Ui.edExcl, Ui.btnExclFiles, Ui.btnExclDir
                  , Ui.btnExclTree, Ui.btnExclHelp, Ui.chkOnline, Ui.chkContent, Ui.ddlHash, Ui.btnAdmin, Ui.ddlLang, Ui.ddlUnits, Ui.ddlNumbers]
        control.Enabled := !busy
    Ui.btnCancel.Enabled := busy
}

; Shows progress in the status bar, at most every 150 ms so it does not slow the work down.
;   label - operation name (already translated); count - items processed so far;
;   relPath - relative path of the current item (shortened from the left when long).
ShowProgress(label, count, relPath) {
    if (A_TickCount - App.lastTick < 150)
        return
    App.lastTick := A_TickCount
    SetStatus(Loc("progressItems", label, count, StrLen(relPath) > 140 ? "…" SubStr(relPath, -139) : relPath))
}

; Empties the grid and the result list.
ClearResults() {
    App.results := []
    Ui.lv.Delete()
}

; ----------------------------------------------------------------------------- 1. scan source
; "1. Scan source" button: scans the source folder with the current exclusions and options, keeps
; the listing in memory (App.list/App.meta) and writes the temporary listing to %TEMP%.
DoScan(*) {
    srcRoot := NormalizeRoot(Ui.edSrc.Value, &errorText)
    if (srcRoot = "") {
        MsgBox(errorText, Loc("appTitle"), "Icon!")
        return
    }
    EnsureVolumeDefaults(srcRoot)
    followDir := Ui.chkFollowDir.Value, followFile := Ui.chkFollowFile.Value, includeOnline := Ui.chkOnline.Value
    errors := []
    App.cancel := false
    SetBusy(true)
    startTick := A_TickCount
    try {
        exclusionList := ExclusionLines()
        scanned := ScanTree(srcRoot, followDir, followFile, errors, Loc("scanning"), ParseRules(exclusionList), includeOnline)
    } catch as caught {
        MsgBox(Loc("errScan", caught.Message, caught.What, String(caught.Line), caught.Extra != "" ? "`n" caught.Extra : ""), Loc("appTitle"), "Iconx")
        return
    } finally {
        SetBusy(false)
    }
    if (App.cancel) {
        SetStatus(Loc("scanCanceled"))
        return
    }
    App.list := scanned
    App.meta := Map("TimestampSync", 1, "root", srcRoot, "date", FormatTime(, "yyyy-MM-dd HH:mm:ss")
        , "computer", A_ComputerName, "followDirLinks", followDir, "followFileLinks", followFile
        , "exclude", JoinArray(exclusionList, "|"), "includeOnline", includeOnline)
    ClearResults()
    UpdateListingInfo()
    tempMessage := ""
    try SaveListing(TEMP_LIST, App.list, App.meta)
    catch as caught
        tempMessage := Loc("tempFailed", caught.Message)
    else
        tempMessage := Loc("tempSaved", TEMP_LIST)
    SetStatus(Loc("scanDone", scanned.Length, FormatNumber((A_TickCount - startTick) / 1000, 1), App.scanExcluded
        , App.scanOnlineExcluded ? Loc("scanOnlineSkipped", App.scanOnlineExcluded) : "") tempMessage)
    ShowErrors(errors, Loc("errsSource"))
}

; Shows up to 20 read errors collected during a scan in a message box.
;   errors - array of strings ("relative path — system message"); title - first line of the box.
ShowErrors(errors, title) {
    if !errors.Length
        return
    message := ""
    for errorLine in errors {
        if (A_Index > 20) {
            message .= "`n" Loc("andMore", errors.Length - 20)
            break
        }
        message .= "`n• " errorLine
    }
    MsgBox(title " (" errors.Length "):" message, Loc("appTitle"), "Icon!")
}

; Refreshes the listing summary field (counts per type, items excluded by the current rules,
; source root and scan date).
UpdateListingInfo() {
    kindCounts := Map()
    for entry in App.list
        kindCounts[entry.kind] := kindCounts.Get(entry.kind, 0) + 1
    FilterList(App.list, ParseRules(ExclusionLines()), Ui.chkOnline.Value)
    Ui.edList.Value := Loc("listingInfo", App.list.Length, kindCounts.Get("F", 0), kindCounts.Get("D", 0)
        , kindCounts.Get("LF", 0), kindCounts.Get("LD", 0) + kindCounts.Get("J", 0)
        , App.lastExcluded ? Loc("listingExcl", App.lastExcluded) : ""
        , App.meta.Get("root", "?"), App.meta.Get("date", "?"))
}

; Scans a root folder recursively and returns the array of entries (see EntryFromFindData).
;   root          - normalized root folder (NormalizeRoot output, no \\?\ prefix).
;   followDir     - true to descend into folder symlinks/junctions (with cycle detection).
;   followFile    - true to store the target size for file symlinks.
;   errors        - array that receives read errors (strings).
;   label         - progress label shown in the status bar.
;   rules         - parsed exclusion rules (ParseRules output).
;   includeOnline - false to skip online-only (cloud placeholder) files.
ScanTree(root, followDir, followFile, errors, label, rules, includeOnline := true) {
    collected := []
    ancestors := Map()
    App.scanRules := rules, App.scanExcluded := 0, App.scanOnline := includeOnline, App.scanOnlineExcluded := 0
    if (followDir) {
        rootId := GetObjectId(ApiPath(root))
        if (rootId != "")
            ancestors[rootId] := true
    }
    App.lastTick := 0
    ScanDir(LongPath(root), "", collected, ancestors, followDir, followFile, errors, label)
    return collected
}

; Lists one folder (FindFirstFileExW on the \\?\ path), applies the exclusions and the online-only
; filter, appends the entries and recurses into subfolders (and folder links when followDir is on,
; skipping cycles).
;   dirLong   - folder path in long form (LongPath output); relDir - its path relative to the root ("" = root).
;   collected - array that receives the entries; ancestors - Map of object ids of the folders being
;               scanned (cycle detection); other parameters as in ScanTree.
ScanDir(dirLong, relDir, collected, ancestors, followDir, followFile, errors, label) {
    findData := Buffer(592, 0)  ; WIN32_FIND_DATAW
    findHandle := DllCall("FindFirstFileExW", "Str", dirLong "\*", "Int", 1, "Ptr", findData, "Int", 0, "Ptr", 0, "UInt", 2, "Ptr")
    if (findHandle = -1) {
        lastError := A_LastError
        if (lastError != 2 && lastError != 18)
            errors.Push((relDir = "" ? Loc("rootLabel") : relDir) " — " OSError(lastError).Message)
        return
    }
    subdirs := []
    try {
        loop {
            if (App.cancel)
                break
            name := StrGet(findData.Ptr + 44, 260, "UTF-16")
            if (name != "." && name != "..") {
                relPath := relDir = "" ? name : relDir "\" name
                attributes := NumGet(findData, 0, "UInt")
                if (App.scanRules.Length && IsExcluded(relPath, name, attributes & 0x10, App.scanRules)) {
                    App.scanExcluded++   ; excluded: not listed and (if a folder) not entered
                } else if (!App.scanOnline && !(attributes & 0x10) && IsOnlineOnly(attributes)) {
                    App.scanOnlineExcluded++
                } else {
                    fullLong := dirLong "\" name
                    entry := EntryFromFindData(findData, relPath, fullLong, followFile)
                    collected.Push(entry)
                    if (entry.kind = "D" || (followDir && IsDirType(entry.kind)))
                        subdirs.Push([entry, fullLong])
                    ShowProgress(label, collected.Length, relPath)
                }
            }
        } until !DllCall("FindNextFileW", "Ptr", findHandle, "Ptr", findData)
    } finally {
        DllCall("FindClose", "Ptr", findHandle)
    }
    for pending in subdirs {
        if (App.cancel)
            return
        entry := pending[1], fullLong := pending[2], objectId := ""
        if (followDir) {
            objectId := GetObjectId(fullLong)   ; follows the link: identifies the real target
            if (objectId = "") {
                if (entry.kind != "D") {
                    entry.note := ["noteLinkNotFollowed"]
                    errors.Push(Loc("errLinkTarget", entry.rel))
                    continue
                }
            } else if (ancestors.Has(objectId)) {
                entry.note := ["noteCycle"]
                continue
            } else
                ancestors[objectId] := true
        }
        ScanDir(fullLong, entry.rel, collected, ancestors, followDir, followFile, errors, label)
        if (objectId != "")
            ancestors.Delete(objectId)
    }
}

; Converts a WIN32_FIND_DATAW buffer into a listing entry and returns it:
; {kind: "F"/"D"/"LF"/"LD"/"J", rel, size, ctime, mtime (FILETIME integers), attr, tag, note}.
;   findData   - Buffer(592) filled by FindFirstFileExW/FindNextFileW.
;   relPath    - path relative to the root; fullLong - full long path (used to read the target size).
;   followFile - true to replace a file symlink's size by its target's size.
EntryFromFindData(findData, relPath, fullLong, followFile) {
    attributes := NumGet(findData, 0, "UInt")
    reparseTag := (attributes & 0x400) ? NumGet(findData, 36, "UInt") : 0
    isDir := !!(attributes & 0x10)
    ; MOUNT_POINT (junction), SYMLINK, LX_SYMLINK (WSL)
    isLink := (reparseTag = 0xA0000003 || reparseTag = 0xA000000C || reparseTag = 0xA000001D)
    kind := isDir ? (reparseTag = 0xA0000003 ? "J" : isLink ? "LD" : "D") : (isLink ? "LF" : "F")
    size := isDir ? 0 : (NumGet(findData, 28, "UInt") << 32) | NumGet(findData, 32, "UInt")
    entry := {kind: kind, rel: relPath, size: size, ctime: NumGet(findData, 4, "Int64"), mtime: NumGet(findData, 20, "Int64")
        , attr: attributes, tag: reparseTag, note: ""}
    if (kind = "LF" && followFile) {
        targetBytes := TargetSize(fullLong)
        if (targetBytes < 0)
            entry.size := -1, entry.note := ["noteSymlinkTarget"]
        else
            entry.size := targetBytes
    }
    return entry
}

; ----------------------------------------------------------------------------- listing: save / load
; Writes a listing to a UTF-8 TSV file: "#key<TAB>value" metadata lines, a "#cols" line and one
; line per entry (kind, rel, size, ctime, mtime, attr, tag).
;   path - output file; entries - array of entries; meta - Map of metadata (root, date, options...).
SaveListing(path, entries, meta) {
    outFile := FileOpen(path, "w`n", "UTF-8")
    for metaKey, metaValue in meta
        outFile.WriteLine("#" metaKey "`t" metaValue)
    outFile.WriteLine("#cols`ttype`trel`tsize`tctime`tmtime`tattr`ttag")
    for entry in entries
        outFile.WriteLine(entry.kind "`t" entry.rel "`t" entry.size "`t" entry.ctime "`t" entry.mtime "`t" entry.attr "`t" entry.tag)
    outFile.Close()
}

; "Export..." button: saves the current listing (already filtered by the current exclusions and
; online-only option) to a file chosen by the user.
DoExport(*) {
    if !App.list.Length {
        MsgBox(Loc("noListing"), Loc("appTitle"), "Icon!")
        return
    }
    targetFile := FileSelect("S16", Loc("listingFileName") FormatTime(, "yyyyMMdd_HHmmss") ".tsv", Loc("exportListingTitle"), Loc("listingFilter"))
    if (targetFile = "")
        return
    if !RegExMatch(targetFile, "\.\w+$")
        targetFile .= ".tsv"
    ; exports with the current exclusion rules applied (including rules added after the scan)
    exclusionList := ExclusionLines()
    filtered := FilterList(App.list, ParseRules(exclusionList), Ui.chkOnline.Value)
    meta := App.meta.Clone()
    meta["exclude"] := JoinArray(exclusionList, "|")
    meta["includeOnline"] := Ui.chkOnline.Value
    try {
        SaveListing(targetFile, filtered, meta)
        SetStatus(Loc("listingExported", targetFile, filtered.Length, App.lastExcluded ? Loc("excludedByRules", App.lastExcluded) : ""))
    } catch as caught
        MsgBox(Loc("errExport", caught.Message), Loc("appTitle"), "Iconx")
}

; "Load..." button: picks a listing file and loads it.
DoLoad(*) {
    chosenFile := FileSelect(1, , Loc("loadListingTitle"), Loc("listingFilterOpen"))
    if (chosenFile != "")
        LoadListingFile(chosenFile)
}

; Reads a listing file, validates its format and restores the listing, the options it was made
; with and its exclusion rules.
;   path - listing file (TSV written by SaveListing).
LoadListingFile(path) {
    try
        content := FileRead(path, "UTF-8")
    catch as caught {
        MsgBox(Loc("errRead", caught.Message), Loc("appTitle"), "Iconx")
        return
    }
    entries := [], meta := Map(), invalidCount := 0
    Loop Parse content, "`n", "`r" {
        line := A_LoopField
        if (line = "")
            continue
        if (SubStr(line, 1, 1) = "#") {
            keyValue := StrSplit(line, "`t", , 2)
            meta[SubStr(keyValue[1], 2)] := keyValue.Length > 1 ? keyValue[2] : ""
            continue
        }
        fields := StrSplit(line, "`t")
        try {
            if (fields.Length < 7 || !RegExMatch(fields[1], "^(F|D|LF|LD|J)$"))
                throw Error()
            entries.Push({kind: fields[1], rel: fields[2], size: Integer(fields[3]), ctime: Integer(fields[4]), mtime: Integer(fields[5])
                , attr: Integer(fields[6]), tag: Integer(fields[7]), note: ""})
        } catch
            invalidCount++
    }
    if !meta.Has("TimestampSync") {
        MsgBox(Loc("notListing"), Loc("appTitle"), "Icon!")
        return
    }
    App.list := entries, App.meta := meta
    Ui.chkFollowDir.Value := Integer(meta.Get("followDirLinks", 0))
    Ui.chkFollowFile.Value := Integer(meta.Get("followFileLinks", 0))
    Ui.chkOnline.Value := Integer(meta.Get("includeOnline", 1))   ; older listings included everything
    for exclusionLine in StrSplit(meta.Get("exclude", ""), "|")   ; brings back the rules used for the listing
        if (Trim(exclusionLine) != "")
            AddExclusionLine(exclusionLine)
    ClearResults()
    UpdateListingInfo()
    SetStatus(Loc("listingLoaded", path, entries.Length, invalidCount ? Loc("invalidLines", invalidCount) : ""))
}

; ----------------------------------------------------------------------------- exclusions
; Returns the rules typed in the exclusion box (non-empty lines, comments removed).
; Rule syntax (case-insensitive): a trailing \ or / makes a FOLDER rule, otherwise a FILE rule; no \ in
; the middle matches the NAME at any level (*.tmp, node_modules\); with \ it is a path relative to the
; root (\backup\, docs\*.bak); * = anything but \, ? = one character, ** = anything including \;
; lines starting with # or ; are comments.
ExclusionLines() {
    lines := []
    Loop Parse Ui.edExcl.Value, "`n", "`r" {
        line := Trim(A_LoopField)
        if (line != "" && !RegExMatch(line, "^[#;]"))
            lines.Push(line)
    }
    return lines
}

; Converts exclusion lines into rule objects {regex, dirOnly, anchored}.
;   lines - array of rule strings (ExclusionLines output or VOLUME_EXCLUDES).
ParseRules(lines) {
    rules := []
    for line in lines {
        pattern := StrReplace(line, "/", "\")
        dirOnly := SubStr(pattern, -1) = "\"
        pattern := RTrim(pattern, "\")
        anchored := InStr(pattern, "\") > 0
        pattern := LTrim(pattern, "\")
        if (pattern != "")
            rules.Push({regex: "i)^" PatternToRegex(pattern) "$", dirOnly: dirOnly, anchored: anchored})
    }
    return rules
}

; Converts a wildcard pattern (*, ?, **) into an equivalent regular expression (without anchors).
;   pattern - rule text without leading/trailing backslashes, e.g. "docs\*.bak".
PatternToRegex(pattern) {
    regex := "", position := 1, length := StrLen(pattern)
    while (position <= length) {
        character := SubStr(pattern, position, 1)
        if (character = "*") {
            if (SubStr(pattern, position + 1, 1) = "*") {
                if (SubStr(pattern, position + 2, 1) = "\")
                    regex .= "(?:.*\\)?", position += 3   ; **\ = zero or more folders
                else
                    regex .= ".*", position += 2
                continue
            }
            regex .= "[^\\]*"
        } else if (character = "?")
            regex .= "[^\\]"
        else if InStr("\.^$+()[]{}|", character)
            regex .= "\" character
        else
            regex .= character
        position++
    }
    return regex
}

; Tells whether an item matches any exclusion rule.
;   relPath - path relative to the root; name - last path component; isDir - true for folders;
;   rules   - ParseRules output.
IsExcluded(relPath, name, isDir, rules) {
    for rule in rules
        if (rule.dirOnly = !!isDir && RegExMatch(rule.anchored ? relPath : name, rule.regex))
            return true
    return false
}

; Applies the exclusion rules (and the online-only filter) to an existing listing and returns the
; kept entries; items inside excluded folders are dropped too (parents always precede their children
; in a listing). The number of dropped items is left in App.lastExcluded.
;   entries - listing entries; rules - ParseRules output; includeOnline - false to drop online-only files.
FilterList(entries, rules, includeOnline := true) {
    App.lastExcluded := 0
    if (!rules.Length && includeOnline)
        return entries
    kept := [], excludedDirs := Map()
    excludedDirs.CaseSense := false
    for entry in entries {
        slashPos := InStr(entry.rel, "\", , -1)
        isDir := IsDirType(entry.kind)
        if ((slashPos && excludedDirs.Has(SubStr(entry.rel, 1, slashPos - 1)))
            || (!includeOnline && !isDir && IsOnlineOnly(entry.attr))
            || IsExcluded(entry.rel, slashPos ? SubStr(entry.rel, slashPos + 1) : entry.rel, isDir, rules)) {
            if (isDir)
                excludedDirs[entry.rel] := true
            App.lastExcluded++
        } else
            kept.Push(entry)
    }
    return kept
}

; Appends a line to the exclusion box unless it is already there.
;   newLine - rule text, e.g. "\backup\".
AddExclusionLine(newLine) {
    for existing in ExclusionLines()
        if (existing = newLine)
            return
    current := RTrim(Ui.edExcl.Value, " `t`r`n")
    Ui.edExcl.Value := (current = "" ? "" : current "`r`n") newLine
}

; Validates the source folder for the exclusion pickers (picked items must be inside it).
; Returns the normalized root, or "" after showing why it is invalid.
ExclusionRoot() {
    root := NormalizeRoot(Ui.edSrc.Value, &errorText)
    if (root = "")
        MsgBox(Loc("needSourceForPick", errorText), Loc("appTitle"), "Icon!")
    return root
}

; Returns a path relative to a root, or "" when the path is outside it (or is the root itself).
;   root - normalized root (no trailing backslash); path - full path.
RelativeTo(root, path) {
    path := RTrim(path, "\")
    return SubStr(path, 1, StrLen(root) + 1) = root "\" ? SubStr(path, StrLen(root) + 2) : ""
}

; "+ Files..." button: picks files inside the source and adds them as root-anchored exclusions.
ExclAddFiles(*) {
    if ((root := ExclusionRoot()) = "")
        return
    chosenFiles := FileSelect("M3", root "\", Loc("pickExclFiles"))
    addedCount := 0, outsideCount := 0
    for chosenFile in chosenFiles {
        if ((relPath := RelativeTo(root, chosenFile)) != "")
            AddExclusionLine("\" relPath), addedCount++
        else
            outsideCount++
    }
    if (outsideCount)
        MsgBox(Loc("filesOutside", outsideCount), Loc("appTitle"), "Icon!")
    if (addedCount)
        SetStatus(Loc("filesAdded", addedCount))
}

; "+ Folder..." button: picks a folder inside the source and adds it as a root-anchored exclusion.
ExclAddDir(*) {
    if ((root := ExclusionRoot()) = "")
        return
    chosenDir := DirSelect("*" root, 0, Loc("pickExclDir"))
    if (chosenDir = "")
        return
    if ((relPath := RelativeTo(root, chosenDir)) = "") {
        MsgBox(Loc("dirMustBeInside"), Loc("appTitle"), "Icon!")
        return
    }
    AddExclusionLine("\" relPath "\")
    SetStatus(Loc("dirAdded", "\" relPath "\"))
}

; "Syntax..." button: shows the exclusion rule syntax.
ExclHelp(*) => MsgBox(Loc("helpText"), Loc("appTitle") Loc("helpTitle"), "Iconi")

; "Review as tree..." button: opens a window with the listing as a tree (folders load when
; expanded) with check boxes; unchecked items become root-anchored rules (\path or \folder\) in the
; exclusion box. The main window stays disabled while the tree is open.
ReviewTree(*) {
    if !App.list.Length {
        MsgBox(Loc("needListing"), Loc("appTitle"), "Icon!")
        return
    }
    visible := FilterList(App.list, ParseRules(ExclusionLines()), Ui.chkOnline.Value)
    childrenByParent := Map()
    childrenByParent.CaseSense := false
    for entry in visible {
        slashPos := InStr(entry.rel, "\", , -1)
        parentRel := slashPos ? SubStr(entry.rel, 1, slashPos - 1) : ""
        if !childrenByParent.Has(parentRel)
            childrenByParent[parentRel] := []
        childrenByParent[parentRel].Push(entry)
    }
    entryByItem := Map(), placeholderByItem := Map(), flags := {propagating: false}

    treeWin := Gui("+Owner" MainWin.Hwnd " +Resize +MinSize520x320", Loc("treeTitle"))
    treeWin.SetFont("s9", "Segoe UI")
    treeWin.AddText("x10 y10", Loc("treeHint"))
    treeView := treeWin.AddTreeView("x10 y32 w760 h480 Checked")
    btnCheckAll := treeWin.AddButton("x10 y520 w110 h26", Loc("treeCheckAll"))
    btnUncheckAll := treeWin.AddButton("x+5 yp w110 h26", Loc("treeUncheckAll"))
    btnApplyTree := treeWin.AddButton("x+30 yp w170 h26 Default", Loc("treeApply"))
    btnCancelTree := treeWin.AddButton("x+5 yp w100 h26", Loc("btnCancel"))

    ; Adds the children of a folder to the tree (folders first, then files); folders with children get a
    ; "…" placeholder so they can be expanded later.
    ;   parentItem - tree item id (0 = top level); parentRel - folder path relative to the root ("" = root);
    ;   checked    - initial check state of the new items (inherited from the parent).
    AddChildren(parentItem, parentRel, checked) {
        if !childrenByParent.Has(parentRel)
            return
        for pass in [1, 2] {   ; folders first, then files
            for entry in childrenByParent[parentRel] {
                isDir := IsDirType(entry.kind)
                if (pass = 1 ? !isDir : isDir)
                    continue
                itemId := treeView.Add(TreeLabel(entry), parentItem, checked ? "Check" : "")
                entryByItem[itemId] := entry
                if (isDir && childrenByParent.Has(entry.rel))
                    placeholderByItem[itemId] := treeView.Add("…", itemId, checked ? "Check" : "")
            }
        }
    }

    ; Checks or unchecks every loaded descendant of a tree item.
    ;   item - tree item id; checked - true/false.
    SetSubtree(item, checked) {
        child := treeView.GetChild(item)
        while (child) {
            treeView.Modify(child, checked ? "Check" : "-Check")
            SetSubtree(child, checked)
            child := treeView.GetNext(child)
        }
    }

    ; "Check all"/"Uncheck all" buttons: applies a check state to the whole tree.
    ;   checked - true/false.
    SetAllItems(checked) {
        flags.propagating := true
        item := treeView.GetNext()
        while (item) {
            treeView.Modify(item, checked ? "Check" : "-Check")
            SetSubtree(item, checked)
            item := treeView.GetNext(item)
        }
        flags.propagating := false
    }

    ; Tree "ItemExpand" event: loads a folder's children the first time it is expanded.
    ;   control - the tree; item - expanded item id; expanded - true when expanding.
    OnItemExpand(control, item, expanded) {
        if (!expanded || !placeholderByItem.Has(item))
            return
        treeView.Opt("-Redraw")
        treeView.Delete(placeholderByItem.Delete(item))
        AddChildren(item, entryByItem[item].rel, treeView.Get(item, "Checked"))
        treeView.Opt("+Redraw")
        treeView.Modify(item, "Expand")
    }

    ; Tree "ItemCheck" event: propagates the new state to the subtree; checking an item also re-checks
    ; its parent folders.
    ;   control - the tree; item - item id; checked - new state.
    OnItemCheck(control, item, checked) {
        if (flags.propagating)
            return
        flags.propagating := true
        SetSubtree(item, checked)
        if (checked) {   ; checking an item re-includes the folders above it
            parent := treeView.GetParent(item)
            while (parent) {
                treeView.Modify(parent, "Check")
                parent := treeView.GetParent(parent)
            }
        }
        flags.propagating := false
    }

    ; "Apply exclusions" button: turns every unchecked item into an exclusion rule, closes the tree and
    ; refreshes the listing summary.
    ApplyTreeExclusions(*) {
        newLines := []

        ; Walks sibling items starting at "item" and collects unchecked ones as rules (descends only into
        ; checked, already loaded folders).
        ;   item - first tree item id of the level to walk.
        CollectUnchecked(item) {
            while (item) {
                if (entry := entryByItem.Get(item, "")) {
                    if !treeView.Get(item, "Checked")
                        newLines.Push("\" entry.rel (IsDirType(entry.kind) ? "\" : ""))
                    else if (IsDirType(entry.kind) && !placeholderByItem.Has(item))
                        CollectUnchecked(treeView.GetChild(item))
                }
                item := treeView.GetNext(item)
            }
        }
        CollectUnchecked(treeView.GetNext())
        CloseTree()
        for newLine in newLines
            AddExclusionLine(newLine)
        UpdateListingInfo()
        ClearResults()
        SetStatus(Loc("treeApplied", newLines.Length))
    }

    ; Closes the tree window and re-enables the main window.
    CloseTree(*) {
        MainWin.Opt("-Disabled")
        treeWin.Destroy()
        try WinActivate("ahk_id " MainWin.Hwnd)
    }

    ; Tree window "Size" event: resizes the tree and moves the buttons.
    ;   guiObj - the window; minMax - -1 when minimized; width/height - client size in px.
    OnTreeSize(guiObj, minMax, width, height) {
        if (minMax = -1)
            return
        treeView.Move(, , width - 20, height - 80)
        for button in [btnCheckAll, btnUncheckAll, btnApplyTree, btnCancelTree]
            button.Move(, height - 38)
    }

    treeView.OnEvent("ItemExpand", OnItemExpand)
    treeView.OnEvent("ItemCheck", OnItemCheck)
    btnCheckAll.OnEvent("Click", (*) => SetAllItems(true))
    btnUncheckAll.OnEvent("Click", (*) => SetAllItems(false))
    btnApplyTree.OnEvent("Click", ApplyTreeExclusions)
    btnCancelTree.OnEvent("Click", CloseTree)
    treeWin.OnEvent("Close", CloseTree)
    treeWin.OnEvent("Escape", CloseTree)
    treeWin.OnEvent("Size", OnTreeSize)

    treeView.Opt("-Redraw")
    AddChildren(0, "", true)
    treeView.Opt("+Redraw")
    MainWin.Opt("+Disabled")
    treeWin.Show("w780 h560")
}

; Returns the text shown for an entry in the review tree (name, trailing \ for folders, link tag).
;   entry - listing entry.
TreeLabel(entry) {
    slashPos := InStr(entry.rel, "\", , -1)
    kind := entry.kind
    return (slashPos ? SubStr(entry.rel, slashPos + 1) : entry.rel) (IsDirType(kind) ? "\" : "")
        . (kind = "J" ? "    [junction]" : (kind = "LD" || kind = "LF") ? "    [symlink]" : "")
}

; ----------------------------------------------------------------------------- 2. compare
; Reads the UI options used by the comparison and the apply step and returns them as an object.
GetOptions() {
    toleranceMs := Ui.edTol.Value = "" ? 0 : Integer(Ui.edTol.Value)
    return {followDir: Ui.chkFollowDir.Value
        , followFile: Integer(App.meta.Get("followFileLinks", 0))  ; same rule the listing was made with
        , dirs: Ui.chkDirs.Value, extras: Ui.chkExtras.Value, missing: Ui.chkMissing.Value
        , compareModified: Ui.chkMod.Value, compareCreated: Ui.chkCre.Value, tolerance: toleranceMs * 10000
        , includeOnline: Ui.chkOnline.Value
        , content: Ui.chkContent.Value, algorithm: StrReplace(Ui.ddlHash.Text, "-")}   ; "SHA256" / "SHA512" (CNG algorithm ids)
}

; Creates a comparison result record and returns it.
;   srcEntry - listing entry ("" for destination-only items); dstEntry - entry read from the destination
;   ("" when missing); dstError - Win32 error code reading the destination (0 = none);
;   notes - array of notes, each [key, params...] (see NoteText).
NewResult(srcEntry, dstEntry, dstError, notes) => ({src: srcEntry, dst: dstEntry, dstErr: dstError, notes: notes
    , content: "", applyState: "", applyError: "", check: false})

; "2. Compare with destination" button: compares every listing entry with the destination, fills
; the grid live, checks content in a second phase (when enabled) and lists destination-only items
; (when enabled).
DoCompare(*) {
    if !App.list.Length {
        MsgBox(Loc("needListing"), Loc("appTitle"), "Icon!")
        return
    }
    dstRoot := NormalizeRoot(Ui.edDst.Value, &errorText)
    if (dstRoot = "") {
        MsgBox(errorText, Loc("appTitle"), "Icon!")
        return
    }
    srcRoot := App.meta.Get("root", "")
    if (dstRoot = srcRoot && MsgBox(Loc("sameAsSource"), Loc("appTitle"), "YesNo Icon?") != "Yes")
        return
    opts := GetOptions()
    App.dstRoot := dstRoot, App.opts := opts, App.cancel := false
    dstLong := LongPath(dstRoot)
    results := [], errors := [], checkedCount := 0
    ClearResults()
    App.results := results          ; the grid is filled live and can be used right away
    Ui.lv.Opt("+NoSort")            ; no re-sorting during the analysis (row indexes)
    startTick := A_TickCount, App.lastTick := 0
    rules := ParseRules(ExclusionLines())
    candidates := FilterList(App.list, rules, opts.includeOnline)   ; rules edited after the scan apply too
    excludedCount := App.lastExcluded
    srcReachable := srcRoot != "" && DllCall("GetFileAttributesW", "Str", ApiPath(srcRoot), "UInt") != 0xFFFFFFFF
    contentCount := 0, hiddenMissing := 0, pendingContent := []
    SetBusy(true)
    try {
        for srcEntry in candidates {
            if (App.cancel)
                break
            if (!opts.dirs && IsDirType(srcEntry.kind))
                continue
            checkedCount++
            query := QueryEntry(dstLong "\" srcEntry.rel, opts.followFile)
            result := NewResult(srcEntry, query.exists ? query : "", query.err, PathNotes(srcRoot, dstRoot, srcEntry.rel))
            if (srcEntry.note != "")
                result.notes.Push(["noteSrc", srcEntry.note[1]])
            if (!IsDirType(srcEntry.kind) && IsOnlineOnly(srcEntry.attr))
                result.notes.Push(["noteSrcOnline"])
            if (query.exists && query.note != "")
                result.notes.Push(["noteDst", query.note[1]])
            if (query.exists && !IsDirType(query.kind) && IsOnlineOnly(query.attr))
                result.notes.Push(["noteDstOnline"])
            Evaluate(result, opts)
            result.check := (result.cat = "dates")
            ; different dates on same-size files: content is checked in the 2nd phase
            if (opts.content && result.cat = "dates" && srcEntry.kind = "F" && result.dst.kind = "F")
                pendingContent.Push(result)
            if (result.cat = "missing" && !opts.missing)
                hiddenMissing++   ; counted, but not listed
            else if (result.cat != "ok")
                AddResult(results, result)
            ShowProgress(Loc("comparing", results.Length), checkedCount, srcEntry.rel)
        }
        ; 2nd phase: content check, with "file X of Y" progress
        totalBytes := 0
        for result in pendingContent
            totalBytes += result.src.size
        for position, result in pendingContent {
            if (App.cancel)
                break
            App.contentProgress := {position: position, total: pendingContent.Length, totalBytes: totalBytes}
            ContentProgress(result.src.rel, 0, true)
            if result.HasOwnProp("row")
                Ui.lv.Modify(result.row, "-Check", Loc("stChecking"))
            result.content := CheckContent(result.src, result.dst, srcRoot, srcReachable, dstLong, opts)
            contentCount++
            Evaluate(result, opts)   ; continua listado: "dates" ou "content"
            result.check := (result.cat = "dates")
            UpdateResultRow(result)
        }
        App.contentProgress := ""
        if (opts.extras && !App.cancel) {
            listedKeys := Map()
            listedKeys.CaseSense := false
            for srcEntry in App.list
                listedKeys[srcEntry.rel] := true
            dstRules := rules.Clone()
            if IsVolumeRoot(dstRoot)   ; volume root as destination: skip system folders
                for volumeRule in ParseRules(VOLUME_EXCLUDES)
                    dstRules.Push(volumeRule)
            for dstEntry in ScanTree(dstRoot, opts.followDir, opts.followFile, errors, Loc("scanningExtras"), dstRules, opts.includeOnline) {
                if (listedKeys.Has(dstEntry.rel) || (!opts.dirs && IsDirType(dstEntry.kind)))
                    continue
                result := NewResult("", dstEntry, 0, PathNotes("", dstRoot, dstEntry.rel))
                Evaluate(result, opts)
                AddResult(results, result)
            }
        }
    } finally {
        Ui.lv.Opt("-NoSort")
        SetBusy(false)
    }
    categoryCounts := Map()
    for result in results
        categoryCounts[result.cat] := categoryCounts.Get(result.cat, 0) + 1
    SetStatus(Loc("compareDone", App.cancel ? Loc("canceledTag") : "", results.Length, checkedCount, excludedCount
        , categoryCounts.Get("dates", 0), categoryCounts.Get("content", 0), categoryCounts.Get("size", 0), categoryCounts.Get("type", 0)
        , opts.missing ? categoryCounts.Get("missing", 0) : Loc("notListed", hiddenMissing)
        , categoryCounts.Get("extra", 0), categoryCounts.Get("error", 0)
        , contentCount ? Loc("contentChecked", contentCount, srcReachable ? "" : Loc("sourceUnreachableTag")) : ""
        , FormatNumber((A_TickCount - startTick) / 1000, 1)))
    ShowErrors(errors, Loc("errsDest"))
}

; Reads an item's own data from the destination (the last path component is not followed if it is a
; link) and returns an entry plus {exists, err}; err is a Win32 code (0 = none or simply missing).
;   pathLong - full long path (LongPath form); followFile - as in ScanTree.
QueryEntry(pathLong, followFile) {
    findData := Buffer(592, 0)
    findHandle := DllCall("FindFirstFileExW", "Str", pathLong, "Int", 1, "Ptr", findData, "Int", 0, "Ptr", 0, "UInt", 0, "Ptr")
    if (findHandle = -1) {
        lastError := A_LastError
        return {exists: false, err: (lastError = 2 || lastError = 3) ? 0 : lastError}
    }
    DllCall("FindClose", "Ptr", findHandle)
    entry := EntryFromFindData(findData, "", pathLong, followFile)
    entry.exists := true, entry.err := 0
    return entry
}

; Classifies a result (ok, dates, content, size, type, missing, extra, error) and builds its status
; and notes texts in the current language; it can run again later (after apply, on language/format
; change).
;   result - record from NewResult; opts - GetOptions output.
Evaluate(result, opts) {
    srcEntry := result.src, dstEntry := result.dst
    notes := []
    for note in result.notes
        notes.Push(NoteText(note))
    parts := []
    if !srcEntry {
        result.cat := "extra", parts.Push(Loc("stOnlyDest"))
    } else if (result.dstErr) {
        result.cat := "error", parts.Push(Loc("stDestError")), notes.Push(OSError(result.dstErr).Message)
    } else if !dstEntry {
        result.cat := "missing", parts.Push(Loc("stMissing"))
    } else {
        typeDiffers := CompareClass(srcEntry.kind) != CompareClass(dstEntry.kind)
        sizeDiffers := !typeDiffers && !IsDirType(srcEntry.kind) && srcEntry.size != dstEntry.size
        deltaModified := dstEntry.mtime - srcEntry.mtime, deltaCreated := dstEntry.ctime - srcEntry.ctime
        modifiedDiffers := opts.compareModified && Abs(deltaModified) > opts.tolerance
        createdDiffers := opts.compareCreated && Abs(deltaCreated) > opts.tolerance
        if (typeDiffers)
            parts.Push(Loc("stType"))
        if (sizeDiffers)   ; exact sizes: small differences can vanish in the multiples
            parts.Push(Loc("stSize")), notes.Push(Loc("noteSizeBytes", srcEntry.size, dstEntry.size))
        if (modifiedDiffers)
            parts.Push(Loc("stMod")), notes.Push(Loc("deltaMod", FormatDelta(deltaModified)))
        if (createdDiffers)
            parts.Push(Loc("stCre")), notes.Push(Loc("deltaCre", FormatDelta(deltaCreated)))
        result.cat := typeDiffers ? "type" : sizeDiffers ? "size" : (modifiedDiffers || createdDiffers) ? "dates" : "ok"
        if (result.content) {
            notes.Push(NoteText(result.content.note))
            if (result.content.differs && result.cat = "dates")   ; dates alone are not enough: the content differs
                result.cat := "content", parts.InsertAt(1, Loc("stContent"))
        }
        if !parts.Length
            parts.Push(Loc("stEqual"))
    }
    statusText := JoinArray(parts, ", ")
    switch result.applyState {
        case "ok":
            statusText := Loc("stApplied") (result.cat = "ok" ? "" : Loc("stStill", statusText))
        case "diff":
            statusText := Loc("stAppliedDiffers", statusText), notes.Push(Loc("noteFsResolution"))
        case "fail":
            statusText := Loc("stApplyFailed"), notes.Push(result.applyError)
    }
    result.status := statusText
    result.obs := JoinArray(notes, "; ")
}

; Returns notes about long paths (over 259 characters) in the source and in the destination.
;   srcRoot - source root ("" to skip); dstRoot - destination root; relPath - relative path.
PathNotes(srcRoot, dstRoot, relPath) {
    notes := []
    if (srcRoot != "" && (srcLength := StrLen(srcRoot) + 1 + StrLen(relPath)) > 259)
        notes.Push(["noteLongSrc", srcLength])
    if ((dstLength := StrLen(dstRoot) + 1 + StrLen(relPath)) > 259)
        notes.Push(["noteLongDst", dstLength])
    return notes
}

; Appends a result to the list and to the grid right away (live filling).
;   results - App.results array; result - record from NewResult (already evaluated).
AddResult(results, result) {
    results.Push(result)
    result.index := results.Length
    result.row := Ui.lv.Add(result.check ? "Check" : "", RowFields(result)*)
}

; Rewrites the grid row of a result that is already shown (used during the analysis).
;   result - record with a "row" property (set by AddResult).
UpdateResultRow(result) {
    if result.HasOwnProp("row")
        Ui.lv.Modify(result.row, result.check ? "Check" : "-Check", RowFields(result)*)
}

; Returns the column values of a grid row for a result: the 10 visible columns, then the hidden
; result index and the exact source/destination sizes in bytes (-1 = not applicable).
;   result - evaluated record.
RowFields(result) {
    srcEntry := result.src, dstEntry := result.dst
    relPath := srcEntry ? srcEntry.rel : dstEntry.rel
    if (srcEntry && dstEntry && CompareClass(srcEntry.kind) != CompareClass(dstEntry.kind))
        kindText := KindName(srcEntry.kind) " → " KindName(dstEntry.kind)
    else
        kindText := KindName(srcEntry ? srcEntry.kind : dstEntry.kind)
    return [result.status, relPath, kindText, SizeText(srcEntry), SizeText(dstEntry)
        , srcEntry ? FileTimeToText(srcEntry.mtime) : "", dstEntry ? FileTimeToText(dstEntry.mtime) : ""
        , srcEntry ? FileTimeToText(srcEntry.ctime) : "", dstEntry ? FileTimeToText(dstEntry.ctime) : ""
        , result.obs, result.index, SizeBytes(srcEntry), SizeBytes(dstEntry)]
}

; Grid "ColClick" event: the size columns (4 and 5) sort by the exact bytes kept in hidden columns,
; toggling ascending/descending; other columns use the grid's built-in sorting.
;   listView - the grid; columnNumber - clicked column (1-based).
OnGridColumnClick(listView, columnNumber) {
    static descendingByColumn := Map()
    if (App.busy || (columnNumber != 4 && columnNumber != 5))
        return
    descending := !descendingByColumn.Get(columnNumber, true)   ; primeiro clique: crescente
    descendingByColumn[columnNumber] := descending
    listView.ModifyCol(columnNumber = 4 ? SRC_BYTES_COLUMN : DST_BYTES_COLUMN, descending ? "SortDesc" : "Sort")
}

; "Check dates ≠ only" button: checks only the rows whose only difference is the dates.
MarkDates(*) {
    Ui.lv.Opt("-Redraw")
    Loop Ui.lv.GetCount()
        Ui.lv.Modify(A_Index, App.results[Integer(Ui.lv.GetText(A_Index, COLUMN_INDEX))].cat = "dates" ? "Check" : "-Check")
    Ui.lv.Opt("+Redraw")
}

; ----------------------------------------------------------------------------- content check
; Content check for one file: returns {differs, note} without reading anything when the source is
; unreachable or either side is online-only (avoids downloads); otherwise calls ContentCompare.
;   srcEntry/dstEntry - listing/destination entries; srcRoot - source root; srcReachable - true when
;   the source root exists; dstLong - destination root in long form; opts - GetOptions output.
CheckContent(srcEntry, dstEntry, srcRoot, srcReachable, dstLong, opts) {
    if !srcReachable
        return {differs: false, note: ["ctSrcUnreachable"]}
    if (IsOnlineOnly(srcEntry.attr) || IsOnlineOnly(dstEntry.attr))
        return {differs: false, note: ["ctOnline"]}
    return ContentCompare(LongPath(srcRoot) "\" srcEntry.rel, dstLong "\" srcEntry.rel, opts.algorithm, srcEntry.rel)
}

; Compares the content of two same-size files: first 512 bytes, last 512 bytes and, when equal and
; the file is over 1 KB, a full hash. Returns {differs, note} where note is [key, params...].
;   srcPath/dstPath - full long paths; algorithm - "SHA256" or "SHA512"; relPath - shown in progress.
ContentCompare(srcPath, dstPath, algorithm, relPath) {
    srcHandle := OpenForRead(srcPath)
    if (srcHandle = -1)
        return {differs: false, note: ["ctOpenSrc", OSError(A_LastError).Message]}
    dstHandle := OpenForRead(dstPath)
    if (dstHandle = -1) {
        lastError := A_LastError
        DllCall("CloseHandle", "Ptr", srcHandle)
        return {differs: false, note: ["ctOpenDst", OSError(lastError).Message]}
    }
    try {
        srcSize := 0, dstSize := 0
        DllCall("GetFileSizeEx", "Ptr", srcHandle, "Int64*", &srcSize), DllCall("GetFileSizeEx", "Ptr", dstHandle, "Int64*", &dstSize)
        if (srcSize != dstSize)
            return {differs: true, note: ["ctSizeNow"]}
        if (srcSize = 0)
            return {differs: false, note: ["ctEmpty"]}
        sampleSize := Min(512, srcSize)
        srcSample := Buffer(512), dstSample := Buffer(512)
        if (!ReadAt(srcHandle, 0, srcSample, sampleSize) || !ReadAt(dstHandle, 0, dstSample, sampleSize))
            return {differs: false, note: ["ctReadFail"]}
        if !MemoryEqual(srcSample, dstSample, sampleSize)
            return {differs: true, note: ["ctHead"]}
        if (srcSize > 512) {
            tailOffset := srcSize - sampleSize
            if (!ReadAt(srcHandle, tailOffset, srcSample, sampleSize) || !ReadAt(dstHandle, tailOffset, dstSample, sampleSize))
                return {differs: false, note: ["ctReadFail"]}
            if !MemoryEqual(srcSample, dstSample, sampleSize)
                return {differs: true, note: ["ctTail"]}
        }
        if (srcSize <= 1024)   ; start + end already covered the whole file
            return {differs: false, note: ["ctBytes"]}
        algorithmName := RegExReplace(algorithm, "^SHA", "SHA-")
        srcHash := HashHandle(srcHandle, algorithm, relPath Loc("hashSrcTag"), srcSize)
        dstHash := srcHash = "" ? "" : HashHandle(dstHandle, algorithm, relPath Loc("hashDstTag"), dstSize)
        if (srcHash = "" || dstHash = "")
            return {differs: false, note: [App.cancel ? "ctCanceled" : "ctHashFail"]}
        return srcHash = dstHash ? {differs: false, note: ["ctEqualHash", algorithmName]}
                                 : {differs: true, note: ["ctDiffHash", algorithmName]}
    } finally {
        DllCall("CloseHandle", "Ptr", srcHandle), DllCall("CloseHandle", "Ptr", dstHandle)
    }
}

; Shows content-check progress in the status bar (file X of Y, total size, hash % of the current file).
;   label - current file text; filePercent - hash progress 0-100 (0 = not hashing);
;   force - true to update even within the 150 ms throttle.
ContentProgress(label, filePercent, force := false) {
    if (!force && A_TickCount - App.lastTick < 150)
        return
    App.lastTick := A_TickCount
    progress := App.contentProgress
    header := progress ? Loc("progContent", progress.position, progress.total, FormatNumber((progress.position - 1) * 100 / progress.total), FormatBytes(progress.totalBytes))
                       : Loc("progContentShort")
    SetStatus(header " — " (StrLen(label) > 90 ? "…" SubStr(label, -89) : label) (filePercent ? Loc("progHash", FormatNumber(filePercent)) : ""))
}

; Formats a byte count in multiples: binary (KiB, MiB, GiB... base 1024) or SI (kB, MB, GB...
; base 1000) depending on the selector, with about 3 significant digits.
;   byteCount - integer number of bytes (>= 0).
FormatBytes(byteCount) {
    useSI := App.unitStyle = "si"
    base := useSI ? 1000 : 1024
    unitNames := useSI ? ["B", "kB", "MB", "GB", "TB", "PB", "EB"] : ["B", "KiB", "MiB", "GiB", "TiB", "PiB", "EiB"]
    if (byteCount < base)
        return FormatNumber(byteCount) " B"
    scaled := byteCount, unitIndex := 1
    while (scaled >= base && unitIndex < unitNames.Length)
        scaled /= base, unitIndex++
    decimals := scaled < 10 ? 2 : scaled < 100 ? 1 : 0   ; ~3 algarismos significativos
    return FormatNumber(scaled, decimals) " " unitNames[unitIndex]
}

; Formats a number with the given decimals and the selected separators
; (EU/global: 1.234.567,89 - US: 1,234,567.89).
;   value - number; decimals - digits after the decimal mark (default 0).
FormatNumber(value, decimals := 0) {
    plainText := Format("{:." decimals "f}", value)
    signText := ""
    if (SubStr(plainText, 1, 1) = "-")
        signText := "-", plainText := SubStr(plainText, 2)
    pointPosition := InStr(plainText, ".")
    integerDigits := pointPosition ? SubStr(plainText, 1, pointPosition - 1) : plainText
    fractionDigits := pointPosition ? SubStr(plainText, pointPosition + 1) : ""
    useUS := App.numberStyle = "us"
    integerDigits := RegExReplace(integerDigits, "\d(?=(\d{3})+$)", "$0" (useUS ? "," : "."))
    return signText integerDigits (fractionDigits != "" ? (useUS ? "." : ",") fractionDigits : "")
}

; Opens a file for sequential reading and returns the handle (-1 on failure); BACKUP_SEMANTICS lets
; an administrator read files without ACL access.
;   pathLong - full long path.
OpenForRead(pathLong) => DllCall("CreateFileW", "Str", pathLong, "UInt", 0x80000000, "UInt", 7, "Ptr", 0, "UInt", 3
    , "UInt", 0x0A000000, "Ptr", 0, "Ptr")

; Reads a block of bytes at a file position; returns true only if the whole block was read.
;   fileHandle - handle from OpenForRead; offset - byte position; target - Buffer that receives the
;   data; byteCount - number of bytes to read.
ReadAt(fileHandle, offset, target, byteCount) {
    bytesRead := 0
    if !DllCall("SetFilePointerEx", "Ptr", fileHandle, "Int64", offset, "Ptr", 0, "UInt", 0)
        return false
    return DllCall("ReadFile", "Ptr", fileHandle, "Ptr", target, "UInt", byteCount, "UInt*", &bytesRead, "Ptr", 0) && bytesRead = byteCount
}

; Compares two memory blocks byte by byte; returns true when equal.
;   first/second - Buffers (or pointers); byteCount - number of bytes to compare.
MemoryEqual(first, second, byteCount) => DllCall("ntdll\RtlCompareMemory", "Ptr", first, "Ptr", second, "UPtr", byteCount, "UPtr") = byteCount

; Hashes a whole file through CNG/BCrypt with progress and cancel support; returns the hex digest
; or "" on error/cancel.
;   fileHandle - handle from OpenForRead; algorithm - "SHA256" or "SHA512"; label - progress text;
;   totalBytes - file size (for the percentage).
HashHandle(fileHandle, algorithm, label, totalBytes) {
    static providers := Map(), chunk := Buffer(1024 * 1024)
    if !providers.Has(algorithm) {
        providerHandle := 0
        if DllCall("bcrypt\BCryptOpenAlgorithmProvider", "Ptr*", &providerHandle, "Str", algorithm, "Ptr", 0, "UInt", 0, "UInt")
            return ""
        providers[algorithm] := providerHandle
    }
    hashObject := 0
    if DllCall("bcrypt\BCryptCreateHash", "Ptr", providers[algorithm], "Ptr*", &hashObject, "Ptr", 0, "UInt", 0, "Ptr", 0, "UInt", 0, "UInt", 0, "UInt")
        return ""
    hexDigest := ""
    try {
        if !DllCall("SetFilePointerEx", "Ptr", fileHandle, "Int64", 0, "Ptr", 0, "UInt", 0)
            return ""
        bytesDone := 0
        loop {
            if (App.cancel)
                return ""
            bytesRead := 0
            if !DllCall("ReadFile", "Ptr", fileHandle, "Ptr", chunk, "UInt", chunk.Size, "UInt*", &bytesRead, "Ptr", 0)
                return ""
            if (bytesRead = 0)
                break
            if DllCall("bcrypt\BCryptHashData", "Ptr", hashObject, "Ptr", chunk, "UInt", bytesRead, "UInt", 0, "UInt")
                return ""
            bytesDone += bytesRead
            ContentProgress(label, totalBytes ? bytesDone * 100 / totalBytes : 100)
        }
        digestLength := algorithm = "SHA512" ? 64 : 32
        digest := Buffer(digestLength)
        if DllCall("bcrypt\BCryptFinishHash", "Ptr", hashObject, "Ptr", digest, "UInt", digestLength, "UInt", 0, "UInt")
            return ""
        loop digestLength
            hexDigest .= Format("{:02x}", NumGet(digest, A_Index - 1, "UChar"))
    } finally {
        DllCall("bcrypt\BCryptDestroyHash", "Ptr", hashObject)
    }
    return hexDigest
}

; ----------------------------------------------------------------------------- volume / cloud / administrator
; Tells whether file attributes mark an online-only file (OneDrive/Dropbox/Google Drive placeholder).
;   attributes - Win32 file attribute bits.
IsOnlineOnly(attributes) => !!(attributes & ONLINE_MASK)

; Tells whether a path is the root of a volume (C:\, D:\ or a volume mounted in a folder).
;   root - folder path (with or without a trailing backslash).
IsVolumeRoot(root) {
    root := Trim(root)
    if (root = "")
        return false
    volumePath := Buffer(2 * 32768, 0)
    probe := RegExMatch(root, "^[A-Za-z]:\\?$") ? SubStr(root, 1, 2) "\" : RTrim(root, "\") "\"
    if !DllCall("GetVolumePathNameW", "Str", probe, "Ptr", volumePath, "UInt", 32768)
        return false
    return RTrim(StrGet(volumePath), "\") = RTrim(probe, "\")
}

; When the source is a volume root, adds the default exclusions (System Volume Information,
; $RECYCLE.BIN) to the exclusion box if they are missing.
;   root - source folder path as typed.
EnsureVolumeDefaults(root) {
    if !IsVolumeRoot(root)
        return
    addedCount := 0
    for defaultLine in VOLUME_EXCLUDES {
        alreadyThere := false
        for existing in ExclusionLines()
            if (existing = defaultLine)
                alreadyThere := true
        if !alreadyThere
            AddExclusionLine(defaultLine), addedCount++
    }
    if (addedCount)
        SetStatus(Loc("volumeDefaults"))
}

; "Restart as administrator..." button: saves the window state and reopens the script through the UAC
; prompt, passing the paths as /src and /dst.
RelaunchAdmin(*) {
    stateFile := A_Temp "\TimestampSync_estado.ini"
    try SaveState(stateFile)
    catch as caught {
        MsgBox(Loc("errSaveState", caught.Message), Loc("appTitle"), "Iconx")
        return
    }
    ; the folders go on the command line (/src and /dst), as in a normal script call
    pathArguments := ""
    if (Trim(Ui.edSrc.Value) != "")
        pathArguments .= ' /src ' QuoteArgument(Ui.edSrc.Value)
    if (Trim(Ui.edDst.Value) != "")
        pathArguments .= ' /dst ' QuoteArgument(Ui.edDst.Value)
    scriptCommand := A_IsCompiled ? QuoteArgument(A_ScriptFullPath) : QuoteArgument(A_AhkPath) " " QuoteArgument(A_ScriptFullPath)
    try Run("*RunAs " scriptCommand pathArguments " /restore " QuoteArgument(stateFile))
    catch {
        SetStatus(Loc("elevationCanceled"))
        return
    }
    ExitApp
}

; Quotes one command-line argument; a trailing backslash becomes "\." so it cannot escape the
; closing quote ("C:\" would otherwise arrive as C:").
;   argument - raw argument text.
QuoteArgument(argument) {
    argument := Trim(argument)
    if (SubStr(argument, -1) = "\")
        argument .= "."
    return '"' argument '"'
}

; Saves the window state (language, formats, exclusions, options and listing) for the elevated
; restart; the source/destination paths travel on the command line instead.
;   stateFile - INI file to write (the listing goes to a TSV next to it).
SaveState(stateFile) {
    try FileDelete(stateFile)
    IniWrite(App.lang, stateFile, "state", "lang")
    IniWrite(StrReplace(StrReplace(Ui.edExcl.Value, "`r`n", "|"), "`n", "|"), stateFile, "state", "excl")
    for controlName in STATE_CHECKBOXES
        IniWrite(Ui.%controlName%.Value, stateFile, "state", controlName)
    IniWrite(Ui.edTol.Value, stateFile, "state", "tol")
    IniWrite(Ui.ddlHash.Value, stateFile, "state", "hash")
    IniWrite(Ui.ddlUnits.Value, stateFile, "state", "units")
    IniWrite(Ui.ddlNumbers.Value, stateFile, "state", "numbers")
    if (App.list.Length) {
        listingFile := A_Temp "\TimestampSync_estado.tsv"
        SaveListing(listingFile, App.list, App.meta)
        IniWrite(listingFile, stateFile, "state", "listing")
    }
}

; Restores the state saved by SaveState when reopened as administrator, then deletes the temporary files.
;   stateFile - INI file written by SaveState.
RestoreState(stateFile) {
    if !FileExist(stateFile)
        return
    savedLang := IniRead(stateFile, "state", "lang", "en")
    Ui.ddlLang.Value := savedLang = "pt" ? 2 : 1
    App.lang := savedLang = "pt" ? "pt" : "en"
    listingFile := IniRead(stateFile, "state", "listing", "")
    if (listingFile != "" && FileExist(listingFile))
        LoadListingFile(listingFile)
    Ui.edExcl.Value := StrReplace(IniRead(stateFile, "state", "excl", ""), "|", "`r`n")
    for controlName in STATE_CHECKBOXES
        Ui.%controlName%.Value := Integer(IniRead(stateFile, "state", controlName, Ui.%controlName%.Value))
    Ui.edTol.Value := IniRead(stateFile, "state", "tol", "0")
    Ui.ddlHash.Value := Integer(IniRead(stateFile, "state", "hash", 1))
    Ui.ddlUnits.Value := Integer(IniRead(stateFile, "state", "units", 1))
    Ui.ddlNumbers.Value := Integer(IniRead(stateFile, "state", "numbers", 1))
    App.unitStyle := Ui.ddlUnits.Value = 2 ? "si" : "binary"
    App.numberStyle := Ui.ddlNumbers.Value = 2 ? "us" : "eu"
    ApplyLanguage()
    try FileDelete(stateFile)
    if (listingFile != "")
        try FileDelete(listingFile)
}

; ----------------------------------------------------------------------------- 3. apply
; "3. Apply timestamps to checked" button: writes the chosen dates to the checked destination items
; (files first, then folders), re-reads each item to confirm and updates the grid.
DoApply(*) {
    if !App.results.Length {
        MsgBox(Loc("needCompare"), Loc("appTitle"), "Icon!")
        return
    }
    setModified := Ui.chkMod.Value, setCreated := Ui.chkCre.Value
    if !(setModified || setCreated) {
        MsgBox(Loc("needDateKind"), Loc("appTitle"), "Icon!")
        return
    }
    fileItems := [], dirItems := [], row := 0
    while (row := Ui.lv.GetNext(row, "C")) {
        result := App.results[Integer(Ui.lv.GetText(row, COLUMN_INDEX))]
        if (result.src && IsDirType(result.src.kind))
            dirItems.Push({row: row, result: result})
        else
            fileItems.Push({row: row, result: result})
    }
    totalItems := fileItems.Length + dirItems.Length
    if !totalItems {
        MsgBox(Loc("noneChecked"), Loc("appTitle"), "Icon!")
        return
    }
    whichDates := Loc(setModified && setCreated ? "whatBoth" : setModified ? "whatMod" : "whatCre")
    if MsgBox(Loc("confirmApply", whichDates, totalItems, App.dstRoot), Loc("appTitle"), "YesNo Icon? Default2") != "Yes"
        return
    opts := App.opts, dstLong := LongPath(App.dstRoot)
    appliedCount := 0, stillDifferentCount := 0, failedCount := 0, skippedCount := 0, processedCount := 0
    App.cancel := false, App.lastTick := 0
    SetBusy(true)
    try {
        for group in [fileItems, dirItems] {   ; files first, then folders
            if (App.cancel)
                break
            for item in group {
                if (App.cancel)
                    break
                row := item.row, result := item.result, processedCount++
                ShowProgress(Loc("applying"), processedCount, result.src ? result.src.rel : "")
                if (!result.src || !result.dst) {
                    skippedCount++
                    Ui.lv.Modify(row, "-Check")
                    continue
                }
                targetPath := dstLong "\" result.src.rel
                failure := SetTimes(targetPath, result.src, setCreated, setModified)
                if (failure != "") {
                    failedCount++
                    result.applyState := "fail", result.applyError := failure
                } else {
                    query := QueryEntry(targetPath, opts.followFile)
                    result.dst := query.exists ? query : "", result.dstErr := query.err
                    result.applyState := ""
                    Evaluate(result, opts)
                    dstEntry := result.dst
                    modifiedOk := !setModified || (dstEntry && Abs(dstEntry.mtime - result.src.mtime) <= opts.tolerance)
                    createdOk := !setCreated || (dstEntry && Abs(dstEntry.ctime - result.src.ctime) <= opts.tolerance)
                    if (modifiedOk && createdOk)
                        appliedCount++, result.applyState := "ok"
                    else
                        stillDifferentCount++, result.applyState := "diff"
                }
                Evaluate(result, opts)
                result.check := false
                Ui.lv.Modify(row, "-Check", RowFields(result)*)
            }
        }
    } finally {
        SetBusy(false)
    }
    summary := Loc("applySummary", App.cancel ? Loc("canceledTag") : "", appliedCount, stillDifferentCount, failedCount, skippedCount)
    SetStatus(summary)
    MsgBox(StrReplace(summary, "   ", "`n"), Loc("appTitle"), failedCount ? "Icon!" : "Iconi")
}

; Writes the created/modified dates to the destination item itself; links are changed on the link
; (FILE_FLAG_OPEN_REPARSE_POINT), never on their target. Returns "" or the system error message.
;   pathLong - full long path; srcEntry - listing entry with ctime/mtime (FILETIME integers);
;   setCreated/setModified - true to write that date.
SetTimes(pathLong, srcEntry, setCreated, setModified) {
    fileHandle := DllCall("CreateFileW", "Str", pathLong, "UInt", 0x100, "UInt", 7, "Ptr", 0, "UInt", 3
        , "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (fileHandle = -1)
        return OSError(A_LastError).Message
    createdTime := Buffer(8), modifiedTime := Buffer(8)
    NumPut("Int64", srcEntry.ctime, createdTime), NumPut("Int64", srcEntry.mtime, modifiedTime)
    succeeded := DllCall("SetFileTime", "Ptr", fileHandle, "Ptr", setCreated ? createdTime : 0, "Ptr", 0, "Ptr", setModified ? modifiedTime : 0)
    lastError := A_LastError
    DllCall("CloseHandle", "Ptr", fileHandle)
    return succeeded ? "" : OSError(lastError).Message
}

; ----------------------------------------------------------------------------- results / context menu
; "Export results..." button: saves the grid rows to a TSV file (visible columns plus exact bytes).
DoExportResults(*) {
    if !Ui.lv.GetCount() {
        MsgBox(Loc("emptyGrid"), Loc("appTitle"), "Icon!")
        return
    }
    targetFile := FileSelect("S16", Loc("resultsFileName") FormatTime(, "yyyyMMdd_HHmmss") ".tsv", Loc("exportResultsTitle"), "TSV (*.tsv)")
    if (targetFile = "")
        return
    if !RegExMatch(targetFile, "\.\w+$")
        targetFile .= ".tsv"
    ; visible columns + exact sizes in bytes (hidden columns) at the end
    exportColumns := []
    Loop COLUMN_KEYS.Length
        exportColumns.Push(A_Index)
    exportColumns.Push(SRC_BYTES_COLUMN, DST_BYTES_COLUMN)
    exportText := ""
    Loop Ui.lv.GetCount() + 1 {
        row := A_Index - 1, line := ""   ; row 0 = header
        for position, columnNumber in exportColumns {
            if (row = 0 && columnNumber > COLUMN_KEYS.Length)
                cellText := Loc(columnNumber = SRC_BYTES_COLUMN ? "colBytesSrc" : "colBytesDst")
            else
                cellText := Ui.lv.GetText(row, columnNumber)
            line .= (position > 1 ? "`t" : "") (cellText = "-1" ? "" : cellText)
        }
        exportText .= line "`n"
    }
    try {
        outFile := FileOpen(targetFile, "w`n", "UTF-8")
        outFile.Write(exportText), outFile.Close()
        SetStatus(Loc("resultsExported", targetFile))
    } catch as caught
        MsgBox(Loc("errExport", caught.Message), Loc("appTitle"), "Iconx")
}

; Grid context menu: copy paths and show the item in Explorer (source/destination).
;   listView - the grid; row - clicked row (0 = none); isRightClick - unused; posX/posY - menu position.
ResultContextMenu(listView, row, isRightClick, posX, posY) {
    if !row
        return
    result := App.results[Integer(listView.GetText(row, COLUMN_INDEX))]
    relPath := result.src ? result.src.rel : result.dst.rel
    contextMenu := Menu()
    contextMenu.Add(Loc("menuCopyRel"), (*) => A_Clipboard := relPath)
    contextMenu.Add(Loc("menuCopyDst"), (*) => A_Clipboard := App.dstRoot "\" relPath)
    contextMenu.Add()
    contextMenu.Add(Loc("menuShowDst"), (*) => ShowInExplorer(App.dstRoot "\" relPath))
    if App.meta.Has("root")
        contextMenu.Add(Loc("menuShowSrc"), (*) => ShowInExplorer(App.meta["root"] "\" relPath))
    contextMenu.Show(posX, posY)
}

; Opens Explorer with the item selected (or the closest existing parent folder).
;   path - full path (normal form, no \\?\ prefix).
ShowInExplorer(path) {
    ; walks up to the first existing level
    while (path != "" && DllCall("GetFileAttributesW", "Str", ApiPath(path), "UInt") = 0xFFFFFFFF) {
        parentPath := RegExReplace(path, "\\[^\\]*$")
        if (parentPath = path)
            return
        path := parentPath
    }
    if (StrLen(path) > 259) {
        A_Clipboard := path
        MsgBox(Loc("pathTooLongExplorer", StrLen(path)), Loc("appTitle"), "Icon!")
        return
    }
    Run('explorer.exe /select,"' path '"')
}

; ----------------------------------------------------------------------------- path / Win32 utilities
; Normalizes and validates a root folder: full path, no trailing backslash, existing folder, within
; the ~32,767-character limit. Returns the path, or "" with the reason in errorText.
;   path - folder as typed (relative, \\?\ and / forms accepted); errorText - output: error message.
NormalizeRoot(path, &errorText) {
    errorText := ""
    path := Trim(path, " `t`"")
    if (path = "") {
        errorText := Loc("errEnterFolder")
        return ""
    }
    if (SubStr(path, 1, 8) = "\\?\UNC\")
        path := "\\" SubStr(path, 9)
    else if (SubStr(path, 1, 4) = "\\?\")
        path := SubStr(path, 5)
    path := StrReplace(path, "/", "\")
    required := DllCall("GetFullPathNameW", "Str", path, "UInt", 0, "Ptr", 0, "Ptr", 0, "UInt")
    if !required {
        errorText := Loc("errInvalidPath", path, OSError(A_LastError).Message)
        return ""
    }
    fullBuffer := Buffer(required * 2 + 2, 0)
    DllCall("GetFullPathNameW", "Str", path, "UInt", required + 1, "Ptr", fullBuffer, "Ptr", 0, "UInt")
    fullPath := RTrim(StrGet(fullBuffer), "\")
    if (StrLen(fullPath) > 32000) {
        errorText := Loc("errPathLimit")
        return ""
    }
    attributes := DllCall("GetFileAttributesW", "Str", ApiPath(fullPath), "UInt")
    if (attributes = 0xFFFFFFFF) {
        errorText := Loc("errFolderNotFound", fullPath, OSError(A_LastError).Message)
        return ""
    }
    if !(attributes & 0x10) {
        errorText := Loc("errNotFolder", fullPath)
        return ""
    }
    return fullPath
}

; Converts a path to its long form: "C:\x" -> "\\?\C:\x", "\\server\share\x" -> "\\?\UNC\server\share\x".
;   path - full path without the \\?\ prefix.
LongPath(path) => SubStr(path, 1, 2) = "\\" ? "\\?\UNC\" SubStr(path, 3) : "\\?\" path

; Long form for calls on the item itself (drive/share roots need a trailing backslash).
;   path - full path without the \\?\ prefix.
ApiPath(path) {
    longForm := LongPath(path)
    if (RegExMatch(path, "^[A-Za-z]:$") || RegExMatch(path, "^\\\\[^\\]+\\[^\\]+$"))
        longForm .= "\"
    return longForm
}

; Returns the object identity "volume-fileindex" following links, or "" if unreachable; used to
; detect link cycles.
;   pathLong - full long path.
GetObjectId(pathLong) {
    fileHandle := DllCall("CreateFileW", "Str", pathLong, "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02000000, "Ptr", 0, "Ptr")
    if (fileHandle = -1)
        return ""
    fileInfo := Buffer(52, 0)  ; BY_HANDLE_FILE_INFORMATION
    succeeded := DllCall("GetFileInformationByHandle", "Ptr", fileHandle, "Ptr", fileInfo)
    DllCall("CloseHandle", "Ptr", fileHandle)
    return succeeded ? Format("{:08X}-{:08X}{:08X}", NumGet(fileInfo, 28, "UInt"), NumGet(fileInfo, 44, "UInt"), NumGet(fileInfo, 48, "UInt")) : ""
}

; Returns the size of the file a symlink points to, or -1 when the target is unreachable/broken.
;   pathLong - full long path of the link.
TargetSize(pathLong) {
    fileHandle := DllCall("CreateFileW", "Str", pathLong, "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02000000, "Ptr", 0, "Ptr")
    if (fileHandle = -1)
        return -1
    byteCount := 0
    succeeded := DllCall("GetFileSizeEx", "Ptr", fileHandle, "Int64*", &byteCount)
    DllCall("CloseHandle", "Ptr", fileHandle)
    return succeeded ? byteCount : -1
}

; Enables a privilege in the process token; only works when running as administrator.
;   privilegeName - e.g. "SeBackupPrivilege". Returns true on success.
EnablePrivilege(privilegeName) {
    tokenHandle := 0
    if !DllCall("Advapi32\OpenProcessToken", "Ptr", DllCall("GetCurrentProcess", "Ptr"), "UInt", 0x28, "Ptr*", &tokenHandle)
        return false
    luid := Buffer(8, 0), succeeded := false
    if DllCall("Advapi32\LookupPrivilegeValueW", "Ptr", 0, "Str", privilegeName, "Ptr", luid) {
        tokenPrivileges := Buffer(16, 0)  ; TOKEN_PRIVILEGES with 1 entry
        NumPut("UInt", 1, tokenPrivileges, 0), NumPut("Int64", NumGet(luid, 0, "Int64"), tokenPrivileges, 4), NumPut("UInt", 2, tokenPrivileges, 12)
        DllCall("Advapi32\AdjustTokenPrivileges", "Ptr", tokenHandle, "Int", 0, "Ptr", tokenPrivileges, "UInt", 0, "Ptr", 0, "Ptr", 0)
        succeeded := (A_LastError = 0)
    }
    DllCall("CloseHandle", "Ptr", tokenHandle)
    return succeeded
}

; Converts a FILETIME (UTC) to local time text "yyyy-mm-dd hh:mm:ss.fffffff", using the daylight
; saving rules of that date.
;   fileTime - 64-bit integer (100 ns units since 1601-01-01 UTC); <= 0 returns "".
FileTimeToText(fileTime) {
    if (fileTime <= 0)
        return ""
    fileTimeBuffer := Buffer(8), systemTime := Buffer(16), localTime := Buffer(16)
    NumPut("Int64", fileTime, fileTimeBuffer)
    if !DllCall("FileTimeToSystemTime", "Ptr", fileTimeBuffer, "Ptr", systemTime)
        return "?"
    if !DllCall("SystemTimeToTzSpecificLocalTime", "Ptr", 0, "Ptr", systemTime, "Ptr", localTime)
        localTime := systemTime
    return Format("{:04}-{:02}-{:02} {:02}:{:02}:{:02}.{:07}"
        , NumGet(localTime, 0, "UShort"), NumGet(localTime, 2, "UShort"), NumGet(localTime, 6, "UShort")
        , NumGet(localTime, 8, "UShort"), NumGet(localTime, 10, "UShort"), NumGet(localTime, 12, "UShort"), Mod(fileTime, 10000000))
}

; Formats a time difference as signed seconds, hours or days with the selected number format.
;   delta100ns - difference in 100 ns units (destination - source).
FormatDelta(delta100ns) {
    seconds := delta100ns / 10000000
    magnitude := Abs(seconds)
    signText := seconds >= 0 ? "+" : ""
    if (magnitude >= 86400)
        return signText FormatNumber(seconds / 86400, 2) " d"
    if (magnitude >= 3600)
        return signText FormatNumber(seconds / 3600, 2) " h"
    return signText FormatNumber(seconds, 3) " s"
}

; Tells whether an entry kind is a folder (plain folder, junction or folder symlink).
;   kind - "F", "D", "LF", "LD" or "J".
IsDirType(kind) => (kind = "D" || kind = "J" || kind = "LD")

; Groups junctions and folder symlinks into one class when comparing kinds.
;   kind - "F", "D", "LF", "LD" or "J".
CompareClass(kind) => (kind = "J" || kind = "LD") ? "LD" : kind

; Returns the display name of an entry kind in the current language.
;   kind - "F", "D", "LF", "LD" or "J".
KindName(kind) => kind = "F" ? Loc("kindFile") : kind = "D" ? Loc("kindDir") : kind = "LF" ? Loc("kindFileLink")
    : kind = "LD" ? Loc("kindDirLink") : kind = "J" ? Loc("kindJunction") : kind

; Returns the size shown in the grid, in multiples ("" for folders and absent items, "?" if unknown).
;   entry - listing/destination entry or "".
SizeText(entry) => !entry || IsDirType(entry.kind) ? "" : entry.size < 0 ? "?" : FormatBytes(entry.size)

; Returns the exact size in bytes for the hidden sort/export columns (-1 when not applicable).
;   entry - listing/destination entry or "".
SizeBytes(entry) => !entry || IsDirType(entry.kind) ? -1 : entry.size

; Joins the items of an array with a separator and returns the text.
;   items - array of values; separator - text placed between items.
JoinArray(items, separator) {
    joined := ""
    for item in items
        joined .= (A_Index > 1 ? separator : "") item
    return joined
}
