#Requires AutoHotkey v2.0
#SingleInstance Off
; =============================================================================
;  TimestampSync — copies modified/created dates from one folder tree (source)
;  to another tree with an equivalent structure (destination).
;
;  Version 1.7.2 — 2026-10-18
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
;    * English or Portuguese oUi ("Language / Idioma" selector); always starts
;      in English. All oUi texts live in the oStrings table.
;    * Grid filled live during the comparison, with status, relative path,
;      type, sizes, source/destination dates and notes columns (including the
;      difference Δ = destination − source); sortable by column.
;    * Sizes shown in multiples, binary (KiB, MiB, GiB… base 1024, default) or
;      SI (kB, MB, GB… base 1000); size columns sort by the exact byte count,
;      and exports include the exact bytes.
;    * Number format selector for every number in the oUi: EU/global (1.234,56,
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
;  Naming convention (type-prefixed camelCase):
;    variables  <type><Name>        e.g. sFilePath, iCount, aEntries, oResult, hFileHandle
;    functions  f<returnType><Name>  e.g. fsFormatBytes(), faScanTree(); f<Name>() returns nothing
;    types: s string, i integer, f float, l logical/boolean, d date/timestamp, a array,
;           o object (Map/Buffer/GUI included), h handle/pointer, w window handle, v any type
;    Object property names (entry.rel, result.cat...) are not prefixed.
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

; ----------------------------------------------------------------------------- oUi texts [English, Portuguese]
oStrings := Map(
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
aColumnKeys := ["colStatus", "colPath", "colKind", "colSizeSrc", "colSizeDst", "colModSrc", "colModDst", "colCreSrc", "colCreDst", "colNotes"]
iColumnIndex := 11       ; hidden column with the result index (survives grid sorting)
iSrcBytesColumn := 12   ; hidden columns with the exact sizes in bytes (sorting and export)
iDstBytesColumn := 13

sTempList := A_Temp "\TimestampSync_listagem.tsv"
; default exclusions when the chosen root is a volume root (C:\, D:\, mount folder...)
aVolumeExcludes := ["\System Volume Information\", "\$RECYCLE.BIN\"]
; "online-only" files (Files On-Demand): RECALL_ON_DATA_ACCESS | RECALL_ON_OPEN | OFFLINE
iOnlineMask := 0x400000 | 0x40000 | 0x1000
; check boxes saved/restored when restarting as administrator
aStateCheckboxes := ["chkFollowDir", "chkFollowFile", "chkDirs", "chkExtras", "chkMissing", "chkMod", "chkCre", "chkOnline", "chkContent"]

oApp := {lang: "en", list: [], meta: Map(), results: [], opts: "", dstRoot: "", cancel: false, lastTick: 0
    , scanRules: [], scanExcluded: 0, lastExcluded: 0, scanOnline: false, scanOnlineExcluded: 0
    , contentProgress: "", localized: [], localizedLists: [], busy: false
    , unitStyle: "binary", numberStyle: "eu"}   ; defaults: binary multiples (KiB, MiB...) and EU separators (1.234,56)
oApp.privileges := flEnablePrivilege("SeBackupPrivilege") && flEnablePrivilege("SeRestorePrivilege")

; ----------------------------------------------------------------------------- GUI
oMainWin := Gui("+Resize +MinSize1020x630")
oMainWin.SetFont("s9", "Segoe UI")
oUi := {}

foAddLocalized("Text", "x10 y14 w115", "lblSource")
oUi.edSrc := oMainWin.AddEdit("x130 y10 w500 h23")
oUi.btnSrc := oMainWin.AddButton("x635 y10 w30 h23", "...")
oUi.btnScan := foAddLocalized("Button", "x670 y10 w180 h23", "btnScan")

foAddLocalized("Text", "x10 y46 w80", "lblListing")
oUi.btnSwap := oMainWin.AddButton("x95 y42 w30 h23", "↑↓")   ; swaps source and destination
oUi.edList := oMainWin.AddEdit("x130 y42 w500 h23 ReadOnly")
oUi.btnLoad := foAddLocalized("Button", "x635 y42 w105 h23", "btnLoad")
oUi.btnExport := foAddLocalized("Button", "x745 y42 w105 h23", "btnExport")

foAddLocalized("Text", "x10 y78 w115", "lblDest")
oUi.edDst := oMainWin.AddEdit("x130 y74 w500 h23")
oUi.btnDst := oMainWin.AddButton("x635 y74 w30 h23", "...")
oUi.btnCompare := foAddLocalized("Button", "x670 y74 w180 h23 Default", "btnCompare")

oUi.chkFollowDir := foAddLocalized("Checkbox", "x10 y110", "chkFollowDir")
oUi.chkFollowFile := foAddLocalized("Checkbox", "x+20 yp", "chkFollowFile")
oUi.chkDirs := foAddLocalized("Checkbox", "x+20 yp", "chkDirs")
oUi.chkExtras := foAddLocalized("Checkbox", "x+20 yp", "chkExtras")
oUi.chkMissing := foAddLocalized("Checkbox", "x+20 yp", "chkMissing")

oUi.chkMod := foAddLocalized("Checkbox", "x10 y136 Checked", "chkMod")
oUi.chkCre := foAddLocalized("Checkbox", "x+20 yp", "chkCre")
foAddLocalized("Text", "x+25 yp", "lblTol")
oUi.edTol := oMainWin.AddEdit("x+5 yp-3 w60 h21 Number", "0")
oUi.btnCancel := foAddLocalized("Button", "x+25 yp-1 w90 h23 Disabled", "btnCancel")
oUi.lblLang := oMainWin.AddText("x900 y140", "Language / Idioma:")
oUi.ddlLang := oMainWin.AddDropDownList("x+5 y136 w100 Choose1", ["English", "Português"])

oUi.chkOnline := foAddLocalized("Checkbox", "x10 y164", "chkOnline")
oUi.chkContent := foAddLocalized("Checkbox", "x+20 yp", "chkContent")
oUi.ddlHash := oMainWin.AddDropDownList("x+5 yp-3 w80 Choose1", ["SHA-256", "SHA-512"])
oUi.btnAdmin := foAddLocalized("Button", "x900 yp-1 w230 h23", "btnAdmin")
if (A_IsAdmin)
    oUi.btnAdmin.Visible := false

foAddLocalized("Text", "x10 y194", "lblUnits")
oUi.ddlUnits := foAddLocalizedList("x+5 y190 w190", ["unitsBinary", "unitsSI"])
foAddLocalized("Text", "x+25 y194", "lblNumbers")
oUi.ddlNumbers := foAddLocalizedList("x+5 y190 w190", ["numbersEU", "numbersUS"])

foAddLocalized("Text", "x10 y218", "lblExcl")
oUi.edExcl := oMainWin.AddEdit("x10 y236 w800 h96 Multi WantReturn -Wrap HScroll")
oUi.btnExclFiles := foAddLocalized("Button", "x815 y236 w150 h23", "btnExclFiles")
oUi.btnExclDir := foAddLocalized("Button", "x815 y260 w150 h23", "btnExclDir")
oUi.btnExclTree := foAddLocalized("Button", "x815 y284 w150 h23", "btnExclTree")
oUi.btnExclHelp := foAddLocalized("Button", "x815 y308 w150 h23", "btnExclHelp")

iGridTop := 340
aColumnTitles := []
for sColumnKey in aColumnKeys
    aColumnTitles.Push(fsLoc(sColumnKey))
aColumnTitles.Push("#", "bytesSrc", "bytesDst")
oUi.lv := oMainWin.AddListView("x10 y" iGridTop " w900 h300 Checked Grid", aColumnTitles)
; size columns show multiples (text): sorting uses the hidden byte columns (fOnGridColumnClick)
for iColumnNumber, sColumnWidth in [170, 330, 100, "95 Right NoSort", "95 Right NoSort", 180, 180, 180, 180, 260, "0 Integer", "0 Integer", "0 Integer"]
    oUi.lv.ModifyCol(iColumnNumber, sColumnWidth)

oUi.btnAll := foAddLocalized("Button", "x10 y470 w110 h28", "btnAll")
oUi.btnNone := foAddLocalized("Button", "x+5 yp w120 h28", "btnNone")
oUi.btnDates := foAddLocalized("Button", "x+5 yp w130 h28", "btnDates")
oUi.btnApply := foAddLocalized("Button", "x+15 yp w260 h28", "btnApply")
oUi.btnExportRes := foAddLocalized("Button", "x750 yp w150 h28", "btnExportRes")
oUi.statusBar := oMainWin.AddStatusBar()
flEnablePathAutoComplete(oUi.edSrc), flEnablePathAutoComplete(oUi.edDst)

oUi.btnSrc.OnEvent("Click", (*) => (fBrowseInto(oUi.edSrc, fsLoc("pickSource")), fEnsureVolumeDefaults(oUi.edSrc.Value)))
oUi.btnDst.OnEvent("Click", (*) => fBrowseInto(oUi.edDst, fsLoc("pickDest")))
oUi.btnSwap.OnEvent("Click", fSwapPaths)
oUi.btnScan.OnEvent("Click", fDoScan)
oUi.btnLoad.OnEvent("Click", fDoLoad)
oUi.btnExport.OnEvent("Click", fDoExport)
oUi.btnCompare.OnEvent("Click", fDoCompare)
oUi.btnCancel.OnEvent("Click", (*) => oApp.cancel := true)
oUi.btnAll.OnEvent("Click", (*) => oUi.lv.Modify(0, "Check"))
oUi.btnNone.OnEvent("Click", (*) => oUi.lv.Modify(0, "-Check"))
oUi.btnDates.OnEvent("Click", fMarkDates)
oUi.btnApply.OnEvent("Click", fDoApply)
oUi.btnExportRes.OnEvent("Click", fDoExportResults)
oUi.lv.OnEvent("ContextMenu", fResultContextMenu)
oUi.lv.OnEvent("ColClick", fOnGridColumnClick)
oUi.ddlUnits.OnEvent("Change", (*) => fSetDisplayFormat())
oUi.ddlNumbers.OnEvent("Change", (*) => fSetDisplayFormat())
oUi.btnExclFiles.OnEvent("Click", fExclAddFiles)
oUi.btnExclDir.OnEvent("Click", fExclAddDir)
oUi.btnExclTree.OnEvent("Click", fReviewTree)
oUi.btnExclHelp.OnEvent("Click", fExclHelp)
oUi.btnAdmin.OnEvent("Click", fRelaunchAdmin)
oUi.ddlLang.OnEvent("Change", (*) => fSetLanguage(oUi.ddlLang.Value = 2 ? "pt" : "en"))
oUi.edSrc.OnEvent("LoseFocus", (*) => fEnsureVolumeDefaults(oUi.edSrc.Value))
oMainWin.OnEvent("Size", fOnSize)
oMainWin.OnEvent("DropFiles", fOnDrop)
oMainWin.OnEvent("Close", (*) => ExitApp())

fApplyLanguage()
fSetStatus(fsLoc(A_IsAdmin ? (oApp.privileges ? "sbAdminPriv" : "sbAdminNoPriv") : "sbNotAdmin"))
oMainWin.Show("w1150 h800")

fParseCommandLine()

; ----------------------------------------------------------------------------- language
; Returns the oUi text for a key in the current language, filling its {} placeholders.
;   sKey    - oStrings key, e.g. "btnScan" (unknown keys are returned as-is).
;   aParams - values for the placeholders; integers (counts, totals) get the thousands separator
;            of the selected number format, everything else is inserted as-is.
fsLoc(sKey, aParams*) {
    aTexts := oStrings.Has(sKey) ? oStrings[sKey] : [sKey, sKey]
    sTemplate := aTexts[oApp.lang = "pt" ? 2 : 1]
    if !aParams.Length
        return sTemplate
    aDisplayParams := []
    for vParam in aParams
        aDisplayParams.Push(vParam is Integer ? fsFormatNumber(vParam) : vParam)
    return Format(sTemplate, aDisplayParams*)
}

; Creates a drop-down list whose items are translatable; the first item starts selected.
;   sOptions  - AHK GUI options for the control (position/size), e.g. "x+5 y190 w190".
;   aItemKeys - array of oStrings keys, one per item, in display order.
foAddLocalizedList(sOptions, aItemKeys) {
    aItemTexts := []
    for sItemKey in aItemKeys
        aItemTexts.Push(fsLoc(sItemKey))
    oDropDown := oMainWin.AddDropDownList(sOptions " Choose1", aItemTexts)
    oApp.localizedLists.Push([oDropDown, aItemKeys])
    return oDropDown
}

; Reads the size-unit (binary/SI) and number-format (EU/US) selectors, stores them in oApp
; and redraws every number in the window with the new format.
fSetDisplayFormat() {
    oApp.unitStyle := oUi.ddlUnits.Value = 2 ? "si" : "binary"
    oApp.numberStyle := oUi.ddlNumbers.Value = 2 ? "us" : "eu"
    fApplyLanguage()
    fSetStatus(fsLoc("sbFormat", fsFormatNumber(1234567.89, 2), fsFormatBytes(1536000000)))
}

; Creates a main-window control with a translatable text and registers it for language switches.
; The control is created with the longer of the two translations, so its automatic size fits both.
;   sControlType - AHK control type: "Text", "Button", "Checkbox"...
;   sOptions     - AHK GUI options (position/size/state), e.g. "x10 y14 w115".
;   sKey         - oStrings key of the control's text.
foAddLocalized(sControlType, sOptions, sKey) {
    sLongest := StrLen(oStrings[sKey][1]) >= StrLen(oStrings[sKey][2]) ? oStrings[sKey][1] : oStrings[sKey][2]
    oControl := oMainWin.Add(sControlType, sOptions, sLongest)
    oControl.Text := fsLoc(sKey)
    oApp.localized.Push([oControl, sKey])
    return oControl
}

; Renders a stored note in the current language.
;   aNote - array [key, param1, param2, ...]; params that are oStrings keys are translated too,
;          which lets the grid be re-translated after a language switch.
fsNoteText(aNote) {
    aParams := []
    for iIndex, vParam in aNote
        if (iIndex > 1)
            aParams.Push(vParam is String && oStrings.Has(vParam) ? fsLoc(vParam) : vParam)
    return fsLoc(aNote[1], aParams*)
}

; Switches the oUi language and re-applies every text.
;   sLang - "en" or "pt".
fSetLanguage(sLang) {
    oApp.lang := sLang
    fApplyLanguage()
    fSetStatus(fsLoc("sbLanguage"))
}

; Re-applies all texts (controls, drop-down items, grid headers, title, listing summary) and
; re-renders the rows already in the grid, using the current language and number format.
fApplyLanguage() {
    for aPair in oApp.localized
        aPair[1].Text := fsLoc(aPair[2])
    for aPair in oApp.localizedLists {   ; rebuilds the items keeping the selection
        oDropDown := aPair[1], iSelectedIndex := oDropDown.Value
        aItemTexts := []
        for sItemKey in aPair[2]
            aItemTexts.Push(fsLoc(sItemKey))
        oDropDown.Delete(), oDropDown.Add(aItemTexts), oDropDown.Value := iSelectedIndex
    }
    for iColumnNumber, sColumnKey in aColumnKeys
        oUi.lv.ModifyCol(iColumnNumber, , fsLoc(sColumnKey))
    oMainWin.Title := fsLoc("appTitle") (A_IsAdmin ? fsLoc("adminTitle") : "")
    if oApp.list.Length
        fUpdateListingInfo()
    else
        oUi.edList.Value := fsLoc("listingNone")
    if (oApp.results.Length && oApp.opts) {   ; re-translates statuses/notes already shown
        oUi.lv.Opt("-Redraw")
        Loop oUi.lv.GetCount() {
            oResult := oApp.results[Integer(oUi.lv.GetText(A_Index, iColumnIndex))]
            fEvaluate(oResult, oApp.opts)
            oUi.lv.Modify(A_Index, "", faRowFields(oResult)*)
        }
        oUi.lv.Opt("+Redraw")
    }
}

; ----------------------------------------------------------------------------- layout / GUI events
; Main window "Size" event: repositions/resizes the controls to the new client size.
;   oGuiObj - the window; iMinMax - -1 when minimized (nothing to do); iWidth/iHeight - client size in px.
fOnSize(oGuiObj, iMinMax, iWidth, iHeight) {
    if (iMinMax = -1)
        return
    iEditWidth := iWidth - 360
    iButtonX := 130 + iEditWidth + 5
    for oEditControl in [oUi.edSrc, oUi.edList, oUi.edDst]
        oEditControl.Move(, , iEditWidth)
    oUi.btnSrc.Move(iButtonX), oUi.btnScan.Move(iButtonX + 35)
    oUi.btnLoad.Move(iButtonX), oUi.btnExport.Move(iButtonX + 110)
    oUi.btnDst.Move(iButtonX), oUi.btnCompare.Move(iButtonX + 35)
    oUi.lblLang.Move(iWidth - 230), oUi.ddlLang.Move(iWidth - 110)
    oUi.btnAdmin.Move(iWidth - 240)
    oUi.edExcl.Move(, , iWidth - 180)
    for oButton in [oUi.btnExclFiles, oUi.btnExclDir, oUi.btnExclTree, oUi.btnExclHelp]
        oButton.Move(iWidth - 160)
    iButtonY := iHeight - 23 - 36
    oUi.lv.Move(, , iWidth - 20, iButtonY - iGridTop - 6)
    for oButton in [oUi.btnAll, oUi.btnNone, oUi.btnDates, oUi.btnApply]
        oButton.Move(, iButtonY)
    oUi.btnExportRes.Move(iWidth - 160, iButtonY)
}

; Main window "DropFiles" event. Two folders: 1st = source, 2nd = destination (the "↑↓" button
; swaps them); one folder: destination if dropped on its field, otherwise source; a file: loaded as
; a listing.
;   oGuiObj - the window; oDroppedOn - control under the mouse ("" if none);
;   aFileList - array of full paths; iPosX/iPosY - drop position (unused).
fOnDrop(oGuiObj, oDroppedOn, aFileList, iPosX, iPosY) {
    aDroppedFolders := [], aDroppedFiles := []
    for sDroppedPath in aFileList {
        if InStr(FileExist(sDroppedPath), "D")
            aDroppedFolders.Push(sDroppedPath)
        else
            aDroppedFiles.Push(sDroppedPath)
    }
    wTargetHwnd := IsObject(oDroppedOn) ? oDroppedOn.Hwnd : 0
    if (aDroppedFolders.Length >= 2)   ; two folders: 1st = source, 2nd = destination (the ↑↓ button swaps them)
        fSetPaths(aDroppedFolders[1], aDroppedFolders[2])
    else if (aDroppedFolders.Length = 1 && wTargetHwnd = oUi.edDst.Hwnd)
        oUi.edDst.Value := aDroppedFolders[1]
    else if (aDroppedFolders.Length = 1)
        fSetPaths(aDroppedFolders[1], "")
    if (aDroppedFiles.Length)
        fLoadListingFile(aDroppedFiles[1])
}

; Enables the Windows folder autocomplete (same as the Run dialog) on a path field.
;   oEditControl - single-line Edit control. Returns true on success.
flEnablePathAutoComplete(oEditControl) {
    static iComReady := DllCall("ole32\CoInitialize", "Ptr", 0)   ; requires COM on the oUi thread
    return DllCall("shlwapi\SHAutoComplete", "Ptr", oEditControl.Hwnd, "UInt", 0x20 | 0x10000000, "Int") = 0
}

; Fills the source and/or destination fields; an empty value leaves that field unchanged.
;   sSrcPath/sDstPath - folder paths as typed by the user (any form accepted by fsNormalizeRoot).
fSetPaths(sSrcPath, sDstPath) {
    if (sSrcPath != "")
        oUi.edSrc.Value := sSrcPath, fEnsureVolumeDefaults(sSrcPath)
    if (sDstPath != "")
        oUi.edDst.Value := sDstPath
}

; "↑↓" button: swaps the source and destination fields (useful when drag and drop or the
; command line delivered them in the opposite order).
fSwapPaths(*) {
    sPreviousSrc := oUi.edSrc.Value
    oUi.edSrc.Value := oUi.edDst.Value
    oUi.edDst.Value := sPreviousSrc
    fEnsureVolumeDefaults(oUi.edSrc.Value)
}

; Reads the command line (A_Args): "/src <folder>", "/dst <folder>", "/restore <state.ini>";
; without switches the 1st folder is the source, the 2nd the destination and a file is loaded as a
; listing. This is also what happens when folders are dropped onto the script icon in Explorer.
fParseCommandLine() {
    sStateFile := "", sSrcPath := "", sDstPath := "", aPositionalFolders := [], sListingFile := ""
    iArgumentIndex := 1
    while (iArgumentIndex <= A_Args.Length) {
        sArgument := A_Args[iArgumentIndex]
        lHasValue := iArgumentIndex < A_Args.Length
        if (sArgument = "/restore" && lHasValue)
            sStateFile := A_Args[++iArgumentIndex]
        else if (sArgument = "/src" && lHasValue)
            sSrcPath := fsCleanArgumentPath(A_Args[++iArgumentIndex])
        else if (sArgument = "/dst" && lHasValue)
            sDstPath := fsCleanArgumentPath(A_Args[++iArgumentIndex])
        else if InStr(FileExist(fsCleanArgumentPath(sArgument)), "D")
            aPositionalFolders.Push(fsCleanArgumentPath(sArgument))
        else if FileExist(sArgument)
            sListingFile := sArgument
        iArgumentIndex++
    }
    if (sStateFile != "")
        fRestoreState(sStateFile)
    if (sListingFile != "")
        fLoadListingFile(sListingFile)
    if (sSrcPath = "" && aPositionalFolders.Length >= 1)
        sSrcPath := aPositionalFolders[1]
    if (sDstPath = "" && aPositionalFolders.Length >= 2)
        sDstPath := aPositionalFolders[2]
    fSetPaths(sSrcPath, sDstPath)
}

; Cleans a path received on the command line and returns it.
; Undoes the "\." added by fsQuoteArgument ("C:\." -> "C:\") and fixes drive roots received as D:"
; (a trailing backslash that escaped the closing quote).
;   sPath - one command-line argument.
fsCleanArgumentPath(sPath) {
    if (SubStr(sPath, -2) = "\.")
        return SubStr(sPath, 1, -1)
    if (SubStr(sPath, -1) = '"') {
        sPath := RTrim(sPath, '"')
        return SubStr(sPath, -1) = "\" ? sPath : sPath "\"
    }
    return sPath
}

; Opens the folder picker and writes the chosen folder into a field.
;   oEditControl - Edit control that receives the path (its current text is the starting folder).
;   sPrompt      - text shown in the picker.
fBrowseInto(oEditControl, sPrompt) {
    sStartPath := Trim(oEditControl.Value)
    sChosen := DirSelect(sStartPath != "" ? "*" sStartPath : "", 3, sPrompt)
    if (sChosen != "")
        oEditControl.Value := sChosen
}

; Shows a message in the status bar.
fSetStatus(sMessage) => oUi.statusBar.SetText(" " sMessage)

; Enables/disables every input control around long operations (only Cancel stays active).
;   lBusy - true while scanning/comparing/applying, false afterwards.
fSetBusy(lBusy) {
    oApp.busy := lBusy
    for oControl in [oUi.edSrc, oUi.edDst, oUi.btnSrc, oUi.btnSwap, oUi.btnScan, oUi.btnLoad, oUi.btnExport, oUi.btnDst, oUi.btnCompare, oUi.btnAll, oUi.btnNone
                  , oUi.btnDates, oUi.btnApply, oUi.btnExportRes, oUi.chkFollowDir, oUi.chkFollowFile, oUi.chkDirs
                  , oUi.chkExtras, oUi.chkMissing, oUi.chkMod, oUi.chkCre, oUi.edTol, oUi.edExcl, oUi.btnExclFiles, oUi.btnExclDir
                  , oUi.btnExclTree, oUi.btnExclHelp, oUi.chkOnline, oUi.chkContent, oUi.ddlHash, oUi.btnAdmin, oUi.ddlLang, oUi.ddlUnits, oUi.ddlNumbers]
        oControl.Enabled := !lBusy
    oUi.btnCancel.Enabled := lBusy
}

; Shows progress in the status bar, at most every 150 ms so it does not slow the work down.
;   sLabel - operation name (already translated); iCount - items processed so far;
;   sRelPath - relative path of the current item (shortened from the left when long).
fShowProgress(sLabel, iCount, sRelPath) {
    if (A_TickCount - oApp.lastTick < 150)
        return
    oApp.lastTick := A_TickCount
    fSetStatus(fsLoc("progressItems", sLabel, iCount, StrLen(sRelPath) > 140 ? "…" SubStr(sRelPath, -139) : sRelPath))
}

; Empties the grid and the result list.
fClearResults() {
    oApp.results := []
    oUi.lv.Delete()
}

; ----------------------------------------------------------------------------- 1. scan source
; "1. Scan source" button: scans the source folder with the current exclusions and options, keeps
; the listing in memory (oApp.list/oApp.meta) and writes the temporary listing to %TEMP%.
fDoScan(*) {
    sSrcRoot := fsNormalizeRoot(oUi.edSrc.Value, &sErrorText)
    if (sSrcRoot = "") {
        MsgBox(sErrorText, fsLoc("appTitle"), "Icon!")
        return
    }
    fEnsureVolumeDefaults(sSrcRoot)
    lFollowDir := oUi.chkFollowDir.Value, lFollowFile := oUi.chkFollowFile.Value, lIncludeOnline := oUi.chkOnline.Value
    aErrors := []
    oApp.cancel := false
    fSetBusy(true)
    iStartTick := A_TickCount
    try {
        aExclusionList := faExclusionLines()
        aScanned := faScanTree(sSrcRoot, lFollowDir, lFollowFile, aErrors, fsLoc("scanning"), faParseRules(aExclusionList), lIncludeOnline)
    } catch as oCaught {
        MsgBox(fsLoc("errScan", oCaught.Message, oCaught.What, String(oCaught.Line), oCaught.Extra != "" ? "`n" oCaught.Extra : ""), fsLoc("appTitle"), "Iconx")
        return
    } finally {
        fSetBusy(false)
    }
    if (oApp.cancel) {
        fSetStatus(fsLoc("scanCanceled"))
        return
    }
    oApp.list := aScanned
    oApp.meta := Map("TimestampSync", 1, "root", sSrcRoot, "date", FormatTime(, "yyyy-MM-dd HH:mm:ss")
        , "computer", A_ComputerName, "followDirLinks", lFollowDir, "followFileLinks", lFollowFile
        , "exclude", fsJoinArray(aExclusionList, "|"), "includeOnline", lIncludeOnline)
    fClearResults()
    fUpdateListingInfo()
    sTempMessage := ""
    try fSaveListing(sTempList, oApp.list, oApp.meta)
    catch as oCaught
        sTempMessage := fsLoc("tempFailed", oCaught.Message)
    else
        sTempMessage := fsLoc("tempSaved", sTempList)
    fSetStatus(fsLoc("scanDone", aScanned.Length, fsFormatNumber((A_TickCount - iStartTick) / 1000, 1), oApp.scanExcluded
        , oApp.scanOnlineExcluded ? fsLoc("scanOnlineSkipped", oApp.scanOnlineExcluded) : "") sTempMessage)
    fShowErrors(aErrors, fsLoc("errsSource"))
}

; Shows up to 20 read errors collected during a scan in a message box.
;   aErrors - array of strings ("relative path — system message"); sTitle - first line of the box.
fShowErrors(aErrors, sTitle) {
    if !aErrors.Length
        return
    sMessage := ""
    for sErrorLine in aErrors {
        if (A_Index > 20) {
            sMessage .= "`n" fsLoc("andMore", aErrors.Length - 20)
            break
        }
        sMessage .= "`n• " sErrorLine
    }
    MsgBox(sTitle " (" aErrors.Length "):" sMessage, fsLoc("appTitle"), "Icon!")
}

; Refreshes the listing summary field (counts per type, items excluded by the current rules,
; source root and scan date).
fUpdateListingInfo() {
    oKindCounts := Map()
    for oEntry in oApp.list
        oKindCounts[oEntry.kind] := oKindCounts.Get(oEntry.kind, 0) + 1
    faFilterList(oApp.list, faParseRules(faExclusionLines()), oUi.chkOnline.Value)
    oUi.edList.Value := fsLoc("listingInfo", oApp.list.Length, oKindCounts.Get("F", 0), oKindCounts.Get("D", 0)
        , oKindCounts.Get("LF", 0), oKindCounts.Get("LD", 0) + oKindCounts.Get("J", 0)
        , oApp.lastExcluded ? fsLoc("listingExcl", oApp.lastExcluded) : ""
        , oApp.meta.Get("root", "?"), oApp.meta.Get("date", "?"))
}

; Scans a root folder recursively and returns the array of entries (see foEntryFromFindData).
;   sRoot          - normalized root folder (fsNormalizeRoot output, no \\?\ prefix).
;   lFollowDir     - true to descend into folder symlinks/junctions (with cycle detection).
;   lFollowFile    - true to store the target size for file symlinks.
;   aErrors        - array that receives read errors (strings).
;   sLabel         - progress label shown in the status bar.
;   aRules         - parsed exclusion rules (faParseRules output).
;   lIncludeOnline - false to skip online-only (cloud placeholder) files.
faScanTree(sRoot, lFollowDir, lFollowFile, aErrors, sLabel, aRules, lIncludeOnline := true) {
    aCollected := []
    oAncestors := Map()
    oApp.scanRules := aRules, oApp.scanExcluded := 0, oApp.scanOnline := lIncludeOnline, oApp.scanOnlineExcluded := 0
    if (lFollowDir) {
        sRootId := fsGetObjectId(fsApiPath(sRoot))
        if (sRootId != "")
            oAncestors[sRootId] := true
    }
    oApp.lastTick := 0
    fScanDir(fsLongPath(sRoot), "", aCollected, oAncestors, lFollowDir, lFollowFile, aErrors, sLabel)
    return aCollected
}

; Lists one folder (FindFirstFileExW on the \\?\ path), applies the exclusions and the online-only
; filter, appends the entries and recurses into subfolders (and folder links when followDir is on,
; skipping cycles).
;   sDirLong   - folder path in long form (fsLongPath output); sRelDir - its path relative to the root ("" = root).
;   aCollected - array that receives the entries; oAncestors - Map of object ids of the folders being
;               scanned (cycle detection); other parameters as in faScanTree.
fScanDir(sDirLong, sRelDir, aCollected, oAncestors, lFollowDir, lFollowFile, aErrors, sLabel) {
    oFindData := Buffer(592, 0)  ; WIN32_FIND_DATAW
    hFindHandle := DllCall("FindFirstFileExW", "Str", sDirLong "\*", "Int", 1, "Ptr", oFindData, "Int", 0, "Ptr", 0, "UInt", 2, "Ptr")
    if (hFindHandle = -1) {
        iLastError := A_LastError
        if (iLastError != 2 && iLastError != 18)
            aErrors.Push((sRelDir = "" ? fsLoc("rootLabel") : sRelDir) " — " OSError(iLastError).Message)
        return
    }
    aSubdirs := []
    try {
        loop {
            if (oApp.cancel)
                break
            sName := StrGet(oFindData.Ptr + 44, 260, "UTF-16")
            if (sName != "." && sName != "..") {
                sRelPath := sRelDir = "" ? sName : sRelDir "\" sName
                iAttributes := NumGet(oFindData, 0, "UInt")
                if (oApp.scanRules.Length && flIsExcluded(sRelPath, sName, iAttributes & 0x10, oApp.scanRules)) {
                    oApp.scanExcluded++   ; excluded: not listed and (if a folder) not entered
                } else if (!oApp.scanOnline && !(iAttributes & 0x10) && flIsOnlineOnly(iAttributes)) {
                    oApp.scanOnlineExcluded++
                } else {
                    sFullLong := sDirLong "\" sName
                    oEntry := foEntryFromFindData(oFindData, sRelPath, sFullLong, lFollowFile)
                    aCollected.Push(oEntry)
                    if (oEntry.kind = "D" || (lFollowDir && flIsDirType(oEntry.kind)))
                        aSubdirs.Push([oEntry, sFullLong])
                    fShowProgress(sLabel, aCollected.Length, sRelPath)
                }
            }
        } until !DllCall("FindNextFileW", "Ptr", hFindHandle, "Ptr", oFindData)
    } finally {
        DllCall("FindClose", "Ptr", hFindHandle)
    }
    for aPending in aSubdirs {
        if (oApp.cancel)
            return
        oEntry := aPending[1], sFullLong := aPending[2], sObjectId := ""
        if (lFollowDir) {
            sObjectId := fsGetObjectId(sFullLong)   ; follows the link: identifies the real target
            if (sObjectId = "") {
                if (oEntry.kind != "D") {
                    oEntry.note := ["noteLinkNotFollowed"]
                    aErrors.Push(fsLoc("errLinkTarget", oEntry.rel))
                    continue
                }
            } else if (oAncestors.Has(sObjectId)) {
                oEntry.note := ["noteCycle"]
                continue
            } else
                oAncestors[sObjectId] := true
        }
        fScanDir(sFullLong, oEntry.rel, aCollected, oAncestors, lFollowDir, lFollowFile, aErrors, sLabel)
        if (sObjectId != "")
            oAncestors.Delete(sObjectId)
    }
}

; Converts a WIN32_FIND_DATAW buffer into a listing entry and returns it:
; {kind: "F"/"D"/"LF"/"LD"/"J", rel, size, ctime, mtime (FILETIME integers), attr, tag, note}.
;   oFindData   - Buffer(592) filled by FindFirstFileExW/FindNextFileW.
;   sRelPath    - path relative to the root; sFullLong - full long path (used to read the target size).
;   lFollowFile - true to replace a file symlink's size by its target's size.
foEntryFromFindData(oFindData, sRelPath, sFullLong, lFollowFile) {
    iAttributes := NumGet(oFindData, 0, "UInt")
    iReparseTag := (iAttributes & 0x400) ? NumGet(oFindData, 36, "UInt") : 0
    lIsDir := !!(iAttributes & 0x10)
    ; MOUNT_POINT (junction), SYMLINK, LX_SYMLINK (WSL)
    lIsLink := (iReparseTag = 0xA0000003 || iReparseTag = 0xA000000C || iReparseTag = 0xA000001D)
    sKind := lIsDir ? (iReparseTag = 0xA0000003 ? "J" : lIsLink ? "LD" : "D") : (lIsLink ? "LF" : "F")
    iSize := lIsDir ? 0 : (NumGet(oFindData, 28, "UInt") << 32) | NumGet(oFindData, 32, "UInt")
    oEntry := {kind: sKind, rel: sRelPath, size: iSize, ctime: NumGet(oFindData, 4, "Int64"), mtime: NumGet(oFindData, 20, "Int64")
        , attr: iAttributes, tag: iReparseTag, note: ""}
    if (sKind = "LF" && lFollowFile) {
        iTargetBytes := fiTargetSize(sFullLong)
        if (iTargetBytes < 0)
            oEntry.size := -1, oEntry.note := ["noteSymlinkTarget"]
        else
            oEntry.size := iTargetBytes
    }
    return oEntry
}

; ----------------------------------------------------------------------------- listing: save / load
; Writes a listing to a UTF-8 TSV file: "#key<TAB>value" metadata lines, a "#cols" line and one
; line per entry (kind, rel, size, ctime, mtime, attr, tag).
;   sPath - output file; aEntries - array of entries; oMeta - Map of metadata (root, date, options...).
fSaveListing(sPath, aEntries, oMeta) {
    hOutFile := FileOpen(sPath, "w`n", "UTF-8")
    for sMetaKey, vMetaValue in oMeta
        hOutFile.WriteLine("#" sMetaKey "`t" vMetaValue)
    hOutFile.WriteLine("#cols`ttype`trel`tsize`tctime`tmtime`tattr`ttag")
    for oEntry in aEntries
        hOutFile.WriteLine(oEntry.kind "`t" oEntry.rel "`t" oEntry.size "`t" oEntry.ctime "`t" oEntry.mtime "`t" oEntry.attr "`t" oEntry.tag)
    hOutFile.Close()
}

; "Export..." button: saves the current listing (already filtered by the current exclusions and
; online-only option) to a file chosen by the user.
fDoExport(*) {
    if !oApp.list.Length {
        MsgBox(fsLoc("noListing"), fsLoc("appTitle"), "Icon!")
        return
    }
    sTargetFile := FileSelect("S16", fsLoc("listingFileName") FormatTime(, "yyyyMMdd_HHmmss") ".tsv", fsLoc("exportListingTitle"), fsLoc("listingFilter"))
    if (sTargetFile = "")
        return
    if !RegExMatch(sTargetFile, "\.\w+$")
        sTargetFile .= ".tsv"
    ; exports with the current exclusion rules applied (including rules added after the scan)
    aExclusionList := faExclusionLines()
    aFiltered := faFilterList(oApp.list, faParseRules(aExclusionList), oUi.chkOnline.Value)
    oMeta := oApp.meta.Clone()
    oMeta["exclude"] := fsJoinArray(aExclusionList, "|")
    oMeta["includeOnline"] := oUi.chkOnline.Value
    try {
        fSaveListing(sTargetFile, aFiltered, oMeta)
        fSetStatus(fsLoc("listingExported", sTargetFile, aFiltered.Length, oApp.lastExcluded ? fsLoc("excludedByRules", oApp.lastExcluded) : ""))
    } catch as oCaught
        MsgBox(fsLoc("errExport", oCaught.Message), fsLoc("appTitle"), "Iconx")
}

; "Load..." button: picks a listing file and loads it.
fDoLoad(*) {
    sChosenFile := FileSelect(1, , fsLoc("loadListingTitle"), fsLoc("listingFilterOpen"))
    if (sChosenFile != "")
        fLoadListingFile(sChosenFile)
}

; Reads a listing file, validates its format and restores the listing, the options it was made
; with and its exclusion rules.
;   sPath - listing file (TSV written by fSaveListing).
fLoadListingFile(sPath) {
    try
        sContent := FileRead(sPath, "UTF-8")
    catch as oCaught {
        MsgBox(fsLoc("errRead", oCaught.Message), fsLoc("appTitle"), "Iconx")
        return
    }
    aEntries := [], oMeta := Map(), iInvalidCount := 0
    Loop Parse sContent, "`n", "`r" {
        sLine := A_LoopField
        if (sLine = "")
            continue
        if (SubStr(sLine, 1, 1) = "#") {
            aKeyValue := StrSplit(sLine, "`t", , 2)
            oMeta[SubStr(aKeyValue[1], 2)] := aKeyValue.Length > 1 ? aKeyValue[2] : ""
            continue
        }
        aFields := StrSplit(sLine, "`t")
        try {
            if (aFields.Length < 7 || !RegExMatch(aFields[1], "^(F|D|LF|LD|J)$"))
                throw Error()
            aEntries.Push({kind: aFields[1], rel: aFields[2], size: Integer(aFields[3]), ctime: Integer(aFields[4]), mtime: Integer(aFields[5])
                , attr: Integer(aFields[6]), tag: Integer(aFields[7]), note: ""})
        } catch
            iInvalidCount++
    }
    if !oMeta.Has("TimestampSync") {
        MsgBox(fsLoc("notListing"), fsLoc("appTitle"), "Icon!")
        return
    }
    oApp.list := aEntries, oApp.meta := oMeta
    oUi.chkFollowDir.Value := Integer(oMeta.Get("followDirLinks", 0))
    oUi.chkFollowFile.Value := Integer(oMeta.Get("followFileLinks", 0))
    oUi.chkOnline.Value := Integer(oMeta.Get("includeOnline", 1))   ; older listings included everything
    for sExclusionLine in StrSplit(oMeta.Get("exclude", ""), "|")   ; brings back the rules used for the listing
        if (Trim(sExclusionLine) != "")
            fAddExclusionLine(sExclusionLine)
    fClearResults()
    fUpdateListingInfo()
    fSetStatus(fsLoc("listingLoaded", sPath, aEntries.Length, iInvalidCount ? fsLoc("invalidLines", iInvalidCount) : ""))
}

; ----------------------------------------------------------------------------- exclusions
; Returns the rules typed in the exclusion box (non-empty lines, comments removed).
; Rule syntax (case-insensitive): a trailing \ or / makes a FOLDER rule, otherwise a FILE rule; no \ in
; the middle matches the NAME at any level (*.tmp, node_modules\); with \ it is a path relative to the
; root (\backup\, docs\*.bak); * = anything but \, ? = one character, ** = anything including \;
; lines starting with # or ; are comments.
faExclusionLines() {
    aLines := []
    Loop Parse oUi.edExcl.Value, "`n", "`r" {
        sLine := Trim(A_LoopField)
        if (sLine != "" && !RegExMatch(sLine, "^[#;]"))
            aLines.Push(sLine)
    }
    return aLines
}

; Converts exclusion lines into rule objects {regex, dirOnly, anchored}.
;   aLines - array of rule strings (faExclusionLines output or aVolumeExcludes).
faParseRules(aLines) {
    aRules := []
    for sLine in aLines {
        sPattern := StrReplace(sLine, "/", "\")
        lDirOnly := SubStr(sPattern, -1) = "\"
        sPattern := RTrim(sPattern, "\")
        lAnchored := InStr(sPattern, "\") > 0
        sPattern := LTrim(sPattern, "\")
        if (sPattern != "")
            aRules.Push({regex: "i)^" fsPatternToRegex(sPattern) "$", dirOnly: lDirOnly, anchored: lAnchored})
    }
    return aRules
}

; Converts a wildcard pattern (*, ?, **) into an equivalent regular expression (without anchors).
;   sPattern - rule text without leading/trailing backslashes, e.g. "docs\*.bak".
fsPatternToRegex(sPattern) {
    sRegex := "", iPosition := 1, iLength := StrLen(sPattern)
    while (iPosition <= iLength) {
        sCharacter := SubStr(sPattern, iPosition, 1)
        if (sCharacter = "*") {
            if (SubStr(sPattern, iPosition + 1, 1) = "*") {
                if (SubStr(sPattern, iPosition + 2, 1) = "\")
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

; Tells whether an item matches any exclusion rule.
;   sRelPath - path relative to the root; sName - last path component; lIsDir - true for folders;
;   aRules   - faParseRules output.
flIsExcluded(sRelPath, sName, lIsDir, aRules) {
    for oRule in aRules
        if (oRule.dirOnly = !!lIsDir && RegExMatch(oRule.anchored ? sRelPath : sName, oRule.regex))
            return true
    return false
}

; Applies the exclusion rules (and the online-only filter) to an existing listing and returns the
; kept entries; items inside excluded folders are dropped too (parents always precede their children
; in a listing). The number of dropped items is left in oApp.lastExcluded.
;   aEntries - listing entries; aRules - faParseRules output; lIncludeOnline - false to drop online-only files.
faFilterList(aEntries, aRules, lIncludeOnline := true) {
    oApp.lastExcluded := 0
    if (!aRules.Length && lIncludeOnline)
        return aEntries
    aKept := [], oExcludedDirs := Map()
    oExcludedDirs.CaseSense := false
    for oEntry in aEntries {
        iSlashPos := InStr(oEntry.rel, "\", , -1)
        lIsDir := flIsDirType(oEntry.kind)
        if ((iSlashPos && oExcludedDirs.Has(SubStr(oEntry.rel, 1, iSlashPos - 1)))
            || (!lIncludeOnline && !lIsDir && flIsOnlineOnly(oEntry.attr))
            || flIsExcluded(oEntry.rel, iSlashPos ? SubStr(oEntry.rel, iSlashPos + 1) : oEntry.rel, lIsDir, aRules)) {
            if (lIsDir)
                oExcludedDirs[oEntry.rel] := true
            oApp.lastExcluded++
        } else
            aKept.Push(oEntry)
    }
    return aKept
}

; Appends a line to the exclusion box unless it is already there.
;   sNewLine - rule text, e.g. "\backup\".
fAddExclusionLine(sNewLine) {
    for sExisting in faExclusionLines()
        if (sExisting = sNewLine)
            return
    sCurrent := RTrim(oUi.edExcl.Value, " `t`r`n")
    oUi.edExcl.Value := (sCurrent = "" ? "" : sCurrent "`r`n") sNewLine
}

; Validates the source folder for the exclusion pickers (picked items must be inside it).
; Returns the normalized root, or "" after showing why it is invalid.
fsExclusionRoot() {
    sRoot := fsNormalizeRoot(oUi.edSrc.Value, &sErrorText)
    if (sRoot = "")
        MsgBox(fsLoc("needSourceForPick", sErrorText), fsLoc("appTitle"), "Icon!")
    return sRoot
}

; Returns a path relative to a root, or "" when the path is outside it (or is the root itself).
;   sRoot - normalized root (no trailing backslash); sPath - full path.
fsRelativeTo(sRoot, sPath) {
    sPath := RTrim(sPath, "\")
    return SubStr(sPath, 1, StrLen(sRoot) + 1) = sRoot "\" ? SubStr(sPath, StrLen(sRoot) + 2) : ""
}

; "+ Files..." button: picks files inside the source and adds them as root-anchored exclusions.
fExclAddFiles(*) {
    if ((sRoot := fsExclusionRoot()) = "")
        return
    aChosenFiles := FileSelect("M3", sRoot "\", fsLoc("pickExclFiles"))
    iAddedCount := 0, iOutsideCount := 0
    for sChosenFile in aChosenFiles {
        if ((sRelPath := fsRelativeTo(sRoot, sChosenFile)) != "")
            fAddExclusionLine("\" sRelPath), iAddedCount++
        else
            iOutsideCount++
    }
    if (iOutsideCount)
        MsgBox(fsLoc("filesOutside", iOutsideCount), fsLoc("appTitle"), "Icon!")
    if (iAddedCount)
        fSetStatus(fsLoc("filesAdded", iAddedCount))
}

; "+ Folder..." button: picks a folder inside the source and adds it as a root-anchored exclusion.
fExclAddDir(*) {
    if ((sRoot := fsExclusionRoot()) = "")
        return
    sChosenDir := DirSelect("*" sRoot, 0, fsLoc("pickExclDir"))
    if (sChosenDir = "")
        return
    if ((sRelPath := fsRelativeTo(sRoot, sChosenDir)) = "") {
        MsgBox(fsLoc("dirMustBeInside"), fsLoc("appTitle"), "Icon!")
        return
    }
    fAddExclusionLine("\" sRelPath "\")
    fSetStatus(fsLoc("dirAdded", "\" sRelPath "\"))
}

; "Syntax..." button: shows the exclusion rule syntax.
fExclHelp(*) => MsgBox(fsLoc("helpText"), fsLoc("appTitle") fsLoc("helpTitle"), "Iconi")

; "Review as tree..." button: opens a window with the listing as a tree (folders load when
; expanded) with check boxes; unchecked items become root-anchored rules (\path or \folder\) in the
; exclusion box. The main window stays disabled while the tree is open.
fReviewTree(*) {
    if !oApp.list.Length {
        MsgBox(fsLoc("needListing"), fsLoc("appTitle"), "Icon!")
        return
    }
    aVisible := faFilterList(oApp.list, faParseRules(faExclusionLines()), oUi.chkOnline.Value)
    oChildrenByParent := Map()
    oChildrenByParent.CaseSense := false
    for oEntry in aVisible {
        iSlashPos := InStr(oEntry.rel, "\", , -1)
        sParentRel := iSlashPos ? SubStr(oEntry.rel, 1, iSlashPos - 1) : ""
        if !oChildrenByParent.Has(sParentRel)
            oChildrenByParent[sParentRel] := []
        oChildrenByParent[sParentRel].Push(oEntry)
    }
    oEntryByItem := Map(), oPlaceholderByItem := Map(), oFlags := {propagating: false}

    oTreeWin := Gui("+Owner" oMainWin.Hwnd " +Resize +MinSize520x320", fsLoc("treeTitle"))
    oTreeWin.SetFont("s9", "Segoe UI")
    oTreeWin.AddText("x10 y10", fsLoc("treeHint"))
    oTreeView := oTreeWin.AddTreeView("x10 y32 w760 h480 Checked")
    oBtnCheckAll := oTreeWin.AddButton("x10 y520 w110 h26", fsLoc("treeCheckAll"))
    oBtnUncheckAll := oTreeWin.AddButton("x+5 yp w110 h26", fsLoc("treeUncheckAll"))
    oBtnApplyTree := oTreeWin.AddButton("x+30 yp w170 h26 Default", fsLoc("treeApply"))
    oBtnCancelTree := oTreeWin.AddButton("x+5 yp w100 h26", fsLoc("btnCancel"))

    ; Adds the children of a folder to the tree (folders first, then files); folders with children get a
    ; "…" placeholder so they can be expanded later.
    ;   iParentItem - tree item id (0 = top level); sParentRel - folder path relative to the root ("" = root);
    ;   lChecked    - initial check state of the new items (inherited from the parent).
    fAddChildren(iParentItem, sParentRel, lChecked) {
        if !oChildrenByParent.Has(sParentRel)
            return
        for iPass in [1, 2] {   ; folders first, then files
            for oEntry in oChildrenByParent[sParentRel] {
                lIsDir := flIsDirType(oEntry.kind)
                if (iPass = 1 ? !lIsDir : lIsDir)
                    continue
                iItemId := oTreeView.Add(fsTreeLabel(oEntry), iParentItem, lChecked ? "Check" : "")
                oEntryByItem[iItemId] := oEntry
                if (lIsDir && oChildrenByParent.Has(oEntry.rel))
                    oPlaceholderByItem[iItemId] := oTreeView.Add("…", iItemId, lChecked ? "Check" : "")
            }
        }
    }

    ; Checks or unchecks every loaded descendant of a tree item.
    ;   iItem - tree item id; lChecked - true/false.
    fSetSubtree(iItem, lChecked) {
        iChild := oTreeView.GetChild(iItem)
        while (iChild) {
            oTreeView.Modify(iChild, lChecked ? "Check" : "-Check")
            fSetSubtree(iChild, lChecked)
            iChild := oTreeView.GetNext(iChild)
        }
    }

    ; "Check all"/"Uncheck all" buttons: applies a check state to the whole tree.
    ;   lChecked - true/false.
    fSetAllItems(lChecked) {
        oFlags.propagating := true
        iItem := oTreeView.GetNext()
        while (iItem) {
            oTreeView.Modify(iItem, lChecked ? "Check" : "-Check")
            fSetSubtree(iItem, lChecked)
            iItem := oTreeView.GetNext(iItem)
        }
        oFlags.propagating := false
    }

    ; Tree "ItemExpand" event: loads a folder's children the first time it is expanded.
    ;   oControl - the tree; iItem - expanded item id; lExpanded - true when expanding.
    fOnItemExpand(oControl, iItem, lExpanded) {
        if (!lExpanded || !oPlaceholderByItem.Has(iItem))
            return
        oTreeView.Opt("-Redraw")
        oTreeView.Delete(oPlaceholderByItem.Delete(iItem))
        fAddChildren(iItem, oEntryByItem[iItem].rel, oTreeView.Get(iItem, "Checked"))
        oTreeView.Opt("+Redraw")
        oTreeView.Modify(iItem, "Expand")
    }

    ; Tree "ItemCheck" event: propagates the new state to the subtree; checking an item also re-checks
    ; its parent folders.
    ;   oControl - the tree; iItem - item id; lChecked - new state.
    fOnItemCheck(oControl, iItem, lChecked) {
        if (oFlags.propagating)
            return
        oFlags.propagating := true
        fSetSubtree(iItem, lChecked)
        if (lChecked) {   ; checking an item re-includes the folders above it
            iParent := oTreeView.GetParent(iItem)
            while (iParent) {
                oTreeView.Modify(iParent, "Check")
                iParent := oTreeView.GetParent(iParent)
            }
        }
        oFlags.propagating := false
    }

    ; "Apply exclusions" button: turns every unchecked item into an exclusion rule, closes the tree and
    ; refreshes the listing summary.
    fApplyTreeExclusions(*) {
        aNewLines := []

        ; Walks sibling items starting at "item" and collects unchecked ones as rules (descends only into
        ; checked, already loaded folders).
        ;   iItem - first tree item id of the level to walk.
        fCollectUnchecked(iItem) {
            while (iItem) {
                if (oEntry := oEntryByItem.Get(iItem, "")) {
                    if !oTreeView.Get(iItem, "Checked")
                        aNewLines.Push("\" oEntry.rel (flIsDirType(oEntry.kind) ? "\" : ""))
                    else if (flIsDirType(oEntry.kind) && !oPlaceholderByItem.Has(iItem))
                        fCollectUnchecked(oTreeView.GetChild(iItem))
                }
                iItem := oTreeView.GetNext(iItem)
            }
        }
        fCollectUnchecked(oTreeView.GetNext())
        fCloseTree()
        for sNewLine in aNewLines
            fAddExclusionLine(sNewLine)
        fUpdateListingInfo()
        fClearResults()
        fSetStatus(fsLoc("treeApplied", aNewLines.Length))
    }

    ; Closes the tree window and re-enables the main window.
    fCloseTree(*) {
        oMainWin.Opt("-Disabled")
        oTreeWin.Destroy()
        try WinActivate("ahk_id " oMainWin.Hwnd)
    }

    ; Tree window "Size" event: resizes the tree and moves the buttons.
    ;   oGuiObj - the window; iMinMax - -1 when minimized; iWidth/iHeight - client size in px.
    fOnTreeSize(oGuiObj, iMinMax, iWidth, iHeight) {
        if (iMinMax = -1)
            return
        oTreeView.Move(, , iWidth - 20, iHeight - 80)
        for oButton in [oBtnCheckAll, oBtnUncheckAll, oBtnApplyTree, oBtnCancelTree]
            oButton.Move(, iHeight - 38)
    }

    oTreeView.OnEvent("ItemExpand", fOnItemExpand)
    oTreeView.OnEvent("ItemCheck", fOnItemCheck)
    oBtnCheckAll.OnEvent("Click", (*) => fSetAllItems(true))
    oBtnUncheckAll.OnEvent("Click", (*) => fSetAllItems(false))
    oBtnApplyTree.OnEvent("Click", fApplyTreeExclusions)
    oBtnCancelTree.OnEvent("Click", fCloseTree)
    oTreeWin.OnEvent("Close", fCloseTree)
    oTreeWin.OnEvent("Escape", fCloseTree)
    oTreeWin.OnEvent("Size", fOnTreeSize)

    oTreeView.Opt("-Redraw")
    fAddChildren(0, "", true)
    oTreeView.Opt("+Redraw")
    oMainWin.Opt("+Disabled")
    oTreeWin.Show("w780 h560")
}

; Returns the text shown for an entry in the review tree (name, trailing \ for folders, link tag).
;   oEntry - listing entry.
fsTreeLabel(oEntry) {
    iSlashPos := InStr(oEntry.rel, "\", , -1)
    sKind := oEntry.kind
    return (iSlashPos ? SubStr(oEntry.rel, iSlashPos + 1) : oEntry.rel) (flIsDirType(sKind) ? "\" : "")
        . (sKind = "J" ? "    [junction]" : (sKind = "LD" || sKind = "LF") ? "    [symlink]" : "")
}

; ----------------------------------------------------------------------------- 2. compare
; Reads the oUi options used by the comparison and the apply step and returns them as an object.
foGetOptions() {
    iToleranceMs := oUi.edTol.Value = "" ? 0 : Integer(oUi.edTol.Value)
    return {followDir: oUi.chkFollowDir.Value
        , followFile: Integer(oApp.meta.Get("followFileLinks", 0))  ; same rule the listing was made with
        , dirs: oUi.chkDirs.Value, extras: oUi.chkExtras.Value, missing: oUi.chkMissing.Value
        , compareModified: oUi.chkMod.Value, compareCreated: oUi.chkCre.Value, tolerance: iToleranceMs * 10000
        , includeOnline: oUi.chkOnline.Value
        , content: oUi.chkContent.Value, algorithm: StrReplace(oUi.ddlHash.Text, "-")}   ; "SHA256" / "SHA512" (CNG algorithm ids)
}

; Creates a comparison result record and returns it.
;   oSrcEntry - listing entry ("" for destination-only items); oDstEntry - entry read from the destination
;   ("" when missing); iDstError - Win32 error code reading the destination (0 = none);
;   aNotes - array of notes, each [key, params...] (see fsNoteText).
foNewResult(oSrcEntry, oDstEntry, iDstError, aNotes) => ({src: oSrcEntry, dst: oDstEntry, dstErr: iDstError, notes: aNotes
    , content: "", applyState: "", applyError: "", check: false})

; "2. Compare with destination" button: compares every listing entry with the destination, fills
; the grid live, checks content in a second phase (when enabled) and lists destination-only items
; (when enabled).
fDoCompare(*) {
    if !oApp.list.Length {
        MsgBox(fsLoc("needListing"), fsLoc("appTitle"), "Icon!")
        return
    }
    sDstRoot := fsNormalizeRoot(oUi.edDst.Value, &sErrorText)
    if (sDstRoot = "") {
        MsgBox(sErrorText, fsLoc("appTitle"), "Icon!")
        return
    }
    sSrcRoot := oApp.meta.Get("root", "")
    if (sDstRoot = sSrcRoot && MsgBox(fsLoc("sameAsSource"), fsLoc("appTitle"), "YesNo Icon?") != "Yes")
        return
    oOpts := foGetOptions()
    oApp.dstRoot := sDstRoot, oApp.opts := oOpts, oApp.cancel := false
    sDstLong := fsLongPath(sDstRoot)
    aResults := [], aErrors := [], iCheckedCount := 0
    fClearResults()
    oApp.results := aResults          ; the grid is filled live and can be used right away
    oUi.lv.Opt("+NoSort")            ; no re-sorting during the analysis (row indexes)
    iStartTick := A_TickCount, oApp.lastTick := 0
    aRules := faParseRules(faExclusionLines())
    aCandidates := faFilterList(oApp.list, aRules, oOpts.includeOnline)   ; rules edited after the scan apply too
    iExcludedCount := oApp.lastExcluded
    lSrcReachable := sSrcRoot != "" && DllCall("GetFileAttributesW", "Str", fsApiPath(sSrcRoot), "UInt") != 0xFFFFFFFF
    iContentCount := 0, iHiddenMissing := 0, aPendingContent := []
    fSetBusy(true)
    try {
        for oSrcEntry in aCandidates {
            if (oApp.cancel)
                break
            if (!oOpts.dirs && flIsDirType(oSrcEntry.kind))
                continue
            iCheckedCount++
            oQuery := foQueryEntry(sDstLong "\" oSrcEntry.rel, oOpts.followFile)
            oResult := foNewResult(oSrcEntry, oQuery.exists ? oQuery : "", oQuery.err, faPathNotes(sSrcRoot, sDstRoot, oSrcEntry.rel))
            if (oSrcEntry.note != "")
                oResult.notes.Push(["noteSrc", oSrcEntry.note[1]])
            if (!flIsDirType(oSrcEntry.kind) && flIsOnlineOnly(oSrcEntry.attr))
                oResult.notes.Push(["noteSrcOnline"])
            if (oQuery.exists && oQuery.note != "")
                oResult.notes.Push(["noteDst", oQuery.note[1]])
            if (oQuery.exists && !flIsDirType(oQuery.kind) && flIsOnlineOnly(oQuery.attr))
                oResult.notes.Push(["noteDstOnline"])
            fEvaluate(oResult, oOpts)
            oResult.check := (oResult.cat = "dates")
            ; different dates on same-size files: content is checked in the 2nd phase
            if (oOpts.content && oResult.cat = "dates" && oSrcEntry.kind = "F" && oResult.dst.kind = "F")
                aPendingContent.Push(oResult)
            if (oResult.cat = "missing" && !oOpts.missing)
                iHiddenMissing++   ; counted, but not listed
            else if (oResult.cat != "ok")
                fAddResult(aResults, oResult)
            fShowProgress(fsLoc("comparing", aResults.Length), iCheckedCount, oSrcEntry.rel)
        }
        ; 2nd phase: content check, with "file X of Y" progress
        iTotalBytes := 0
        for oResult in aPendingContent
            iTotalBytes += oResult.src.size
        for iPosition, oResult in aPendingContent {
            if (oApp.cancel)
                break
            oApp.contentProgress := {position: iPosition, total: aPendingContent.Length, totalBytes: iTotalBytes}
            fContentProgress(oResult.src.rel, 0, true)
            if oResult.HasOwnProp("row")
                oUi.lv.Modify(oResult.row, "-Check", fsLoc("stChecking"))
            oResult.content := foCheckContent(oResult.src, oResult.dst, sSrcRoot, lSrcReachable, sDstLong, oOpts)
            iContentCount++
            fEvaluate(oResult, oOpts)   ; continua listado: "dates" ou "content"
            oResult.check := (oResult.cat = "dates")
            fUpdateResultRow(oResult)
        }
        oApp.contentProgress := ""
        if (oOpts.extras && !oApp.cancel) {
            oListedKeys := Map()
            oListedKeys.CaseSense := false
            for oSrcEntry in oApp.list
                oListedKeys[oSrcEntry.rel] := true
            aDstRules := aRules.Clone()
            if flIsVolumeRoot(sDstRoot)   ; volume root as destination: skip system folders
                for oVolumeRule in faParseRules(aVolumeExcludes)
                    aDstRules.Push(oVolumeRule)
            for oDstEntry in faScanTree(sDstRoot, oOpts.followDir, oOpts.followFile, aErrors, fsLoc("scanningExtras"), aDstRules, oOpts.includeOnline) {
                if (oListedKeys.Has(oDstEntry.rel) || (!oOpts.dirs && flIsDirType(oDstEntry.kind)))
                    continue
                oResult := foNewResult("", oDstEntry, 0, faPathNotes("", sDstRoot, oDstEntry.rel))
                fEvaluate(oResult, oOpts)
                fAddResult(aResults, oResult)
            }
        }
    } finally {
        oUi.lv.Opt("-NoSort")
        fSetBusy(false)
    }
    oCategoryCounts := Map()
    for oResult in aResults
        oCategoryCounts[oResult.cat] := oCategoryCounts.Get(oResult.cat, 0) + 1
    fSetStatus(fsLoc("compareDone", oApp.cancel ? fsLoc("canceledTag") : "", aResults.Length, iCheckedCount, iExcludedCount
        , oCategoryCounts.Get("dates", 0), oCategoryCounts.Get("content", 0), oCategoryCounts.Get("size", 0), oCategoryCounts.Get("type", 0)
        , oOpts.missing ? oCategoryCounts.Get("missing", 0) : fsLoc("notListed", iHiddenMissing)
        , oCategoryCounts.Get("extra", 0), oCategoryCounts.Get("error", 0)
        , iContentCount ? fsLoc("contentChecked", iContentCount, lSrcReachable ? "" : fsLoc("sourceUnreachableTag")) : ""
        , fsFormatNumber((A_TickCount - iStartTick) / 1000, 1)))
    fShowErrors(aErrors, fsLoc("errsDest"))
}

; Reads an item's own data from the destination (the last path component is not followed if it is a
; link) and returns an entry plus {exists, err}; err is a Win32 code (0 = none or simply missing).
;   sPathLong - full long path (fsLongPath form); lFollowFile - as in faScanTree.
foQueryEntry(sPathLong, lFollowFile) {
    oFindData := Buffer(592, 0)
    hFindHandle := DllCall("FindFirstFileExW", "Str", sPathLong, "Int", 1, "Ptr", oFindData, "Int", 0, "Ptr", 0, "UInt", 0, "Ptr")
    if (hFindHandle = -1) {
        iLastError := A_LastError
        return {exists: false, err: (iLastError = 2 || iLastError = 3) ? 0 : iLastError}
    }
    DllCall("FindClose", "Ptr", hFindHandle)
    oEntry := foEntryFromFindData(oFindData, "", sPathLong, lFollowFile)
    oEntry.exists := true, oEntry.err := 0
    return oEntry
}

; Classifies a result (ok, dates, content, size, type, missing, extra, error) and builds its status
; and notes texts in the current language; it can run again later (after apply, on language/format
; change).
;   oResult - record from foNewResult; oOpts - foGetOptions output.
fEvaluate(oResult, oOpts) {
    oSrcEntry := oResult.src, oDstEntry := oResult.dst
    aNotes := []
    for aNote in oResult.notes
        aNotes.Push(fsNoteText(aNote))
    aParts := []
    if !oSrcEntry {
        oResult.cat := "extra", aParts.Push(fsLoc("stOnlyDest"))
    } else if (oResult.dstErr) {
        oResult.cat := "error", aParts.Push(fsLoc("stDestError")), aNotes.Push(OSError(oResult.dstErr).Message)
    } else if !oDstEntry {
        oResult.cat := "missing", aParts.Push(fsLoc("stMissing"))
    } else {
        lTypeDiffers := fsCompareClass(oSrcEntry.kind) != fsCompareClass(oDstEntry.kind)
        lSizeDiffers := !lTypeDiffers && !flIsDirType(oSrcEntry.kind) && oSrcEntry.size != oDstEntry.size
        iDeltaModified := oDstEntry.mtime - oSrcEntry.mtime, iDeltaCreated := oDstEntry.ctime - oSrcEntry.ctime
        lModifiedDiffers := oOpts.compareModified && Abs(iDeltaModified) > oOpts.tolerance
        lCreatedDiffers := oOpts.compareCreated && Abs(iDeltaCreated) > oOpts.tolerance
        if (lTypeDiffers)
            aParts.Push(fsLoc("stType"))
        if (lSizeDiffers)   ; exact sizes: small differences can vanish in the multiples
            aParts.Push(fsLoc("stSize")), aNotes.Push(fsLoc("noteSizeBytes", oSrcEntry.size, oDstEntry.size))
        if (lModifiedDiffers)
            aParts.Push(fsLoc("stMod")), aNotes.Push(fsLoc("deltaMod", fsFormatDelta(iDeltaModified)))
        if (lCreatedDiffers)
            aParts.Push(fsLoc("stCre")), aNotes.Push(fsLoc("deltaCre", fsFormatDelta(iDeltaCreated)))
        oResult.cat := lTypeDiffers ? "type" : lSizeDiffers ? "size" : (lModifiedDiffers || lCreatedDiffers) ? "dates" : "ok"
        if (oResult.content) {
            aNotes.Push(fsNoteText(oResult.content.note))
            if (oResult.content.differs && oResult.cat = "dates")   ; dates alone are not enough: the content differs
                oResult.cat := "content", aParts.InsertAt(1, fsLoc("stContent"))
        }
        if !aParts.Length
            aParts.Push(fsLoc("stEqual"))
    }
    sStatusText := fsJoinArray(aParts, ", ")
    switch oResult.applyState {
        case "ok":
            sStatusText := fsLoc("stApplied") (oResult.cat = "ok" ? "" : fsLoc("stStill", sStatusText))
        case "diff":
            sStatusText := fsLoc("stAppliedDiffers", sStatusText), aNotes.Push(fsLoc("noteFsResolution"))
        case "fail":
            sStatusText := fsLoc("stApplyFailed"), aNotes.Push(oResult.applyError)
    }
    oResult.status := sStatusText
    oResult.obs := fsJoinArray(aNotes, "; ")
}

; Returns notes about long paths (over 259 characters) in the source and in the destination.
;   sSrcRoot - source root ("" to skip); sDstRoot - destination root; sRelPath - relative path.
faPathNotes(sSrcRoot, sDstRoot, sRelPath) {
    aNotes := []
    if (sSrcRoot != "" && (iSrcLength := StrLen(sSrcRoot) + 1 + StrLen(sRelPath)) > 259)
        aNotes.Push(["noteLongSrc", iSrcLength])
    if ((iDstLength := StrLen(sDstRoot) + 1 + StrLen(sRelPath)) > 259)
        aNotes.Push(["noteLongDst", iDstLength])
    return aNotes
}

; Appends a result to the list and to the grid right away (live filling).
;   aResults - oApp.results array; oResult - record from foNewResult (already evaluated).
fAddResult(aResults, oResult) {
    aResults.Push(oResult)
    oResult.index := aResults.Length
    oResult.row := oUi.lv.Add(oResult.check ? "Check" : "", faRowFields(oResult)*)
}

; Rewrites the grid row of a result that is already shown (used during the analysis).
;   oResult - record with a "row" property (set by fAddResult).
fUpdateResultRow(oResult) {
    if oResult.HasOwnProp("row")
        oUi.lv.Modify(oResult.row, oResult.check ? "Check" : "-Check", faRowFields(oResult)*)
}

; Returns the column values of a grid row for a result: the 10 visible columns, then the hidden
; result index and the exact source/destination sizes in bytes (-1 = not applicable).
;   oResult - evaluated record.
faRowFields(oResult) {
    oSrcEntry := oResult.src, oDstEntry := oResult.dst
    sRelPath := oSrcEntry ? oSrcEntry.rel : oDstEntry.rel
    if (oSrcEntry && oDstEntry && fsCompareClass(oSrcEntry.kind) != fsCompareClass(oDstEntry.kind))
        sKindText := fsKindName(oSrcEntry.kind) " → " fsKindName(oDstEntry.kind)
    else
        sKindText := fsKindName(oSrcEntry ? oSrcEntry.kind : oDstEntry.kind)
    return [oResult.status, sRelPath, sKindText, fsSizeText(oSrcEntry), fsSizeText(oDstEntry)
        , oSrcEntry ? fsFileTimeToText(oSrcEntry.mtime) : "", oDstEntry ? fsFileTimeToText(oDstEntry.mtime) : ""
        , oSrcEntry ? fsFileTimeToText(oSrcEntry.ctime) : "", oDstEntry ? fsFileTimeToText(oDstEntry.ctime) : ""
        , oResult.obs, oResult.index, fiSizeBytes(oSrcEntry), fiSizeBytes(oDstEntry)]
}

; Grid "ColClick" event: the size columns (4 and 5) sort by the exact bytes kept in hidden columns,
; toggling ascending/descending; other columns use the grid's built-in sorting.
;   oListView - the grid; iColumnNumber - clicked column (1-based).
fOnGridColumnClick(oListView, iColumnNumber) {
    static oDescendingByColumn := Map()
    if (oApp.busy || (iColumnNumber != 4 && iColumnNumber != 5))
        return
    lDescending := !oDescendingByColumn.Get(iColumnNumber, true)   ; primeiro clique: crescente
    oDescendingByColumn[iColumnNumber] := lDescending
    oListView.ModifyCol(iColumnNumber = 4 ? iSrcBytesColumn : iDstBytesColumn, lDescending ? "SortDesc" : "Sort")
}

; "Check dates ≠ only" button: checks only the rows whose only difference is the dates.
fMarkDates(*) {
    oUi.lv.Opt("-Redraw")
    Loop oUi.lv.GetCount()
        oUi.lv.Modify(A_Index, oApp.results[Integer(oUi.lv.GetText(A_Index, iColumnIndex))].cat = "dates" ? "Check" : "-Check")
    oUi.lv.Opt("+Redraw")
}

; ----------------------------------------------------------------------------- content check
; Content check for one file: returns {differs, note} without reading anything when the source is
; unreachable or either side is online-only (avoids downloads); otherwise calls foContentCompare.
;   oSrcEntry/oDstEntry - listing/destination entries; sSrcRoot - source root; lSrcReachable - true when
;   the source root exists; sDstLong - destination root in long form; oOpts - foGetOptions output.
foCheckContent(oSrcEntry, oDstEntry, sSrcRoot, lSrcReachable, sDstLong, oOpts) {
    if !lSrcReachable
        return {differs: false, note: ["ctSrcUnreachable"]}
    if (flIsOnlineOnly(oSrcEntry.attr) || flIsOnlineOnly(oDstEntry.attr))
        return {differs: false, note: ["ctOnline"]}
    return foContentCompare(fsLongPath(sSrcRoot) "\" oSrcEntry.rel, sDstLong "\" oSrcEntry.rel, oOpts.algorithm, oSrcEntry.rel)
}

; Compares the content of two same-size files: first 512 bytes, last 512 bytes and, when equal and
; the file is over 1 KB, a full hash. Returns {differs, note} where note is [key, params...].
;   sSrcPath/sDstPath - full long paths; sAlgorithm - "SHA256" or "SHA512"; sRelPath - shown in progress.
foContentCompare(sSrcPath, sDstPath, sAlgorithm, sRelPath) {
    hSrcHandle := fhOpenForRead(sSrcPath)
    if (hSrcHandle = -1)
        return {differs: false, note: ["ctOpenSrc", OSError(A_LastError).Message]}
    hDstHandle := fhOpenForRead(sDstPath)
    if (hDstHandle = -1) {
        iLastError := A_LastError
        DllCall("CloseHandle", "Ptr", hSrcHandle)
        return {differs: false, note: ["ctOpenDst", OSError(iLastError).Message]}
    }
    try {
        iSrcSize := 0, iDstSize := 0
        DllCall("GetFileSizeEx", "Ptr", hSrcHandle, "Int64*", &iSrcSize), DllCall("GetFileSizeEx", "Ptr", hDstHandle, "Int64*", &iDstSize)
        if (iSrcSize != iDstSize)
            return {differs: true, note: ["ctSizeNow"]}
        if (iSrcSize = 0)
            return {differs: false, note: ["ctEmpty"]}
        iSampleSize := Min(512, iSrcSize)
        oSrcSample := Buffer(512), oDstSample := Buffer(512)
        if (!flReadAt(hSrcHandle, 0, oSrcSample, iSampleSize) || !flReadAt(hDstHandle, 0, oDstSample, iSampleSize))
            return {differs: false, note: ["ctReadFail"]}
        if !flMemoryEqual(oSrcSample, oDstSample, iSampleSize)
            return {differs: true, note: ["ctHead"]}
        if (iSrcSize > 512) {
            iTailOffset := iSrcSize - iSampleSize
            if (!flReadAt(hSrcHandle, iTailOffset, oSrcSample, iSampleSize) || !flReadAt(hDstHandle, iTailOffset, oDstSample, iSampleSize))
                return {differs: false, note: ["ctReadFail"]}
            if !flMemoryEqual(oSrcSample, oDstSample, iSampleSize)
                return {differs: true, note: ["ctTail"]}
        }
        if (iSrcSize <= 1024)   ; start + end already covered the whole file
            return {differs: false, note: ["ctBytes"]}
        sAlgorithmName := RegExReplace(sAlgorithm, "^SHA", "SHA-")
        sSrcHash := fsHashHandle(hSrcHandle, sAlgorithm, sRelPath fsLoc("hashSrcTag"), iSrcSize)
        sDstHash := sSrcHash = "" ? "" : fsHashHandle(hDstHandle, sAlgorithm, sRelPath fsLoc("hashDstTag"), iDstSize)
        if (sSrcHash = "" || sDstHash = "")
            return {differs: false, note: [oApp.cancel ? "ctCanceled" : "ctHashFail"]}
        return sSrcHash = sDstHash ? {differs: false, note: ["ctEqualHash", sAlgorithmName]}
                                 : {differs: true, note: ["ctDiffHash", sAlgorithmName]}
    } finally {
        DllCall("CloseHandle", "Ptr", hSrcHandle), DllCall("CloseHandle", "Ptr", hDstHandle)
    }
}

; Shows content-check progress in the status bar (file X of Y, total size, hash % of the current file).
;   sLabel - current file text; fFilePercent - hash progress 0-100 (0 = not hashing);
;   lForce - true to update even within the 150 ms throttle.
fContentProgress(sLabel, fFilePercent, lForce := false) {
    if (!lForce && A_TickCount - oApp.lastTick < 150)
        return
    oApp.lastTick := A_TickCount
    oProgress := oApp.contentProgress
    sHeader := oProgress ? fsLoc("progContent", oProgress.position, oProgress.total, fsFormatNumber((oProgress.position - 1) * 100 / oProgress.total), fsFormatBytes(oProgress.totalBytes))
                       : fsLoc("progContentShort")
    fSetStatus(sHeader " — " (StrLen(sLabel) > 90 ? "…" SubStr(sLabel, -89) : sLabel) (fFilePercent ? fsLoc("progHash", fsFormatNumber(fFilePercent)) : ""))
}

; Formats a byte count in multiples: binary (KiB, MiB, GiB... base 1024) or SI (kB, MB, GB...
; base 1000) depending on the selector, with about 3 significant digits.
;   iByteCount - integer number of bytes (>= 0).
fsFormatBytes(iByteCount) {
    lUseSI := oApp.unitStyle = "si"
    iBase := lUseSI ? 1000 : 1024
    aUnitNames := lUseSI ? ["B", "kB", "MB", "GB", "TB", "PB", "EB"] : ["B", "KiB", "MiB", "GiB", "TiB", "PiB", "EiB"]
    if (iByteCount < iBase)
        return fsFormatNumber(iByteCount) " B"
    fScaled := iByteCount, iUnitIndex := 1
    while (fScaled >= iBase && iUnitIndex < aUnitNames.Length)
        fScaled /= iBase, iUnitIndex++
    iDecimals := fScaled < 10 ? 2 : fScaled < 100 ? 1 : 0   ; ~3 algarismos significativos
    return fsFormatNumber(fScaled, iDecimals) " " aUnitNames[iUnitIndex]
}

; Formats a number with the given decimals and the selected separators
; (EU/global: 1.234.567,89 - US: 1,234,567.89).
;   fValue - number; iDecimals - digits after the decimal mark (default 0).
fsFormatNumber(fValue, iDecimals := 0) {
    sPlainText := Format("{:." iDecimals "f}", fValue)
    sSignText := ""
    if (SubStr(sPlainText, 1, 1) = "-")
        sSignText := "-", sPlainText := SubStr(sPlainText, 2)
    iPointPosition := InStr(sPlainText, ".")
    sIntegerDigits := iPointPosition ? SubStr(sPlainText, 1, iPointPosition - 1) : sPlainText
    sFractionDigits := iPointPosition ? SubStr(sPlainText, iPointPosition + 1) : ""
    lUseUS := oApp.numberStyle = "us"
    sIntegerDigits := RegExReplace(sIntegerDigits, "\d(?=(\d{3})+$)", "$0" (lUseUS ? "," : "."))
    return sSignText sIntegerDigits (sFractionDigits != "" ? (lUseUS ? "." : ",") sFractionDigits : "")
}

; Opens a file for sequential reading and returns the handle (-1 on failure); BACKUP_SEMANTICS lets
; an administrator read files without ACL access.
;   sPathLong - full long path.
fhOpenForRead(sPathLong) => DllCall("CreateFileW", "Str", sPathLong, "UInt", 0x80000000, "UInt", 7, "Ptr", 0, "UInt", 3
    , "UInt", 0x0A000000, "Ptr", 0, "Ptr")

; Reads a block of bytes at a file position; returns true only if the whole block was read.
;   hFileHandle - handle from fhOpenForRead; iOffset - byte position; oTarget - Buffer that receives the
;   data; iByteCount - number of bytes to read.
flReadAt(hFileHandle, iOffset, oTarget, iByteCount) {
    iBytesRead := 0
    if !DllCall("SetFilePointerEx", "Ptr", hFileHandle, "Int64", iOffset, "Ptr", 0, "UInt", 0)
        return false
    return DllCall("ReadFile", "Ptr", hFileHandle, "Ptr", oTarget, "UInt", iByteCount, "UInt*", &iBytesRead, "Ptr", 0) && iBytesRead = iByteCount
}

; Compares two memory blocks byte by byte; returns true when equal.
;   oFirst/oSecond - Buffers (or pointers); iByteCount - number of bytes to compare.
flMemoryEqual(oFirst, oSecond, iByteCount) => DllCall("ntdll\RtlCompareMemory", "Ptr", oFirst, "Ptr", oSecond, "UPtr", iByteCount, "UPtr") = iByteCount

; Hashes a whole file through CNG/BCrypt with progress and cancel support; returns the hex digest
; or "" on error/cancel.
;   hFileHandle - handle from fhOpenForRead; sAlgorithm - "SHA256" or "SHA512"; sLabel - progress text;
;   iTotalBytes - file size (for the percentage).
fsHashHandle(hFileHandle, sAlgorithm, sLabel, iTotalBytes) {
    static oProviders := Map(), oChunk := Buffer(1024 * 1024)
    if !oProviders.Has(sAlgorithm) {
        hProviderHandle := 0
        if DllCall("bcrypt\BCryptOpenAlgorithmProvider", "Ptr*", &hProviderHandle, "Str", sAlgorithm, "Ptr", 0, "UInt", 0, "UInt")
            return ""
        oProviders[sAlgorithm] := hProviderHandle
    }
    hHashObject := 0
    if DllCall("bcrypt\BCryptCreateHash", "Ptr", oProviders[sAlgorithm], "Ptr*", &hHashObject, "Ptr", 0, "UInt", 0, "Ptr", 0, "UInt", 0, "UInt", 0, "UInt")
        return ""
    sHexDigest := ""
    try {
        if !DllCall("SetFilePointerEx", "Ptr", hFileHandle, "Int64", 0, "Ptr", 0, "UInt", 0)
            return ""
        iBytesDone := 0
        loop {
            if (oApp.cancel)
                return ""
            iBytesRead := 0
            if !DllCall("ReadFile", "Ptr", hFileHandle, "Ptr", oChunk, "UInt", oChunk.Size, "UInt*", &iBytesRead, "Ptr", 0)
                return ""
            if (iBytesRead = 0)
                break
            if DllCall("bcrypt\BCryptHashData", "Ptr", hHashObject, "Ptr", oChunk, "UInt", iBytesRead, "UInt", 0, "UInt")
                return ""
            iBytesDone += iBytesRead
            fContentProgress(sLabel, iTotalBytes ? iBytesDone * 100 / iTotalBytes : 100)
        }
        iDigestLength := sAlgorithm = "SHA512" ? 64 : 32
        oDigest := Buffer(iDigestLength)
        if DllCall("bcrypt\BCryptFinishHash", "Ptr", hHashObject, "Ptr", oDigest, "UInt", iDigestLength, "UInt", 0, "UInt")
            return ""
        loop iDigestLength
            sHexDigest .= Format("{:02x}", NumGet(oDigest, A_Index - 1, "UChar"))
    } finally {
        DllCall("bcrypt\BCryptDestroyHash", "Ptr", hHashObject)
    }
    return sHexDigest
}

; ----------------------------------------------------------------------------- volume / cloud / administrator
; Tells whether file attributes mark an online-only file (OneDrive/Dropbox/Google Drive placeholder).
;   iAttributes - Win32 file attribute bits.
flIsOnlineOnly(iAttributes) => !!(iAttributes & iOnlineMask)

; Tells whether a path is the root of a volume (C:\, D:\ or a volume mounted in a folder).
;   sRoot - folder path (with or without a trailing backslash).
flIsVolumeRoot(sRoot) {
    sRoot := Trim(sRoot)
    if (sRoot = "")
        return false
    oVolumePath := Buffer(2 * 32768, 0)
    sProbe := RegExMatch(sRoot, "^[A-Za-z]:\\?$") ? SubStr(sRoot, 1, 2) "\" : RTrim(sRoot, "\") "\"
    if !DllCall("GetVolumePathNameW", "Str", sProbe, "Ptr", oVolumePath, "UInt", 32768)
        return false
    return RTrim(StrGet(oVolumePath), "\") = RTrim(sProbe, "\")
}

; When the source is a volume root, adds the default exclusions (System Volume Information,
; $RECYCLE.BIN) to the exclusion box if they are missing.
;   sRoot - source folder path as typed.
fEnsureVolumeDefaults(sRoot) {
    if !flIsVolumeRoot(sRoot)
        return
    iAddedCount := 0
    for sDefaultLine in aVolumeExcludes {
        lAlreadyThere := false
        for sExisting in faExclusionLines()
            if (sExisting = sDefaultLine)
                lAlreadyThere := true
        if !lAlreadyThere
            fAddExclusionLine(sDefaultLine), iAddedCount++
    }
    if (iAddedCount)
        fSetStatus(fsLoc("volumeDefaults"))
}

; "Restart as administrator..." button: saves the window state and reopens the script through the UAC
; prompt, passing the paths as /src and /dst.
fRelaunchAdmin(*) {
    sStateFile := A_Temp "\TimestampSync_estado.ini"
    try fSaveState(sStateFile)
    catch as oCaught {
        MsgBox(fsLoc("errSaveState", oCaught.Message), fsLoc("appTitle"), "Iconx")
        return
    }
    ; the folders go on the command line (/src and /dst), as in a normal script call
    sPathArguments := ""
    if (Trim(oUi.edSrc.Value) != "")
        sPathArguments .= ' /src ' fsQuoteArgument(oUi.edSrc.Value)
    if (Trim(oUi.edDst.Value) != "")
        sPathArguments .= ' /dst ' fsQuoteArgument(oUi.edDst.Value)
    sScriptCommand := A_IsCompiled ? fsQuoteArgument(A_ScriptFullPath) : fsQuoteArgument(A_AhkPath) " " fsQuoteArgument(A_ScriptFullPath)
    try Run("*RunAs " sScriptCommand sPathArguments " /restore " fsQuoteArgument(sStateFile))
    catch {
        fSetStatus(fsLoc("elevationCanceled"))
        return
    }
    ExitApp
}

; Quotes one command-line argument; a trailing backslash becomes "\." so it cannot escape the
; closing quote ("C:\" would otherwise arrive as C:").
;   sArgument - raw argument text.
fsQuoteArgument(sArgument) {
    sArgument := Trim(sArgument)
    if (SubStr(sArgument, -1) = "\")
        sArgument .= "."
    return '"' sArgument '"'
}

; Saves the window state (language, formats, exclusions, options and listing) for the elevated
; restart; the source/destination paths travel on the command line instead.
;   sStateFile - INI file to write (the listing goes to a TSV next to it).
fSaveState(sStateFile) {
    try FileDelete(sStateFile)
    IniWrite(oApp.lang, sStateFile, "state", "lang")
    IniWrite(StrReplace(StrReplace(oUi.edExcl.Value, "`r`n", "|"), "`n", "|"), sStateFile, "state", "excl")
    for sControlName in aStateCheckboxes
        IniWrite(oUi.%sControlName%.Value, sStateFile, "state", sControlName)
    IniWrite(oUi.edTol.Value, sStateFile, "state", "tol")
    IniWrite(oUi.ddlHash.Value, sStateFile, "state", "hash")
    IniWrite(oUi.ddlUnits.Value, sStateFile, "state", "units")
    IniWrite(oUi.ddlNumbers.Value, sStateFile, "state", "numbers")
    if (oApp.list.Length) {
        sListingFile := A_Temp "\TimestampSync_estado.tsv"
        fSaveListing(sListingFile, oApp.list, oApp.meta)
        IniWrite(sListingFile, sStateFile, "state", "listing")
    }
}

; Restores the state saved by fSaveState when reopened as administrator, then deletes the temporary files.
;   sStateFile - INI file written by fSaveState.
fRestoreState(sStateFile) {
    if !FileExist(sStateFile)
        return
    sSavedLang := IniRead(sStateFile, "state", "lang", "en")
    oUi.ddlLang.Value := sSavedLang = "pt" ? 2 : 1
    oApp.lang := sSavedLang = "pt" ? "pt" : "en"
    sListingFile := IniRead(sStateFile, "state", "listing", "")
    if (sListingFile != "" && FileExist(sListingFile))
        fLoadListingFile(sListingFile)
    oUi.edExcl.Value := StrReplace(IniRead(sStateFile, "state", "excl", ""), "|", "`r`n")
    for sControlName in aStateCheckboxes
        oUi.%sControlName%.Value := Integer(IniRead(sStateFile, "state", sControlName, oUi.%sControlName%.Value))
    oUi.edTol.Value := IniRead(sStateFile, "state", "tol", "0")
    oUi.ddlHash.Value := Integer(IniRead(sStateFile, "state", "hash", 1))
    oUi.ddlUnits.Value := Integer(IniRead(sStateFile, "state", "units", 1))
    oUi.ddlNumbers.Value := Integer(IniRead(sStateFile, "state", "numbers", 1))
    oApp.unitStyle := oUi.ddlUnits.Value = 2 ? "si" : "binary"
    oApp.numberStyle := oUi.ddlNumbers.Value = 2 ? "us" : "eu"
    fApplyLanguage()
    try FileDelete(sStateFile)
    if (sListingFile != "")
        try FileDelete(sListingFile)
}

; ----------------------------------------------------------------------------- 3. apply
; "3. Apply timestamps to checked" button: writes the chosen dates to the checked destination items
; (files first, then folders), re-reads each item to confirm and updates the grid.
fDoApply(*) {
    if !oApp.results.Length {
        MsgBox(fsLoc("needCompare"), fsLoc("appTitle"), "Icon!")
        return
    }
    lSetModified := oUi.chkMod.Value, lSetCreated := oUi.chkCre.Value
    if !(lSetModified || lSetCreated) {
        MsgBox(fsLoc("needDateKind"), fsLoc("appTitle"), "Icon!")
        return
    }
    aFileItems := [], aDirItems := [], iRow := 0
    while (iRow := oUi.lv.GetNext(iRow, "C")) {
        oResult := oApp.results[Integer(oUi.lv.GetText(iRow, iColumnIndex))]
        if (oResult.src && flIsDirType(oResult.src.kind))
            aDirItems.Push({row: iRow, result: oResult})
        else
            aFileItems.Push({row: iRow, result: oResult})
    }
    iTotalItems := aFileItems.Length + aDirItems.Length
    if !iTotalItems {
        MsgBox(fsLoc("noneChecked"), fsLoc("appTitle"), "Icon!")
        return
    }
    sWhichDates := fsLoc(lSetModified && lSetCreated ? "whatBoth" : lSetModified ? "whatMod" : "whatCre")
    if MsgBox(fsLoc("confirmApply", sWhichDates, iTotalItems, oApp.dstRoot), fsLoc("appTitle"), "YesNo Icon? Default2") != "Yes"
        return
    oOpts := oApp.opts, sDstLong := fsLongPath(oApp.dstRoot)
    iAppliedCount := 0, iStillDifferentCount := 0, iFailedCount := 0, iSkippedCount := 0, iProcessedCount := 0
    oApp.cancel := false, oApp.lastTick := 0
    fSetBusy(true)
    try {
        for aGroup in [aFileItems, aDirItems] {   ; files first, then folders
            if (oApp.cancel)
                break
            for oItem in aGroup {
                if (oApp.cancel)
                    break
                iRow := oItem.row, oResult := oItem.result, iProcessedCount++
                fShowProgress(fsLoc("applying"), iProcessedCount, oResult.src ? oResult.src.rel : "")
                if (!oResult.src || !oResult.dst) {
                    iSkippedCount++
                    oUi.lv.Modify(iRow, "-Check")
                    continue
                }
                sTargetPath := sDstLong "\" oResult.src.rel
                sFailure := fsSetTimes(sTargetPath, oResult.src, lSetCreated, lSetModified)
                if (sFailure != "") {
                    iFailedCount++
                    oResult.applyState := "fail", oResult.applyError := sFailure
                } else {
                    oQuery := foQueryEntry(sTargetPath, oOpts.followFile)
                    oResult.dst := oQuery.exists ? oQuery : "", oResult.dstErr := oQuery.err
                    oResult.applyState := ""
                    fEvaluate(oResult, oOpts)
                    oDstEntry := oResult.dst
                    lModifiedOk := !lSetModified || (oDstEntry && Abs(oDstEntry.mtime - oResult.src.mtime) <= oOpts.tolerance)
                    lCreatedOk := !lSetCreated || (oDstEntry && Abs(oDstEntry.ctime - oResult.src.ctime) <= oOpts.tolerance)
                    if (lModifiedOk && lCreatedOk)
                        iAppliedCount++, oResult.applyState := "ok"
                    else
                        iStillDifferentCount++, oResult.applyState := "diff"
                }
                fEvaluate(oResult, oOpts)
                oResult.check := false
                oUi.lv.Modify(iRow, "-Check", faRowFields(oResult)*)
            }
        }
    } finally {
        fSetBusy(false)
    }
    sSummary := fsLoc("applySummary", oApp.cancel ? fsLoc("canceledTag") : "", iAppliedCount, iStillDifferentCount, iFailedCount, iSkippedCount)
    fSetStatus(sSummary)
    MsgBox(StrReplace(sSummary, "   ", "`n"), fsLoc("appTitle"), iFailedCount ? "Icon!" : "Iconi")
}

; Writes the created/modified dates to the destination item itself; links are changed on the link
; (FILE_FLAG_OPEN_REPARSE_POINT), never on their target. Returns "" or the system error message.
;   sPathLong - full long path; oSrcEntry - listing entry with ctime/mtime (FILETIME integers);
;   lSetCreated/lSetModified - true to write that date.
fsSetTimes(sPathLong, oSrcEntry, lSetCreated, lSetModified) {
    hFileHandle := DllCall("CreateFileW", "Str", sPathLong, "UInt", 0x100, "UInt", 7, "Ptr", 0, "UInt", 3
        , "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return OSError(A_LastError).Message
    oCreatedTime := Buffer(8), oModifiedTime := Buffer(8)
    NumPut("Int64", oSrcEntry.ctime, oCreatedTime), NumPut("Int64", oSrcEntry.mtime, oModifiedTime)
    lSucceeded := DllCall("SetFileTime", "Ptr", hFileHandle, "Ptr", lSetCreated ? oCreatedTime : 0, "Ptr", 0, "Ptr", lSetModified ? oModifiedTime : 0)
    iLastError := A_LastError
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return lSucceeded ? "" : OSError(iLastError).Message
}

; ----------------------------------------------------------------------------- results / context menu
; "Export results..." button: saves the grid rows to a TSV file (visible columns plus exact bytes).
fDoExportResults(*) {
    if !oUi.lv.GetCount() {
        MsgBox(fsLoc("emptyGrid"), fsLoc("appTitle"), "Icon!")
        return
    }
    sTargetFile := FileSelect("S16", fsLoc("resultsFileName") FormatTime(, "yyyyMMdd_HHmmss") ".tsv", fsLoc("exportResultsTitle"), "TSV (*.tsv)")
    if (sTargetFile = "")
        return
    if !RegExMatch(sTargetFile, "\.\w+$")
        sTargetFile .= ".tsv"
    ; visible columns + exact sizes in bytes (hidden columns) at the end
    aExportColumns := []
    Loop aColumnKeys.Length
        aExportColumns.Push(A_Index)
    aExportColumns.Push(iSrcBytesColumn, iDstBytesColumn)
    sExportText := ""
    Loop oUi.lv.GetCount() + 1 {
        iRow := A_Index - 1, sLine := ""   ; row 0 = header
        for iPosition, iColumnNumber in aExportColumns {
            if (iRow = 0 && iColumnNumber > aColumnKeys.Length)
                sCellText := fsLoc(iColumnNumber = iSrcBytesColumn ? "colBytesSrc" : "colBytesDst")
            else
                sCellText := oUi.lv.GetText(iRow, iColumnNumber)
            sLine .= (iPosition > 1 ? "`t" : "") (sCellText = "-1" ? "" : sCellText)
        }
        sExportText .= sLine "`n"
    }
    try {
        hOutFile := FileOpen(sTargetFile, "w`n", "UTF-8")
        hOutFile.Write(sExportText), hOutFile.Close()
        fSetStatus(fsLoc("resultsExported", sTargetFile))
    } catch as oCaught
        MsgBox(fsLoc("errExport", oCaught.Message), fsLoc("appTitle"), "Iconx")
}

; Grid context menu: copy paths and show the item in Explorer (source/destination).
;   oListView - the grid; iRow - clicked row (0 = none); lIsRightClick - unused; iPosX/iPosY - menu position.
fResultContextMenu(oListView, iRow, lIsRightClick, iPosX, iPosY) {
    if !iRow
        return
    oResult := oApp.results[Integer(oListView.GetText(iRow, iColumnIndex))]
    sRelPath := oResult.src ? oResult.src.rel : oResult.dst.rel
    oContextMenu := Menu()
    oContextMenu.Add(fsLoc("menuCopyRel"), (*) => A_Clipboard := sRelPath)
    oContextMenu.Add(fsLoc("menuCopyDst"), (*) => A_Clipboard := oApp.dstRoot "\" sRelPath)
    oContextMenu.Add()
    oContextMenu.Add(fsLoc("menuShowDst"), (*) => fShowInExplorer(oApp.dstRoot "\" sRelPath))
    if oApp.meta.Has("root")
        oContextMenu.Add(fsLoc("menuShowSrc"), (*) => fShowInExplorer(oApp.meta["root"] "\" sRelPath))
    oContextMenu.Show(iPosX, iPosY)
}

; Opens Explorer with the item selected (or the closest existing parent folder).
;   sPath - full path (normal form, no \\?\ prefix).
fShowInExplorer(sPath) {
    ; walks up to the first existing level
    while (sPath != "" && DllCall("GetFileAttributesW", "Str", fsApiPath(sPath), "UInt") = 0xFFFFFFFF) {
        sParentPath := RegExReplace(sPath, "\\[^\\]*$")
        if (sParentPath = sPath)
            return
        sPath := sParentPath
    }
    if (StrLen(sPath) > 259) {
        A_Clipboard := sPath
        MsgBox(fsLoc("pathTooLongExplorer", StrLen(sPath)), fsLoc("appTitle"), "Icon!")
        return
    }
    Run('explorer.exe /select,"' sPath '"')
}

; ----------------------------------------------------------------------------- path / Win32 utilities
; Normalizes and validates a root folder: full path, no trailing backslash, existing folder, within
; the ~32,767-character limit. Returns the path, or "" with the reason in errorText.
;   sPath - folder as typed (relative, \\?\ and / forms accepted); sErrorText - output: error message.
fsNormalizeRoot(sPath, &sErrorText) {
    sErrorText := ""
    sPath := Trim(sPath, " `t`"")
    if (sPath = "") {
        sErrorText := fsLoc("errEnterFolder")
        return ""
    }
    if (SubStr(sPath, 1, 8) = "\\?\UNC\")
        sPath := "\\" SubStr(sPath, 9)
    else if (SubStr(sPath, 1, 4) = "\\?\")
        sPath := SubStr(sPath, 5)
    sPath := StrReplace(sPath, "/", "\")
    iRequired := DllCall("GetFullPathNameW", "Str", sPath, "UInt", 0, "Ptr", 0, "Ptr", 0, "UInt")
    if !iRequired {
        sErrorText := fsLoc("errInvalidPath", sPath, OSError(A_LastError).Message)
        return ""
    }
    oFullBuffer := Buffer(iRequired * 2 + 2, 0)
    DllCall("GetFullPathNameW", "Str", sPath, "UInt", iRequired + 1, "Ptr", oFullBuffer, "Ptr", 0, "UInt")
    sFullPath := RTrim(StrGet(oFullBuffer), "\")
    if (StrLen(sFullPath) > 32000) {
        sErrorText := fsLoc("errPathLimit")
        return ""
    }
    iAttributes := DllCall("GetFileAttributesW", "Str", fsApiPath(sFullPath), "UInt")
    if (iAttributes = 0xFFFFFFFF) {
        sErrorText := fsLoc("errFolderNotFound", sFullPath, OSError(A_LastError).Message)
        return ""
    }
    if !(iAttributes & 0x10) {
        sErrorText := fsLoc("errNotFolder", sFullPath)
        return ""
    }
    return sFullPath
}

; Converts a path to its long form: "C:\x" -> "\\?\C:\x", "\\server\share\x" -> "\\?\UNC\server\share\x".
;   sPath - full path without the \\?\ prefix.
fsLongPath(sPath) => SubStr(sPath, 1, 2) = "\\" ? "\\?\UNC\" SubStr(sPath, 3) : "\\?\" sPath

; Long form for calls on the item itself (drive/share roots need a trailing backslash).
;   sPath - full path without the \\?\ prefix.
fsApiPath(sPath) {
    sLongForm := fsLongPath(sPath)
    if (RegExMatch(sPath, "^[A-Za-z]:$") || RegExMatch(sPath, "^\\\\[^\\]+\\[^\\]+$"))
        sLongForm .= "\"
    return sLongForm
}

; Returns the object identity "volume-fileindex" following links, or "" if unreachable; used to
; detect link cycles.
;   sPathLong - full long path.
fsGetObjectId(sPathLong) {
    hFileHandle := DllCall("CreateFileW", "Str", sPathLong, "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02000000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return ""
    oFileInfo := Buffer(52, 0)  ; BY_HANDLE_FILE_INFORMATION
    lSucceeded := DllCall("GetFileInformationByHandle", "Ptr", hFileHandle, "Ptr", oFileInfo)
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return lSucceeded ? Format("{:08X}-{:08X}{:08X}", NumGet(oFileInfo, 28, "UInt"), NumGet(oFileInfo, 44, "UInt"), NumGet(oFileInfo, 48, "UInt")) : ""
}

; Returns the size of the file a symlink points to, or -1 when the target is unreachable/broken.
;   sPathLong - full long path of the link.
fiTargetSize(sPathLong) {
    hFileHandle := DllCall("CreateFileW", "Str", sPathLong, "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02000000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return -1
    iByteCount := 0
    lSucceeded := DllCall("GetFileSizeEx", "Ptr", hFileHandle, "Int64*", &iByteCount)
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return lSucceeded ? iByteCount : -1
}

; Enables a privilege in the process token; only works when running as administrator.
;   sPrivilegeName - e.g. "SeBackupPrivilege". Returns true on success.
flEnablePrivilege(sPrivilegeName) {
    hTokenHandle := 0
    if !DllCall("Advapi32\OpenProcessToken", "Ptr", DllCall("GetCurrentProcess", "Ptr"), "UInt", 0x28, "Ptr*", &hTokenHandle)
        return false
    oLuid := Buffer(8, 0), lSucceeded := false
    if DllCall("Advapi32\LookupPrivilegeValueW", "Ptr", 0, "Str", sPrivilegeName, "Ptr", oLuid) {
        oTokenPrivileges := Buffer(16, 0)  ; TOKEN_PRIVILEGES with 1 entry
        NumPut("UInt", 1, oTokenPrivileges, 0), NumPut("Int64", NumGet(oLuid, 0, "Int64"), oTokenPrivileges, 4), NumPut("UInt", 2, oTokenPrivileges, 12)
        DllCall("Advapi32\AdjustTokenPrivileges", "Ptr", hTokenHandle, "Int", 0, "Ptr", oTokenPrivileges, "UInt", 0, "Ptr", 0, "Ptr", 0)
        lSucceeded := (A_LastError = 0)
    }
    DllCall("CloseHandle", "Ptr", hTokenHandle)
    return lSucceeded
}

; Converts a FILETIME (UTC) to local time text "yyyy-mm-dd hh:mm:ss.fffffff", using the daylight
; saving rules of that date.
;   dFileTime - 64-bit integer (100 ns units since 1601-01-01 UTC); <= 0 returns "".
fsFileTimeToText(dFileTime) {
    if (dFileTime <= 0)
        return ""
    oFileTimeBuffer := Buffer(8), oSystemTime := Buffer(16), oLocalTime := Buffer(16)
    NumPut("Int64", dFileTime, oFileTimeBuffer)
    if !DllCall("FileTimeToSystemTime", "Ptr", oFileTimeBuffer, "Ptr", oSystemTime)
        return "?"
    if !DllCall("SystemTimeToTzSpecificLocalTime", "Ptr", 0, "Ptr", oSystemTime, "Ptr", oLocalTime)
        oLocalTime := oSystemTime
    return Format("{:04}-{:02}-{:02} {:02}:{:02}:{:02}.{:07}"
        , NumGet(oLocalTime, 0, "UShort"), NumGet(oLocalTime, 2, "UShort"), NumGet(oLocalTime, 6, "UShort")
        , NumGet(oLocalTime, 8, "UShort"), NumGet(oLocalTime, 10, "UShort"), NumGet(oLocalTime, 12, "UShort"), Mod(dFileTime, 10000000))
}

; Formats a time difference as signed seconds, hours or days with the selected number format.
;   iDelta100ns - difference in 100 ns units (destination - source).
fsFormatDelta(iDelta100ns) {
    fSeconds := iDelta100ns / 10000000
    fMagnitude := Abs(fSeconds)
    sSignText := fSeconds >= 0 ? "+" : ""
    if (fMagnitude >= 86400)
        return sSignText fsFormatNumber(fSeconds / 86400, 2) " d"
    if (fMagnitude >= 3600)
        return sSignText fsFormatNumber(fSeconds / 3600, 2) " h"
    return sSignText fsFormatNumber(fSeconds, 3) " s"
}

; Tells whether an entry kind is a folder (plain folder, junction or folder symlink).
;   sKind - "F", "D", "LF", "LD" or "J".
flIsDirType(sKind) => (sKind = "D" || sKind = "J" || sKind = "LD")

; Groups junctions and folder symlinks into one class when comparing kinds.
;   sKind - "F", "D", "LF", "LD" or "J".
fsCompareClass(sKind) => (sKind = "J" || sKind = "LD") ? "LD" : sKind

; Returns the display name of an entry kind in the current language.
;   sKind - "F", "D", "LF", "LD" or "J".
fsKindName(sKind) => sKind = "F" ? fsLoc("kindFile") : sKind = "D" ? fsLoc("kindDir") : sKind = "LF" ? fsLoc("kindFileLink")
    : sKind = "LD" ? fsLoc("kindDirLink") : sKind = "J" ? fsLoc("kindJunction") : sKind

; Returns the size shown in the grid, in multiples ("" for folders and absent items, "?" if unknown).
;   oEntry - listing/destination entry or "".
fsSizeText(oEntry) => !oEntry || flIsDirType(oEntry.kind) ? "" : oEntry.size < 0 ? "?" : fsFormatBytes(oEntry.size)

; Returns the exact size in bytes for the hidden sort/export columns (-1 when not applicable).
;   oEntry - listing/destination entry or "".
fiSizeBytes(oEntry) => !oEntry || flIsDirType(oEntry.kind) ? -1 : oEntry.size

; Joins the items of an array with a separator and returns the text.
;   aItems - array of values; sSeparator - text placed between items.
fsJoinArray(aItems, sSeparator) {
    sJoined := ""
    for vItem in aItems
        sJoined .= (A_Index > 1 ? sSeparator : "") vItem
    return sJoined
}
