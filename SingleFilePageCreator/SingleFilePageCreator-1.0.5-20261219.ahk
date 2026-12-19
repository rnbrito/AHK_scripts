#Requires AutoHotkey v2.0
#SingleInstance Force
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon SingleFilePageCreator.ico
; =============================================================================
;  SingleFilePageCreator — turns an HTML page and the local files it uses
;  (stylesheets, scripts, images, fonts, media) into one self-contained file,
;  <name>_AIO.html (AIO = all in one), so the page works without its
;  "_files" folder.
;
;  Version 1.0.5 — 2026-12-19
;    1.0.5: the window repaints itself (frame and every control) a moment
;           after each resize, maximize or restore, and once after it first
;           shows: buttons and labels no longer keep leftover fragments of
;           what was there before (seen mostly over Remote Desktop). Only
;           this window is repainted, never the whole screen.
;    1.0.4: always compiled on the AutoHotkey v2 Unicode 64-bit base:
;           ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;           own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;           default base can stay on a v1 base for v1 scripts; no need to
;           change it in the Ahk2Exe window before compiling this one.
;    1.0.3: the version in the status bar showed only "1.": the size grip
;           covered the end of the right-aligned text. The status bar now has
;           three parts: messages, the version (whole, right-aligned) and an
;           empty part under the size grip.
;    1.0.2: own icon, SingleFilePageCreator.ico (pages merged into one page
;           with </>): window icon when the .ico is next to the script,
;           embedded by Ahk2Exe when compiling (;@Ahk2Exe-SetMainIcon); drawn
;           by archive/make_icon.py. Script version (number only) right-aligned
;           in the status bar: over it, a tooltip with name, version and date;
;           a click on it copies that text (only over the text, never over
;           the size grip). The language selector moved to the bottom-right
;           corner, above the status bar.
;    1.0.1: pages, references and file texts that start with a character such
;           as the fullwidth "＜" (U+FC00-U+FFFF) or end with one in
;           U+F800-U+FBFF no longer stop Scan or Create with "PCRE execution
;           error -10" (an AutoHotkey bug: its PCRE checks the first and last
;           character of the text with the wrong mask). Texts are wrapped in
;           Chr(1) marks or spaces before RegEx (see fsRegExMarks).
;    1.0.0: first version.
;
;  How to use:
;    * Choose the HTML file with "…", type its path, or drop it on the window
;      (dropping several files creates one _AIO file for each, in one go).
;      The file can also be given on the command line.
;    * "Scan" lists every file the page refers to: type, path, who refers to
;      it (the page or a stylesheet), size and what will happen to it. Uncheck
;      a file to leave it outside (for example a large video); the reference
;      stays exactly as it was.
;    * "Create _AIO" writes <name>_AIO.<ext> next to the original and shows a
;      report: embedded files, files not found, external references, and the
;      sizes before and after. The original is never changed; an existing
;      _AIO file is replaced only after you confirm.
;    * Options (remembered in SingleFilePageCreator.ini next to the script,
;      with the last file and the language):
;        - Keep the original's modification date on the _AIO file.
;        - Readable loader: the loader at the top of the file is written
;          indented and with comments instead of on one line.
;        - Compress files when it makes them smaller: binary files that are
;          not compressed already (SVG, BMP, ICO, TTF, OTF...) are stored with
;          deflate. Windows PowerShell does the compression (it comes with
;          Windows); when it is not available the files are stored as they
;          are. Images such as PNG, JPEG, GIF and WebP, WOFF fonts and media
;          are compressed already and are never deflated.
;
;  Which references are embedded:
;    * Only relative paths, at any depth: logo.png, ./img/logo.png,
;      assets/top.png, ../../x.css. A path starting with "/" is read from the
;      HTML file's folder (pages saved from a browser use it that way).
;      ?query is ignored, #fragment is kept, %20 and the like are decoded.
;    * http(s)://, //host, file://, C:\..., data:, blob: and #anchors are
;      never touched. External ones are listed in the report.
;    * A file that does not exist (or cannot be read) is skipped: its
;      reference stays exactly as it was and the report lists it.
;    * Page: img src/srcset (and data-src/data-srcset used by lazy loading),
;      picture/video/audio source, video poster, audio and track src,
;      input type=image, link rel=stylesheet and the icon links, script src,
;      SVG image href, the old "background" attribute, style="... url()"
;      and url()/@import inside <style> blocks.
;    * Stylesheets: url() and @import, relative to the stylesheet's own
;      folder, so imported stylesheets, fonts and background images are
;      embedded too. A stylesheet that imports itself (directly or not) is
;      reported and that import is left as it was.
;    * Links to other pages (<a href>), iframes and anything a script loads
;      by itself at run time (fetch, XMLHttpRequest, import() of modules) are
;      not embedded: the script cannot know them in advance.
;
;  How the _AIO file is built ("bootloader"):
;    1. A short top: <html><head><meta charset="utf-8"> and the loader script.
;       No doctype of its own: the original page brings its own doctype,
;       charset and mode when it is read again (step 4). The _AIO file is
;       always saved as UTF-8 so every embedded text keeps its characters;
;       the page's own charset declaration stays in its text, unchanged.
;    2. The original page in a <script type="application/x-inn-html"> block,
;       as it was, except that each embedded reference is replaced by a
;       marker such as inn:img/logo.png. Above every changed line there is a
;       note <!--inn original: <the line as it was> :inn--> for whoever reads
;       or edits the file (lines longer than 1000 characters get a note with
;       only the changed tags).
;    3. One block per embedded file, in the order the page first refers to
;       them, identified by the attribute data-inn="<path>" (never by id, so
;       the page's own ids are untouched): stylesheets (x-inn-css), scripts
;       (x-inn-js) and subtitles (x-inn-text) as plain text, the others
;       (x-inn-img, x-inn-font, x-inn-media, x-inn-bin) in base64, deflated
;       when that is smaller (data-z).
;    4. When the file is opened, the loader builds a blob: URL for every
;       file (a stylesheet first gets its own markers replaced), puts these
;       URLs in place of the markers, removes the notes, and gives the page
;       to the browser with document.open(), write() and close(). The browser
;       then reads the original page again from the start, as if it came
;       from disk: scripts run in their places and order, DOMContentLoaded,
;       load, document.write and document.currentScript work as usual, and
;       stylesheets load in the head as usual. Nothing of the page is
;       intercepted or overridden. The resulting document has no loader, no
;       base64 and no inn markers: only the original page with blob: URLs.
;    * Inside the blocks, the "<" of "</script" and "<!--" is written as
;      %inn% so no block can close early; the loader gives it back, so the
;      page is restored character for character.
;    * "inn" is only the first choice: if the page or one of its files
;      already contains a text that would be taken for a marker, the script
;      uses inn1, inn2... for that file.
;    * Browsers: any current one. Deflated files need DecompressionStream
;      (Chrome/Edge 80+, Firefox 113+, Safari 16.4+).
; =============================================================================

; ---------------------------------------------------------------------------
;  Settings
; ---------------------------------------------------------------------------
sAppName := "SingleFilePageCreator"
sAppVersion := "1.0.5"            ; keep in step with the "Version" line of the header
sAppDate := "2026-12-19"
sOutSuffix := "_AIO"               ; added to the name of the created file
sMarkBase := "inn"                 ; first choice for the marker base
iNoteMaxLine := 1000               ; longer lines get a note with only the changed tags
iDeflateMinSize := 256             ; smaller files are not worth deflating
; Formats that are compressed already: never deflated.
sNoDeflateExt := "|png|apng|jpg|jpeg|jfif|gif|webp|avif|woff|woff2|mp3|mp4|m4a|m4v|webm|ogg|ogv|oga|opus|flac|mov|zip|gz|br|7z|rar|"

; MIME type of each extension (used for the blob: URLs).
oMimeTypes := Map(
    "png", "image/png", "apng", "image/apng", "jpg", "image/jpeg", "jpeg", "image/jpeg",
    "jfif", "image/jpeg", "gif", "image/gif", "webp", "image/webp", "avif", "image/avif",
    "svg", "image/svg+xml", "ico", "image/x-icon", "cur", "image/x-icon", "bmp", "image/bmp",
    "tif", "image/tiff", "tiff", "image/tiff",
    "woff", "font/woff", "woff2", "font/woff2", "ttf", "font/ttf", "otf", "font/otf",
    "eot", "application/vnd.ms-fontobject",
    "mp4", "video/mp4", "m4v", "video/mp4", "webm", "video/webm", "ogv", "video/ogg",
    "mov", "video/quicktime", "mp3", "audio/mpeg", "m4a", "audio/mp4", "wav", "audio/wav",
    "oga", "audio/ogg", "ogg", "audio/ogg", "opus", "audio/ogg", "flac", "audio/flac",
    "vtt", "text/vtt", "css", "text/css", "js", "text/javascript", "mjs", "text/javascript",
    "json", "application/json", "pdf", "application/pdf"
)

; The loader written at the top of every _AIO file. "Readable loader" writes it
; as it is here; otherwise comment lines are dropped and the rest is joined in
; one line (every statement ends with ";" or a brace, so joining is safe).
; Keep it free of double quotes, backticks, "</script", "<!--" and "-->".
sLoaderSource := "
(
// SingleFilePageCreator loader: rebuilds the original page from the blocks
// below and hands it to the browser, which reads it again as if from disk.
(function () {
    // Base of the markers; the script picks another one when the page uses it.
    var sBase = 'inn';
    var oDoc = document;
    // Stands for the less-than sign that starts a closing script tag or an HTML
    // comment inside the blocks (stored like this so the blocks stay closed).
    var sLt = '%' + sBase + '%';
    var sKindPrefix = 'application/x-' + sBase + '-';
    var oBlocks = {};
    var oPromises = {};
    var oUrls = {};
    var reMark = /[^\s\S]/g;

    // Returns the text of a block, without the line breaks added around it
    // and with every less-than sign given back.
    function fsBlockText(oBlock) {
        var sText = oBlock.textContent.replace(/^\n/, '').replace(/\n$/, '');
        return sText.split(sLt).join('<');
    }

    // Escapes a text for use inside a regular expression.
    function fsRe(sText) {
        return sText.replace(/[\\^$.*+?()[\]{}|\/]/g, '\\$&');
    }

    // Decodes base64 to bytes.
    function faBytes(sBase64) {
        var sBinary = atob(sBase64.replace(/\s+/g, ''));
        var aBytes = new Uint8Array(sBinary.length);
        for (var i = 0; i < sBinary.length; i++) {
            aBytes[i] = sBinary.charCodeAt(i);
        }
        return aBytes;
    }

    // Returns a promise of the blob: URL of one embedded file (made only once).
    function fpUrl(sKey) {
        if (!oPromises[sKey]) {
            oPromises[sKey] = fpMake(oBlocks[sKey]).then(function (sUrl) {
                oUrls[sKey] = sUrl;
                return sUrl;
            });
        }
        return oPromises[sKey];
    }

    // Builds the blob: URL of a block. A stylesheet gets its own markers
    // replaced first; a compressed file is inflated first.
    function fpMake(oBlock) {
        var sKind = oBlock.type.slice(sKindPrefix.length);
        var sMime = oBlock.getAttribute('data-mime') || '';
        var fsBlobUrl = function (xData) {
            return URL.createObjectURL(new Blob([xData], {type: sMime}));
        };
        if (sKind === 'css') {
            return fpReplace(fsBlockText(oBlock)).then(fsBlobUrl);
        }
        if (sKind === 'js' || sKind === 'text') {
            return Promise.resolve(fsBlobUrl(fsBlockText(oBlock)));
        }
        var aBytes = faBytes(oBlock.textContent);
        if (oBlock.hasAttribute('data-z')) {
            var oStream = new Blob([aBytes]).stream().pipeThrough(new DecompressionStream('deflate-raw'));
            return new Response(oStream).blob().then(fsBlobUrl);
        }
        return Promise.resolve(fsBlobUrl(aBytes));
    }

    // Replaces every marker of a text with the blob: URL of its file.
    function fpReplace(sText) {
        var aWait = [];
        sText.replace(reMark, function (sAll, sKey) {
            aWait.push(fpUrl(sKey));
            return sAll;
        });
        return Promise.all(aWait).then(function () {
            return sText.replace(reMark, function (sAll, sKey) {
                return oUrls[sKey];
            });
        });
    }

    // Shows why the page could not be rebuilt.
    function fShowError(oError) {
        var oNote = oDoc.createElement('pre');
        var oParent = oDoc.body || oDoc.documentElement;
        oNote.textContent = 'SingleFilePageCreator: the page could not be rebuilt.\n' + oError;
        oParent.appendChild(oNote);
    }

    // Reads the blocks, builds every blob: URL and writes the original page.
    function fStart() {
        var oPage = null;
        var aKeys = [];
        var aList = oDoc.scripts;
        for (var i = 0; i < aList.length; i++) {
            if (aList[i].type.indexOf(sKindPrefix) !== 0) {
                continue;
            }
            if (aList[i].type === sKindPrefix + 'html') {
                oPage = aList[i];
            } else {
                var sKey = aList[i].getAttribute('data-' + sBase);
                oBlocks[sKey] = aList[i];
                aKeys.push(sKey);
            }
        }
        // Longest names first, so a.png never cuts a.png.svg short.
        aKeys.sort(function (sA, sB) {
            return sB.length - sA.length;
        });
        if (aKeys.length) {
            reMark = new RegExp(fsRe(sBase + ':') + '(' + aKeys.map(fsRe).join('|') + ')', 'g');
        }
        // The original-line notes are only for whoever reads the file: removed here.
        var reNote = new RegExp('<!' + '--' + fsRe(sBase) + ' original: [\\s\\S]*? :' + fsRe(sBase) + '--' + '>\\n?', 'g');
        var sPage = oPage.textContent.replace(/^\n/, '').replace(/\n$/, '').replace(reNote, '');
        fpReplace(sPage.split(sLt).join('<')).then(function (sHtml) {
            oDoc.open();
            oDoc.write(sHtml);
            oDoc.close();
        }).catch(fShowError);
    }

    oDoc.addEventListener('DOMContentLoaded', function () {
        try {
            fStart();
        } catch (oError) {
            fShowError(oError);
        }
    });
})();
)"

; PowerShell script that deflates files (raw deflate, the format of the
; browser's DecompressionStream('deflate-raw')). Argument: a UTF-8 list with
; one "<source>`t<target>" pair per line.
sDeflateScript := "
(
param([string]$ListPath)
foreach ($Line in [IO.File]::ReadAllLines($ListPath, [Text.Encoding]::UTF8)) {
    $Pair = $Line.Split([char]9)
    if ($Pair.Length -lt 2) { continue }
    try {
        $Data = [IO.File]::ReadAllBytes($Pair[0])
        $Memory = New-Object IO.MemoryStream
        $Zip = New-Object IO.Compression.DeflateStream($Memory, [IO.Compression.CompressionLevel]::Optimal)
        $Zip.Write($Data, 0, $Data.Length)
        $Zip.Close()
        [IO.File]::WriteAllBytes($Pair[1], $Memory.ToArray())
    } catch { }
}
)"

; ---------------------------------------------------------------------------
;  Texts (English, Portuguese)
; ---------------------------------------------------------------------------
oStrings := Map(
    "appTitle", ["Single File Page Creator " sAppVersion, "Criador de Página em Arquivo Único " sAppVersion],
    "lblFile", ["HTML file:", "Arquivo HTML:"],
    "btnScan", ["Scan", "Analisar"],
    "versionCopied", ["copied", "copiado"],
    "chkKeepDate", ["Keep the original's modification date on the _AIO file", "Manter a data de modificação do original no arquivo _AIO"],
    "chkReadable", ["Readable loader (indented, with comments)", "Loader legível (indentado, com comentários)"],
    "chkDeflate", ["Compress files when it makes them smaller (deflate)", "Compactar arquivos quando ficarem menores (deflate)"],
    "btnCreate", ["Create _AIO", "Criar _AIO"],
    "btnOpen", ["Open _AIO", "Abrir _AIO"],
    "hint", ["Drop one or more HTML files here. Uncheck a file to leave it outside.", "Arraste um ou mais arquivos HTML para cá. Desmarque um arquivo para deixá-lo de fora."],
    "colType", ["Type", "Tipo"],
    "colFile", ["File", "Arquivo"],
    "colWhere", ["Referenced by", "Referenciado por"],
    "colSize", ["Size", "Tamanho"],
    "colStatus", ["Status", "Situação"],
    "kind_css", ["Stylesheet", "Folha de estilo"],
    "kind_js", ["Script", "Script"],
    "kind_img", ["Image", "Imagem"],
    "kind_font", ["Font", "Fonte"],
    "kind_media", ["Media", "Mídia"],
    "kind_text", ["Text", "Texto"],
    "kind_bin", ["File", "Arquivo"],
    "st_embed", ["embed", "embutir"],
    "st_excluded", ["unchecked: left as is", "desmarcado: fica como está"],
    "st_missing", ["not found: left as is", "não encontrado: fica como está"],
    "st_external", ["external: left as is", "externo: fica como está"],
    "st_cycle", ["imports itself: left as is", "importa a si mesmo: fica como está"],
    "wherePage", ["page", "página"],
    "sbReady", ["Choose or drop an HTML file.", "Escolha ou arraste um arquivo HTML."],
    "sbScan", ["{1} file(s) to embed ({2}); {3} not found; {4} external; {5} unchecked.", "{1} arquivo(s) a embutir ({2}); {3} não encontrado(s); {4} externo(s); {5} desmarcado(s)."],
    "sbCompress", ["Compressing {1} file(s)…", "Compactando {1} arquivo(s)…"],
    "sbBuilding", ["Creating {1}…", "Criando {1}…"],
    "sbCreated", ["Created {1} ({2}).", "Criado {1} ({2})."],
    "errNoFile", ["Choose an existing HTML file.", "Escolha um arquivo HTML existente."],
    "errRead", ["Could not read {1}:`n{2}", "Não foi possível ler {1}:`n{2}"],
    "errWrite", ["Could not write {1}:`n{2}", "Não foi possível gravar {1}:`n{2}"],
    "askOverwrite", ["{1} already exists.`n`nReplace it?", "{1} já existe.`n`nSubstituir?"],
    "askAio", ["{1} is already an _AIO file.`n`nCreate another one from it anyway?", "{1} já é um arquivo _AIO.`n`nCriar outro a partir dele mesmo assim?"],
    "pickTitle", ["Choose an HTML file", "Escolha um arquivo HTML"],
    "pickFilter", ["HTML (*.html; *.htm; *.xhtml; *.shtml)", "HTML (*.html; *.htm; *.xhtml; *.shtml)"],
    "repTitle", ["_AIO created", "_AIO criado"],
    "repMain", ["Created:`n{1}`n`nOriginal HTML: {2}`n_AIO file: {3}`nEmbedded files: {4} ({5})", "Criado:`n{1}`n`nHTML original: {2}`nArquivo _AIO: {3}`nArquivos embutidos: {4} ({5})"],
    "repZipped", ["`nCompressed with deflate: {1}", "`nCompactados com deflate: {1}"],
    "repZipFailed", ["`nPowerShell could not compress; the files were stored uncompressed.", "`nO PowerShell não conseguiu compactar; os arquivos foram gravados sem compactação."],
    "repBase", ["`nMarker base: {1} (the page already contains inn markers)", "`nBase das marcas: {1} (a página já contém marcas inn)"],
    "repMissing", ["`n`nNot found, left as they were ({1}):`n{2}", "`n`nNão encontrados, ficaram como estavam ({1}):`n{2}"],
    "repCycle", ["`n`nStylesheets that import themselves, left as they were ({1}):`n{2}", "`n`nFolhas de estilo que importam a si mesmas, ficaram como estavam ({1}):`n{2}"],
    "repExternal", ["`n`nExternal references, left as they were: {1}", "`n`nReferências externas, ficaram como estavam: {1}"],
    "repExcluded", ["`n`nUnchecked by you, left as they were: {1}", "`n`nDesmarcados por você, ficaram como estavam: {1}"],
    "repMore", ["  … and {1} more", "  … e mais {1}"],
    "batchTitle", ["_AIO files", "Arquivos _AIO"],
    "batchLine", ["{1}: {2} embedded, {3} not found", "{1}: {2} embutido(s), {3} não encontrado(s)"],
    "batchSkipped", ["{1}: skipped", "{1}: pulado"],
    "batchFailed", ["{1}: error: {2}", "{1}: erro: {2}"],
    "batchDone", ["{1} _AIO file(s) created.`n`n{2}", "{1} arquivo(s) _AIO criado(s).`n`n{2}"]
)

; ---------------------------------------------------------------------------
;  Page scan: finds the references of a page and of its stylesheets
; ---------------------------------------------------------------------------

; Reads an HTML file and everything it refers to. Nothing is written.
; After construction:
;   sText   - the page text (decoded).
;   aEdits  - changes for the page text, in order: {iPos, iLen, sKey, sHash, sOld}.
;   aOrder  - files to embed, in order of first reference:
;             {sKey, sFull, sKind, sMime, iSize, sText, aEdits}.
;   aRows   - one row per referenced file, for the list and the report:
;             {sKind, sRef, sWhere, iSize, sStatus, sFull}.
class CPageScan {
    ; psHtmlPath - the HTML file.
    ; poExcluded - Map(full path -> true) of the files the user unchecked.
    __New(psHtmlPath, poExcluded) {
        this.sHtmlPath := psHtmlPath
        this.sHtmlDir := fsDirOf(psHtmlPath)
        this.oExcluded := poExcluded
        this.oRes := foNewMap()
        this.oRowSeen := foNewMap()
        this.aOrder := []
        this.aRows := []
        this.aEdits := []
        this.sCharset := ""
        this.sText := fsReadText(psHtmlPath, "html", &sCharset)
        this.sCharset := sCharset
        this.fScanHtml()
    }

    ; Walks the page: tags, their attributes and the contents of <style>.
    ; Comments and the contents of script, textarea, title... are skipped.
    fScanHtml() {
        sText := this.sText
        sMarked := fsRegExMarks(sText)   ; RegEx positions are one more than in sText
        iLength := StrLen(sText)
        iPos := 1
        while (iPos <= iLength) {
            iLt := InStr(sText, "<", true, iPos)
            if !iLt
                break
            if (SubStr(sText, iLt, 4) = "<!--") {
                iEnd := InStr(sText, "-->", true, iLt + 4)
                iPos := iEnd ? iEnd + 3 : iLength + 1
                continue
            }
            if !RegExMatch(sMarked, "S)\G<([a-zA-Z][^\s/>]*)((?:[^>`"']|`"[^`"]*`"|'[^']*')*)>", &oTag, iLt + 1) {
                iPos := iLt + 1
                continue
            }
            sTag := StrLower(oTag[1])
            iPos := oTag.Pos - 1 + oTag.Len
            this.fScanTag(sTag, oTag[2], oTag.Pos[2] - 1, oTag[0])
            if InStr(" script style textarea title xmp iframe noembed noframes noscript plaintext ", " " sTag " ") {
                iClose := RegExMatch(sMarked, "i)</" sTag "(?=[\s/>])", , iPos + 1)
                iContentEnd := iClose ? iClose - 1 : iLength + 1
                if (sTag = "style") {
                    for oEdit in this.faCssEdits(SubStr(sText, iPos, iContentEnd - iPos), "", [], "") {
                        oEdit.iPos += iPos - 1
                        this.aEdits.Push(oEdit)
                    }
                }
                iPos := iContentEnd
            }
        }
    }

    ; Handles the attributes of one tag.
    ;   psTag      - tag name, lower case.
    ;   psAttrs    - the text of the attributes.
    ;   piAttrsPos - position of psAttrs in the page.
    ;   psTagText  - the whole tag (for the notes).
    fScanTag(psTag, psAttrs, piAttrsPos, psTagText) {
        oAttrs := Map()
        iPos := 1
        psAttrs .= " "   ; starts with a space or "/"; the space at the end keeps RegEx safe (see fsRegExMarks)
        while RegExMatch(psAttrs, "([^\s`"'>/=]+)(?:\s*=\s*(?:`"([^`"]*)`"|'([^']*)'|([^\s>]+)))?", &oM, iPos) {
            iPos := oM.Pos + Max(oM.Len, 1)
            sName := StrLower(oM[1])
            if oAttrs.Has(sName)           ; the first one wins, as in the browser
                continue
            for iGroup in [2, 3, 4] {
                if (oM.Len[iGroup] > 0) {
                    oAttrs[sName] := {sValue: oM[iGroup], iPos: piAttrsPos + oM.Pos[iGroup] - 1}
                    break
                }
            }
        }
        if !oAttrs.Count
            return
        aUrlAttrs := []
        sContext := ""
        switch psTag {
            case "img":
                aUrlAttrs := ["src", "srcset", "data-src", "data-srcset", "lowsrc"]
            case "source":
                aUrlAttrs := ["src", "srcset", "data-src", "data-srcset"]
            case "script":
                aUrlAttrs := ["src"], sContext := "js"
            case "link":
                sRel := " " StrLower(RegExReplace(" " (oAttrs.Has("rel") ? oAttrs["rel"].sValue : "") " ", "\s+", " ")) " "
                if InStr(sRel, " stylesheet ")
                    aUrlAttrs := ["href"], sContext := "css"
                else if RegExMatch(sRel, " (icon|apple-touch-icon|apple-touch-icon-precomposed|mask-icon|image_src) ")
                    aUrlAttrs := ["href"]
            case "video":
                aUrlAttrs := ["src", "poster"]
            case "audio", "track", "input":
                aUrlAttrs := ["src"]
            case "image", "feimage":
                aUrlAttrs := ["href", "xlink:href"]
            case "body", "table", "td", "th", "tr":
                aUrlAttrs := ["background"]
        }
        aEdits := []
        for sName in aUrlAttrs {
            if !oAttrs.Has(sName)
                continue
            oAttr := oAttrs[sName]
            if InStr(sName, "srcset")
                this.fSrcsetEdits(oAttr.sValue, oAttr.iPos, aEdits, psTagText)
            else
                this.fHandleRef(oAttr.sValue, oAttr.iPos, sContext, "", [], "", aEdits, psTagText)
        }
        if oAttrs.Has("style") {
            oStyle := oAttrs["style"]
            for oEdit in this.faCssEdits(oStyle.sValue, "", [], "") {
                oEdit.iPos += oStyle.iPos - 1
                oEdit.sOld := psTagText
                aEdits.Push(oEdit)
            }
        }
        ; Edits of one tag in the order they appear (attributes were visited by name).
        Loop (aEdits.Length > 1 ? aEdits.Length - 1 : 0) {
            iIndex := A_Index + 1
            oEdit := aEdits[iIndex]
            while (iIndex > 1 && aEdits[iIndex - 1].iPos > oEdit.iPos) {
                aEdits[iIndex] := aEdits[iIndex - 1]
                iIndex--
            }
            aEdits[iIndex] := oEdit
        }
        for oEdit in aEdits
            this.aEdits.Push(oEdit)
    }

    ; Handles the candidates of a srcset value ("a.png 1x, b.png 2x").
    ;   psValue   - the attribute value.
    ;   piPos     - its position in the page.
    ;   paEdits   - receives the edits.
    ;   psOld     - text for the notes.
    fSrcsetEdits(psValue, piPos, paEdits, psOld) {
        iLength := StrLen(psValue)
        sMarked := " " psValue " "   ; RegEx positions are one more than in psValue (see fsRegExMarks)
        iPos := 1
        while (iPos <= iLength && RegExMatch(sMarked, "[^\s,]\S*", &oM, iPos + 1)) {
            sToken := RTrim(oM[0], " ")
            sUrl := RTrim(sToken, ",")
            this.fHandleRef(sUrl, piPos + oM.Pos - 2, "", "", [], "", paEdits, psOld)
            iEnd := oM.Pos - 1 + StrLen(sToken)
            if (StrLen(sUrl) < StrLen(sToken)) {
                iPos := iEnd
            } else {
                iComma := InStr(psValue, ",", true, iEnd)
                iPos := iComma ? iComma + 1 : iLength + 1
            }
        }
    }

    ; Finds url() and @import references in CSS text.
    ;   psCss      - the CSS text.
    ;   psBaseDir  - folder of the CSS, as a path relative to the page ("" or "css/").
    ;   paStack    - stylesheets being read (full paths), to stop import loops.
    ;   psWhere    - who refers ("" = the page, else the stylesheet path).
    ; Returns the edits, with positions inside psCss.
    faCssEdits(psCss, psBaseDir, paStack, psWhere) {
        static sPattern := "is)/\*.*?\*/|(@import\s*)?url\(\s*(?:`"([^`"]*)`"|'([^']*)'|([^)`"'\s]*))\s*\)|@import\s*(?:`"([^`"]*)`"|'([^']*)')"
        aEdits := []
        sMarked := " " psCss " "   ; RegEx positions are one more than in psCss (see fsRegExMarks)
        iPos := 2
        while RegExMatch(sMarked, sPattern, &oM, iPos) {
            iPos := oM.Pos + Max(oM.Len, 1)
            if (SubStr(oM[0], 1, 2) = "/*")
                continue
            for iGroup in [2, 3, 4, 5, 6] {
                if (oM.Len[iGroup] > 0) {
                    sContext := (oM.Len[1] > 0 || iGroup >= 5) ? "css" : ""
                    this.fHandleRef(oM[iGroup], oM.Pos[iGroup] - 1, sContext, psBaseDir, paStack, psWhere, aEdits, oM[0])
                    break
                }
            }
        }
        return aEdits
    }

    ; Resolves one reference and, when its file is embedded, adds an edit.
    ;   psRaw     - the reference as written.
    ;   piPos     - its position (page or CSS text).
    ;   psContext - "css", "js" or "" (type from the extension).
    ;   psBaseDir - folder the reference is relative to ("" = the page's).
    ;   paStack   - stylesheets being read.
    ;   psWhere   - who refers ("" = the page).
    ;   paEdits   - receives the edit.
    ;   psOld     - text for the notes.
    fHandleRef(psRaw, piPos, psContext, psBaseDir, paStack, psWhere, paEdits, psOld) {
        oRef := foParseRef(psRaw, psBaseDir)
        if (oRef.iType = 1) {
            this.fAddRow(fsKindOf(psContext, fsExtOf(psRaw)), Trim(psRaw), psWhere, -1, "external", "")
            return
        }
        if (oRef.iType != 2)
            return
        oRes := this.foUse(oRef.sKey, psContext, paStack, psWhere)
        if IsObject(oRes)
            paEdits.Push({iPos: piPos, iLen: StrLen(psRaw), sKey: oRes.sKey, sHash: oRef.sHash, sOld: psOld})
    }

    ; Registers a file to embed (once) and reads the stylesheets it brings.
    ;   psKey     - path relative to the page, with "/".
    ;   psContext - "css", "js" or "".
    ;   paStack   - stylesheets being read.
    ;   psWhere   - who refers.
    ; Returns the resource, or "" when the file is not embedded.
    foUse(psKey, psContext, paStack, psWhere) {
        sFull := fsFullPath(this.sHtmlDir "\" StrReplace(psKey, "/", "\"))
        sExt := fsExtOf(psKey)
        sKind := fsKindOf(psContext, sExt)
        for sAncestor in paStack {
            if (sAncestor = sFull) {
                this.fAddRow(sKind, psKey, psWhere, FileGetSize(sFull), "cycle", sFull)
                return ""
            }
        }
        if this.oRes.Has(sFull)
            return this.oRes[sFull]
        if !flIsFile(sFull) {
            this.fAddRow(sKind, psKey, psWhere, -1, "missing", sFull)
            return ""
        }
        iSize := FileGetSize(sFull)
        if this.oExcluded.Has(sFull) {
            this.fAddRow(sKind, psKey, psWhere, iSize, "excluded", sFull)
            return ""
        }
        sText := ""
        if (sKind = "css" || sKind = "js" || sKind = "text") {
            try
                sText := fsReadText(sFull, sKind, &sCharset)
            catch {
                this.fAddRow(sKind, psKey, psWhere, -1, "missing", sFull)
                return ""
            }
        }
        oRes := {sKey: psKey, sFull: sFull, sKind: sKind, sMime: fsMimeOf(sKind, sExt), iSize: iSize, sText: sText, aEdits: []}
        this.oRes[sFull] := oRes
        this.aOrder.Push(oRes)
        this.fAddRow(sKind, psKey, psWhere, iSize, "embed", sFull)
        if (sKind = "css") {
            aStack := paStack.Clone()
            aStack.Push(sFull)
            oRes.aEdits := this.faCssEdits(sText, fsKeyDir(psKey), aStack, psKey)
        }
        return oRes
    }

    ; Adds a row for the list and the report (once per file or external URL;
    ; an import loop gets its own row, since its file is embedded too).
    fAddRow(psKind, psRef, psWhere, piSize, psStatus, psFull) {
        sId := (psStatus = "cycle") ? "cycle|" psWhere "|" psFull : (psFull != "" ? psFull : psRef)
        if this.oRowSeen.Has(sId)
            return
        this.oRowSeen[sId] := true
        this.aRows.Push({sKind: psKind, sRef: psRef, sWhere: psWhere, iSize: piSize, sStatus: psStatus, sFull: psFull})
    }
}

; ---------------------------------------------------------------------------
;  Building the _AIO file
; ---------------------------------------------------------------------------

; Creates the _AIO file of one page.
;   psPath     - the HTML file.
;   poExcluded - files the user unchecked (Map, may be empty).
; Returns {sOutPath, oScan, oBuild}, or "" when the user cancelled.
; Throws when the page cannot be read or the file cannot be written.
foCreateAio(psPath, poExcluded) {
    global oUi, sOutSuffix
    SplitPath(psPath, &sName, , , &sNameNoExt)
    if (SubStr(sNameNoExt, -StrLen(sOutSuffix)) = sOutSuffix)
        if (MsgBox(fsLoc("askAio", sName), fsLoc("appTitle"), "YesNo Icon? Default2") != "Yes")
            return ""
    sOutPath := fsOutPath(psPath)
    if FileExist(sOutPath)
        if (MsgBox(fsLoc("askOverwrite", sOutPath), fsLoc("appTitle"), "YesNo Icon? Default2") != "Yes")
            return ""
    oScan := CPageScan(psPath, poExcluded)
    SplitPath(sOutPath, &sOutName)
    fSetStatus(fsLoc("sbBuilding", sOutName))
    oBuild := foBuildAio(oScan, oUi.chkReadable.Value, oUi.chkDeflate.Value)
    try {
        oFile := FileOpen(sOutPath, "w", "UTF-8-RAW")
        oFile.Write(oBuild.sText)
        oFile.Close()
    } catch as oError {
        throw Error(fsLoc("errWrite", sOutPath, oError.Message))
    }
    if oUi.chkKeepDate.Value
        try FileSetTime(FileGetTime(psPath, "M"), sOutPath, "M")
    fSetStatus(fsLoc("sbCreated", sOutName, fsSize(FileGetSize(sOutPath))))
    return {sOutPath: sOutPath, oScan: oScan, oBuild: oBuild}
}

; Builds the text of the _AIO file.
;   poScan     - the scanned page.
;   plReadable - write the loader indented and commented.
;   plDeflate  - deflate binary files when smaller.
; Returns {sText, sBase, iFiles, iBytes, iZipped, lZipFailed}.
foBuildAio(poScan, plReadable, plDeflate) {
    global iDeflateMinSize, sNoDeflateExt
    sBase := fsChooseBase(poScan)
    sLt := "%" sBase "%"
    oDeflate := ""
    if plDeflate {
        aCandidates := []
        for oRes in poScan.aOrder
            if (flIsBinaryKind(oRes.sKind) && oRes.iSize >= iDeflateMinSize && !InStr(sNoDeflateExt, "|" fsExtOf(oRes.sKey) "|"))
                aCandidates.Push(oRes)
        if aCandidates.Length {
            fSetStatus(fsLoc("sbCompress", aCandidates.Length))
            oDeflate := foDeflateFiles(aCandidates)
        }
    }
    sLoader := fsLoaderText(sBase, plReadable)
    sOut := "<html><head><meta charset=`"utf-8`"><script>" . (plReadable ? "`n" sLoader "`n" : sLoader) . "</script></head>`n"
    sOut .= "<script type=`"application/x-" sBase "-html`">`n" fsApplyEdits(poScan.sText, poScan.aEdits, sBase, true) "`n</script>`n"
    iBytes := 0
    iZipped := 0
    try {
        for oRes in poScan.aOrder {
            sAttrs := "type=`"application/x-" sBase "-" oRes.sKind "`" data-" sBase "=`"" fsAttrEscape(oRes.sKey) "`" data-mime=`"" oRes.sMime "`""
            if (oRes.sKind = "css") {
                sBody := fsApplyEdits(oRes.sText, oRes.aEdits, sBase, false)
            } else if (oRes.sKind = "js" || oRes.sKind = "text") {
                sBody := fsEscapeBlock(oRes.sText, sLt)
            } else {
                sZip := (IsObject(oDeflate) && oDeflate.oFiles.Has(oRes.sFull)) ? oDeflate.oFiles[oRes.sFull] : ""
                oBuf := FileRead(sZip != "" ? sZip : oRes.sFull, "RAW")
                if (sZip != "") {
                    sAttrs .= " data-z"
                    iZipped++
                }
                sBody := fsBase64(oBuf, oBuf.Size)
                oBuf := ""
            }
            iBytes += oRes.iSize
            sOut .= "<script " sAttrs ">`n" sBody "`n</script>`n"
        }
    } finally {
        if IsObject(oDeflate)
            try DirDelete(oDeflate.sDir, true)
    }
    lZipFailed := IsObject(oDeflate) && oDeflate.lFailed
    return {sText: sOut, sBase: sBase, iFiles: poScan.aOrder.Length, iBytes: iBytes, iZipped: iZipped, lZipFailed: lZipFailed}
}

; Picks the marker base: "inn", or "inn1", "inn2"... when the page or one of
; its text files already contains something the loader would take for a
; marker, an escape or a note.
;   poScan - the scanned page.
fsChooseBase(poScan) {
    global sMarkBase
    aTexts := [poScan.sText]
    aKeys := []
    for oRes in poScan.aOrder {
        aKeys.Push(oRes.sKey)
        if (oRes.sText != "")
            aTexts.Push(oRes.sText)
    }
    iTry := 0
    loop {
        sBase := sMarkBase . (iTry ? iTry : "")
        lClash := false
        for sText in aTexts {
            if (InStr(sText, "%" sBase "%", true) || InStr(sText, "<!--" sBase " original: ", true) || InStr(sText, " :" sBase "-->", true)) {
                lClash := true
                break
            }
            if InStr(sText, sBase ":", true) {
                for sKey in aKeys {
                    if InStr(sText, sBase ":" sKey, true) {
                        lClash := true
                        break
                    }
                }
                if lClash
                    break
            }
        }
        if !lClash
            return sBase
        iTry++
    }
}

; Applies the edits to a text: each reference becomes a marker, every
; "</script" and "<!--" gets its "<" escaped and, for the page, a note with
; the original line goes above every changed line.
;   psText  - the text.
;   paEdits - the edits, in order of position.
;   psBase  - marker base.
;   plNotes - add the "original" notes (page only).
fsApplyEdits(psText, paEdits, psBase, plNotes) {
    global iNoteMaxLine
    sLt := "%" psBase "%"
    sNewLine := InStr(psText, "`r`n") ? "`r`n" : "`n"
    sOut := ""
    iPrev := 1
    iLength := StrLen(psText)
    iLineStart := 1
    iLineEnd := InStr(psText, "`n", true, 1)
    iNotedLine := 0
    for iIndex, oEdit in paEdits {
        if (oEdit.iPos < iPrev)            ; overlapping edit (never expected): ignored
            continue
        if plNotes {
            while (iLineEnd && iLineEnd < oEdit.iPos) {
                iLineStart := iLineEnd + 1
                iLineEnd := InStr(psText, "`n", true, iLineStart)
            }
            if (iLineStart != iNotedLine && iLineStart >= iPrev) {
                iNotedLine := iLineStart
                sOut .= fsEscapeBlock(SubStr(psText, iPrev, iLineStart - iPrev), sLt)
                iPrev := iLineStart
                iStop := iLineEnd ? iLineEnd : iLength + 1
                sLine := RTrim(SubStr(psText, iLineStart, iStop - iLineStart), "`r")
                if (StrLen(sLine) > iNoteMaxLine) {
                    ; Very long line (minified page): only the changed tags.
                    sLine := ""
                    sLast := ""
                    Loop paEdits.Length - iIndex + 1 {
                        oNext := paEdits[iIndex + A_Index - 1]
                        if (oNext.iPos >= iStop)
                            break
                        if (oNext.sOld != sLast)
                            sLine .= (sLine = "" ? "" : " … ") oNext.sOld
                        sLast := oNext.sOld
                    }
                }
                sOut .= "<!--" psBase " original: " fsEscapeBlock(StrReplace(StrReplace(sLine, "`r", " "), "`n", " "), sLt) " :" psBase "-->" sNewLine
            }
        }
        sOut .= fsEscapeBlock(SubStr(psText, iPrev, oEdit.iPos - iPrev), sLt) psBase ":" oEdit.sKey oEdit.sHash
        iPrev := oEdit.iPos + oEdit.iLen
    }
    sOut .= fsEscapeBlock(SubStr(psText, iPrev), sLt)
    return sOut
}

; Escapes the "<" of "</script" and "<!--" so a block cannot close early.
;   psText - the text.
;   psLt   - the replacement of "<".
fsEscapeBlock(psText, psLt) {
    sOut := RegExReplace(fsRegExMarks(psText), "i)<(?=/script|!--)", psLt)
    return SubStr(sOut, 2, StrLen(sOut) - 2)
}

; Returns the text between two Chr(1) marks, for RegEx (positions in it are one
; more than in the text). AutoHotkey's PCRE replaces UTF-16 validation with a
; quick check of the first and last character that uses the wrong mask, so it
; throws "execution error -10" on valid text that starts with U+DC00-U+DFFF or
; U+FC00-U+FFFF (e.g. the fullwidth "＜" U+FF1C, even U+FFFD) or ends with
; U+D800-U+DBFF or U+F800-U+FBFF. Pages, references and file texts never go to
; RegEx without such marks (or spaces where a pattern skips them).
;   psText - the text.
fsRegExMarks(psText) => Chr(1) psText Chr(1)

; Returns the loader text with the chosen marker base.
;   psBase     - marker base.
;   plReadable - true = as written above; false = one line without comments.
fsLoaderText(psBase, plReadable) {
    global sLoaderSource
    sText := StrReplace(sLoaderSource, "var sBase = 'inn';", "var sBase = '" psBase "';", true)
    if plReadable
        return sText
    sOut := ""
    Loop Parse sText, "`n", "`r" {
        sLine := Trim(A_LoopField, " `t")
        if (sLine = "" || SubStr(sLine, 1, 2) = "//")
            continue
        sOut .= sLine
    }
    return sOut
}

; Deflates files with Windows PowerShell (one call for all of them).
;   paRes - resources to compress.
; Returns {oFiles: Map(full path -> compressed file, only when smaller), sDir, lFailed}.
foDeflateFiles(paRes) {
    global sDeflateScript
    sDir := A_Temp "\SingleFilePageCreator-" A_TickCount
    oResult := {oFiles: foNewMap(), sDir: sDir, lFailed: true}
    try {
        DirCreate(sDir)
        sList := ""
        for iIndex, oRes in paRes
            sList .= oRes.sFull "`t" sDir "\" iIndex ".z`r`n"
        FileAppend(sList, sDir "\list.txt", "UTF-8")
        FileAppend(sDeflateScript, sDir "\deflate.ps1", "UTF-8")
        RunWait('powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' sDir '\deflate.ps1" "' sDir '\list.txt"', sDir, "Hide")
        for iIndex, oRes in paRes {
            sZip := sDir "\" iIndex ".z"
            if FileExist(sZip) {
                oResult.lFailed := false
                if (FileGetSize(sZip) < oRes.iSize)
                    oResult.oFiles[oRes.sFull] := sZip
            }
        }
    }
    return oResult
}

; Encodes bytes in base64, in one line.
;   poBuf  - the bytes.
;   piSize - how many.
fsBase64(poBuf, piSize) {
    if (piSize <= 0)
        return ""
    iChars := 0
    DllCall("crypt32\CryptBinaryToStringW", "Ptr", poBuf, "UInt", piSize, "UInt", 0x40000001, "Ptr", 0, "UInt*", &iChars)
    oOut := Buffer(iChars * 2)
    DllCall("crypt32\CryptBinaryToStringW", "Ptr", poBuf, "UInt", piSize, "UInt", 0x40000001, "Ptr", oOut, "UInt*", &iChars)
    return StrGet(oOut, iChars, "UTF-16")
}

; ---------------------------------------------------------------------------
;  References and paths
; ---------------------------------------------------------------------------

; Reads a reference.
;   psRaw     - the reference as written.
;   psBaseDir - folder it is relative to, as a path relative to the page.
; Returns {iType: 0} to ignore (empty, #anchor, data:...), {iType: 1} for an
; external one, or {iType: 2, sKey, sHash} for a local file.
foParseRef(psRaw, psBaseDir) {
    sRef := Trim(fsHtmlDecode(psRaw), " `t`r`n`f")
    if (sRef = "" || SubStr(sRef, 1, 1) = "#")
        return {iType: 0}
    sMarked := fsRegExMarks(sRef)
    if RegExMatch(sMarked, "i)^\x01(data|blob|javascript|mailto|about|tel):")
        return {iType: 0}
    if (RegExMatch(sMarked, "^\x01[a-zA-Z][a-zA-Z0-9+.\-]*:") || SubStr(sRef, 1, 2) = "//" || SubStr(sRef, 1, 2) = "\\")
        return {iType: 1}
    sHash := ""
    if (iHash := InStr(sRef, "#")) {
        sHash := SubStr(sRef, iHash)
        sRef := SubStr(sRef, 1, iHash - 1)
    }
    if (iQuery := InStr(sRef, "?"))
        sRef := SubStr(sRef, 1, iQuery - 1)
    sRef := StrReplace(fsUrlDecode(sRef), "\", "/")
    sKey := (SubStr(sRef, 1, 1) = "/") ? fsNormKey(LTrim(sRef, "/")) : fsNormKey(psBaseDir sRef)
    return (sKey = "") ? {iType: 0} : {iType: 2, sKey: sKey, sHash: sHash}
}

; Normalizes a relative path: removes "." and empty parts and resolves ".."
; (a ".." that goes above the page's folder is kept).
;   psPath - path with "/".
fsNormKey(psPath) {
    aParts := []
    Loop Parse psPath, "/" {
        if (A_LoopField = "" || A_LoopField = ".")
            continue
        if (A_LoopField = ".." && aParts.Length && aParts[aParts.Length] != "..")
            aParts.Pop()
        else
            aParts.Push(A_LoopField)
    }
    sOut := ""
    for sPart in aParts
        sOut .= (A_Index > 1 ? "/" : "") sPart
    return sOut
}

; Returns the folder part of a relative path, with its "/" ("" when none).
fsKeyDir(psKey) {
    iSlash := InStr(psKey, "/", true, -1)
    return iSlash ? SubStr(psKey, 1, iSlash) : ""
}

; Decodes %XX sequences (UTF-8; Windows-1252 when they are not valid UTF-8).
fsUrlDecode(psText) {
    if !InStr(psText, "%")
        return psText
    sOut := ""
    sMarked := fsRegExMarks(psText)   ; positions one more than in psText
    iPos := 1
    while RegExMatch(sMarked, "(?:%[0-9A-Fa-f]{2})+", &oM, iPos + 1) {
        sOut .= SubStr(psText, iPos, oM.Pos - 1 - iPos)
        sHex := StrReplace(oM[0], "%")
        iBytes := StrLen(sHex) // 2
        oBuf := Buffer(iBytes)
        Loop iBytes
            NumPut("UChar", Integer("0x" SubStr(sHex, A_Index * 2 - 1, 2)), oBuf, A_Index - 1)
        sOut .= fsDecodeBytes(oBuf, 0, iBytes, flValidUtf8(oBuf, 0, iBytes) ? 65001 : 1252)
        iPos := oM.Pos - 1 + oM.Len
    }
    return sOut SubStr(psText, iPos)
}

; Decodes the character references that can appear in a path attribute.
fsHtmlDecode(psText) {
    if !InStr(psText, "&")
        return psText
    sText := psText
    for aPair in [["&quot;", '"'], ["&#34;", '"'], ["&#39;", "'"], ["&apos;", "'"], ["&#32;", " "], ["&lt;", "<"], ["&gt;", ">"], ["&amp;", "&"]]
        sText := StrReplace(sText, aPair[1], aPair[2])
    return sText
}

; Escapes a value for a double-quoted HTML attribute.
fsAttrEscape(psText) => StrReplace(StrReplace(psText, "&", "&amp;"), '"', "&quot;")

; Returns the lower-case extension of a path or URL ("" when none).
fsExtOf(psPath) {
    sPath := psPath   ; cut at the first "?" or "#" (no RegEx: see fsRegExMarks)
    for sMark in ["?", "#"]
        if (iMark := InStr(sPath, sMark))
            sPath := SubStr(sPath, 1, iMark - 1)
    sName := SubStr(sPath, Max(InStr(sPath, "/", true, -1), InStr(sPath, "\", true, -1)) + 1)
    iDot := InStr(sName, ".", true, -1)
    return iDot ? StrLower(SubStr(sName, iDot + 1)) : ""
}

; Returns the block kind of a file: css, js, text, img, font, media or bin.
;   psContext - "css" or "js" when the tag says so, else "".
;   psExt     - the extension.
fsKindOf(psContext, psExt) {
    if (psContext = "css" || psContext = "js")
        return psContext
    switch psExt {
        case "css":
            return "css"
        case "js", "mjs":
            return "js"
        case "vtt":
            return "text"
    }
    sMime := fsMimeOf("", psExt)
    if (SubStr(sMime, 1, 6) = "image/")
        return "img"
    if (SubStr(sMime, 1, 5) = "font/" || sMime = "application/vnd.ms-fontobject")
        return "font"
    if RegExMatch(sMime, "^(audio|video)/")
        return "media"
    return "bin"
}

; Returns the MIME type for a kind and extension.
fsMimeOf(psKind, psExt) {
    global oMimeTypes
    if (psKind = "css")
        return "text/css"
    if (psKind = "js")
        return "text/javascript"
    return oMimeTypes.Has(psExt) ? oMimeTypes[psExt] : "application/octet-stream"
}

; True for the kinds stored in base64.
flIsBinaryKind(psKind) => !(psKind = "css" || psKind = "js" || psKind = "text")

; Returns the _AIO path of a page: <folder>\<name>_AIO.<ext>.
fsOutPath(psPath) {
    global sOutSuffix
    SplitPath(psPath, , &sDir, &sExt, &sNameNoExt)
    return sDir "\" sNameNoExt sOutSuffix (sExt != "" ? "." sExt : ".html")
}

; ---------------------------------------------------------------------------
;  Files and text encodings
; ---------------------------------------------------------------------------

; Reads a text file, detecting its encoding: byte order mark, then the
; declared charset (<meta charset> for HTML, @charset for CSS), then UTF-8 when
; the bytes are valid UTF-8, else Windows-1252 (what browsers assume).
;   psPath    - the file.
;   psType    - "html", "css" or other.
;   psCharset - receives the encoding used.
fsReadText(psPath, psType, &psCharset := "") {
    oBuf := FileRead(psPath, "RAW")
    iSize := oBuf.Size
    if (iSize >= 3 && NumGet(oBuf, 0, "UChar") = 0xEF && NumGet(oBuf, 1, "UChar") = 0xBB && NumGet(oBuf, 2, "UChar") = 0xBF) {
        psCharset := "utf-8"
        return fsDecodeBytes(oBuf, 3, iSize - 3, 65001)
    }
    if (iSize >= 2 && NumGet(oBuf, 0, "UShort") = 0xFEFF) {
        psCharset := "utf-16le"
        return fsDecodeBytes(oBuf, 2, iSize - 2, 1200)
    }
    if (iSize >= 2 && NumGet(oBuf, 0, "UShort") = 0xFFFE) {
        psCharset := "utf-16be"
        return fsDecodeBytes(oBuf, 2, iSize - 2, 1201)
    }
    sHead := fsDecodeBytes(oBuf, 0, Min(iSize, 1024), 28591)
    sDeclared := ""
    if (psType = "html" && RegExMatch(sHead, "i)<meta\b[^>]*?charset\s*=\s*[`"']?\s*([\w.:\-]+)", &oM))
        sDeclared := oM[1]
    else if (psType = "css" && RegExMatch(sHead, "^@charset\s+`"([^`"]+)`"", &oM))
        sDeclared := oM[1]
    iCodePage := (sDeclared != "") ? fiCodePage(sDeclared) : 0
    if !iCodePage
        iCodePage := flValidUtf8(oBuf, 0, iSize) ? 65001 : 1252
    psCharset := (sDeclared != "") ? sDeclared : (iCodePage = 65001 ? "utf-8" : "windows-1252")
    return fsDecodeBytes(oBuf, 0, iSize, iCodePage)
}

; Decodes bytes to text.
;   poBuf      - the bytes.
;   piOffset   - first byte.
;   piBytes    - how many bytes.
;   piCodePage - Windows code page (1200 / 1201 = UTF-16 LE / BE).
fsDecodeBytes(poBuf, piOffset, piBytes, piCodePage) {
    if (piBytes <= 0)
        return ""
    if (piCodePage = 1200)
        return StrGet(poBuf.Ptr + piOffset, -(piBytes // 2), "UTF-16")
    if (piCodePage = 1201) {
        iUnits := piBytes // 2
        oSwap := Buffer(iUnits * 2)
        Loop iUnits {
            iUnit := NumGet(poBuf, piOffset + (A_Index - 1) * 2, "UShort")
            NumPut("UShort", ((iUnit >> 8) | ((iUnit & 0xFF) << 8)), oSwap, (A_Index - 1) * 2)
        }
        return StrGet(oSwap, -iUnits, "UTF-16")
    }
    iChars := DllCall("MultiByteToWideChar", "UInt", piCodePage, "UInt", 0, "Ptr", poBuf.Ptr + piOffset, "Int", piBytes, "Ptr", 0, "Int", 0, "Int")
    if (iChars <= 0)
        return ""
    oOut := Buffer(iChars * 2)
    DllCall("MultiByteToWideChar", "UInt", piCodePage, "UInt", 0, "Ptr", poBuf.Ptr + piOffset, "Int", piBytes, "Ptr", oOut, "Int", iChars, "Int")
    return StrGet(oOut, -iChars, "UTF-16")
}

; True when the bytes are valid UTF-8.
flValidUtf8(poBuf, piOffset, piBytes) {
    if (piBytes <= 0)
        return true
    return DllCall("MultiByteToWideChar", "UInt", 65001, "UInt", 8, "Ptr", poBuf.Ptr + piOffset, "Int", piBytes, "Ptr", 0, "Int", 0, "Int") > 0
}

; Returns the Windows code page of a charset name (0 = unknown).
fiCodePage(psName) {
    static oNames := Map("utf-8", 65001, "utf8", 65001, "unicode-1-1-utf-8", 65001,
        "us-ascii", 1252, "ascii", 1252, "iso-8859-1", 1252, "iso8859-1", 1252, "latin1", 1252, "l1", 1252,
        "windows-1252", 1252, "cp1252", 1252, "x-cp1252", 1252,
        "shift_jis", 932, "shift-jis", 932, "sjis", 932, "windows-31j", 932, "euc-jp", 20932,
        "iso-2022-jp", 50220, "gb2312", 936, "gbk", 936, "gb18030", 54936, "big5", 950,
        "euc-kr", 949, "ks_c_5601-1987", 949, "koi8-r", 20866, "koi8-u", 21866,
        "utf-16", 1200, "utf-16le", 1200, "utf-16be", 1201)
    sName := StrLower(Trim(psName))
    if oNames.Has(sName)
        return oNames[sName]
    if RegExMatch(sName, "^(?:windows-|cp|x-cp)(\d+)$", &oM)
        return Integer(oM[1])
    if RegExMatch(sName, "^iso[-_]?8859-(\d+)$", &oM)
        return 28590 + Integer(oM[1])
    return 0
}

; Returns the full, normalized path.
fsFullPath(psPath) {
    iChars := DllCall("GetFullPathNameW", "Str", psPath, "UInt", 0, "Ptr", 0, "Ptr", 0, "UInt")
    if !iChars
        return psPath
    oBuf := Buffer(iChars * 2)
    DllCall("GetFullPathNameW", "Str", psPath, "UInt", iChars, "Ptr", oBuf, "Ptr", 0, "UInt")
    return StrGet(oBuf, "UTF-16")
}

; True when the path is an existing file (not a folder).
flIsFile(psPath) {
    sAttr := FileExist(psPath)
    return sAttr != "" && !InStr(sAttr, "D")
}

; Returns the folder of a path.
fsDirOf(psPath) {
    SplitPath(psPath, , &sDir)
    return sDir
}

; Returns a Map whose keys ignore case (Windows paths).
foNewMap() {
    oMap := Map()
    oMap.CaseSense := "Off"
    return oMap
}

; Formats a size: 512 B, 12.3 KB, 4.5 MB.
fsSize(piBytes) {
    if (piBytes < 1024)
        return piBytes " B"
    if (piBytes < 1024 * 1024)
        return Format("{:.1f} KB", piBytes / 1024)
    return Format("{:.1f} MB", piBytes / 1024 / 1024)
}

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
    for sKey in ["lblFile", "btnScan", "chkKeepDate", "chkReadable", "chkDeflate", "btnCreate", "btnOpen", "hint"]
        oUi.%sKey%.Text := fsLoc(sKey)
    for iColumn, sKey in ["colType", "colFile", "colWhere", "colSize", "colStatus"]
        oUi.lv.ModifyCol(iColumn, [110, 330, 170, 80, 200][iColumn] . (iColumn = 4 ? " Right" : ""), fsLoc(sKey))
    oMainWin.Title := fsLoc("appTitle")
    if IsObject(oApp.oScan)
        fFillList(oApp.oScan)
    else
        fSetStatus(fsLoc("sbReady"))
}

; Shows a text in the status bar.
fSetStatus(psText) {
    global oUi
    oUi.sb.SetText(" " psText)
}

; Enables the buttons whose requirements are met.
fRefreshState() {
    global oUi, oApp
    lFile := flIsFile(Trim(oUi.edFile.Value, " `t`""))
    oUi.btnScan.Enabled := lFile && !oApp.lBusy
    oUi.btnCreate.Enabled := lFile && !oApp.lBusy
    oUi.btnOpen.Enabled := flIsFile(oApp.sLastOut) && !oApp.lBusy
}

; Returns the path of the sidecar INI (SingleFilePageCreator.ini next to the
; script, shared by every version).
fsSidecarPath() => A_ScriptDir "\SingleFilePageCreator.ini"

; Reads the sidecar INI. Returns Map(key -> value), empty when there is none.
foReadSidecar() {
    oSaved := Map()
    sPath := fsSidecarPath()
    if !FileExist(sPath)
        return oSaved
    try {
        Loop Parse IniRead(sPath, "Last"), "`n", "`r" {
            iEqual := InStr(A_LoopField, "=")
            if iEqual
                oSaved[SubStr(A_LoopField, 1, iEqual - 1)] := SubStr(A_LoopField, iEqual + 1)
        }
    }
    return oSaved
}

; Saves the last file, the options and the language. Failures are ignored:
; remembering is a convenience.
fSaveSidecar(*) {
    global oUi, oApp
    sPath := fsSidecarPath()
    try {
        if !FileExist(sPath)
            FileAppend("[Last]`r`n", sPath, "UTF-16")    ; UTF-16 so IniWrite keeps any character
        for aPair in [["File", oUi.edFile.Value], ["KeepDate", oUi.chkKeepDate.Value],
            ["Readable", oUi.chkReadable.Value], ["Deflate", oUi.chkDeflate.Value], ["Language", oApp.sLang]]
            IniWrite(aPair[2], sPath, "Last", aPair[1])
    }
}

; Fills the options from the sidecar INI and the file from the command line
; (or the last one used).
fLoadDefaults() {
    global oUi, oApp
    oSaved := foReadSidecar()
    if (oSaved.Has("Language") && (oSaved["Language"] = "en" || oSaved["Language"] = "pt"))
        oApp.sLang := oSaved["Language"]
    for aPair in [["KeepDate", oUi.chkKeepDate], ["Readable", oUi.chkReadable], ["Deflate", oUi.chkDeflate]]
        if oSaved.Has(aPair[1])
            aPair[2].Value := oSaved[aPair[1]] ? 1 : 0
    if (A_Args.Length && flIsFile(A_Args[1]))
        oUi.edFile.Value := fsFullPath(A_Args[1])
    else if oSaved.Has("File")
        oUi.edFile.Value := oSaved["File"]
}

; Resizes the list with the window.
fOnResize(poGui, piMinMax, piWidth, piHeight) {
    global oUi
    if (piMinMax = -1)
        return
    ; bottom strip, right corner: language selector (above the status bar)
    iFootY := piHeight - 23 - 30
    oUi.lv.Move(, , piWidth - 20, iFootY - 6 - 126)
    oUi.ddlLang.Move(piWidth - 10 - 100, iFootY)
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

; Lets the user pick the HTML file.
fPickFile(*) {
    global oUi
    sFile := FileSelect(1, oUi.edFile.Value, fsLoc("pickTitle"), fsLoc("pickFilter"))
    if (sFile = "")
        return
    oUi.edFile.Value := sFile
    fScanCurrent()
}

; Window "DropFiles" event: one file is loaded and scanned; several files get
; their _AIO files created at once, with the current options.
fOnDrop(poGui, poCtrl, paFiles, piX, piY) {
    global oUi, oApp
    aFiles := []
    for sFile in paFiles
        if flIsFile(sFile)
            aFiles.Push(sFile)
    if !aFiles.Length
        return
    if (aFiles.Length = 1) {
        oUi.edFile.Value := aFiles[1]
        fScanCurrent()
        return
    }
    oApp.lBusy := true
    fRefreshState()
    sLines := ""
    iCreated := 0
    for sFile in aFiles {
        SplitPath(sFile, &sName)
        try {
            oResult := foCreateAio(sFile, foNewMap())
            if !IsObject(oResult) {
                sLines .= fsLoc("batchSkipped", sName) "`n"
                continue
            }
            iCreated++
            oApp.sLastOut := oResult.sOutPath
            iMissing := 0
            for oRow in oResult.oScan.aRows
                iMissing += (oRow.sStatus = "missing")
            SplitPath(oResult.sOutPath, &sOutName)
            sLines .= fsLoc("batchLine", sOutName, oResult.oBuild.iFiles, iMissing) "`n"
        } catch as oError {
            sLines .= fsLoc("batchFailed", sName, oError.Message) "`n"
        }
    }
    oApp.lBusy := false
    oUi.edFile.Value := aFiles[aFiles.Length]
    fScanCurrent()
    MsgBox(fsLoc("batchDone", iCreated, sLines), fsLoc("batchTitle"), "Iconi")
}

; Scans the file in the field and fills the list.
fScanCurrent(*) {
    global oUi, oApp
    sPath := Trim(oUi.edFile.Value, " `t`"")
    fRefreshState()
    if !flIsFile(sPath) {
        oApp.oScan := ""
        oUi.lv.Delete()
        fSetStatus(fsLoc("sbReady"))
        return
    }
    sPath := fsFullPath(sPath)
    if (sPath != oApp.sScannedPath) {
        oApp.oExcluded := foNewMap()
        oApp.sScannedPath := sPath
    }
    try {
        oApp.oScan := CPageScan(sPath, oApp.oExcluded)
    } catch as oError {
        oApp.oScan := ""
        oUi.lv.Delete()
        MsgBox(fsLoc("errRead", sPath, oError.Message), fsLoc("appTitle"), "Icon!")
        return
    }
    fFillList(oApp.oScan)
    fSaveSidecar()
}

; Shows the rows of a scan in the list and the totals in the status bar.
fFillList(poScan) {
    global oUi, oApp
    oApp.lFilling := true
    oUi.lv.Opt("-Redraw")
    oUi.lv.Delete()
    oCount := {embed: 0, missing: 0, external: 0, excluded: 0, cycle: 0}
    iBytes := 0
    for oRow in poScan.aRows {
        oCount.%oRow.sStatus% += 1
        if (oRow.sStatus = "embed")
            iBytes += oRow.iSize
        oUi.lv.Add(oRow.sStatus = "embed" ? "Check" : "", fsLoc("kind_" oRow.sKind), oRow.sRef,
            oRow.sWhere = "" ? fsLoc("wherePage") : oRow.sWhere, oRow.iSize >= 0 ? fsSize(oRow.iSize) : "",
            fsLoc("st_" oRow.sStatus))
    }
    oUi.lv.Opt("+Redraw")
    oApp.lFilling := false
    fSetStatus(fsLoc("sbScan", oCount.embed, fsSize(iBytes), oCount.missing, oCount.external, oCount.excluded))
}

; List "ItemCheck" event: unchecking a file leaves it outside; checking it
; embeds it again. Rows that cannot be embedded stay unchecked.
fOnItemCheck(poLv, piRow, plChecked) {
    global oApp
    if (oApp.lFilling || !IsObject(oApp.oScan) || piRow < 1 || piRow > oApp.oScan.aRows.Length)
        return
    oRow := oApp.oScan.aRows[piRow]
    if !(oRow.sStatus = "embed" || oRow.sStatus = "excluded") {
        if plChecked {
            oApp.lFilling := true
            poLv.Modify(piRow, "-Check")
            oApp.lFilling := false
        }
        return
    }
    if plChecked {
        if oApp.oExcluded.Has(oRow.sFull)
            oApp.oExcluded.Delete(oRow.sFull)
    } else
        oApp.oExcluded[oRow.sFull] := true
    SetTimer(fScanCurrent, -150)      ; once the clicks settle: files a stylesheet brings come and go
}

; "Create _AIO" button.
fOnCreate(*) {
    global oUi, oApp
    sPath := Trim(oUi.edFile.Value, " `t`"")
    if !flIsFile(sPath) {
        MsgBox(fsLoc("errNoFile"), fsLoc("appTitle"), "Icon!")
        return
    }
    sPath := fsFullPath(sPath)
    if (sPath != oApp.sScannedPath) {
        oApp.oExcluded := foNewMap()
        oApp.sScannedPath := sPath
    }
    fSaveSidecar()
    oApp.lBusy := true
    fRefreshState()
    try {
        oResult := foCreateAio(sPath, oApp.oExcluded)
    } catch as oError {
        oApp.lBusy := false
        fRefreshState()
        MsgBox(oError.Message, fsLoc("appTitle"), "Icon!")
        return
    }
    oApp.lBusy := false
    if !IsObject(oResult) {
        fRefreshState()
        return
    }
    oApp.sLastOut := oResult.sOutPath
    oApp.oScan := oResult.oScan
    fFillList(oResult.oScan)
    fSetStatus(fsLoc("sbCreated", oResult.sOutPath, fsSize(FileGetSize(oResult.sOutPath))))
    fRefreshState()
    MsgBox(fsReport(sPath, oResult), fsLoc("repTitle"), "Iconi")
}

; Builds the final report.
;   psPath   - the original page.
;   poResult - result of foCreateAio.
fsReport(psPath, poResult) {
    oBuild := poResult.oBuild
    sText := fsLoc("repMain", poResult.sOutPath, fsSize(FileGetSize(psPath)), fsSize(FileGetSize(poResult.sOutPath)),
        oBuild.iFiles, fsSize(oBuild.iBytes))
    if oBuild.iZipped
        sText .= fsLoc("repZipped", oBuild.iZipped)
    if oBuild.lZipFailed
        sText .= fsLoc("repZipFailed")
    if (oBuild.sBase != "inn")
        sText .= fsLoc("repBase", oBuild.sBase)
    oLists := {missing: [], cycle: [], external: [], excluded: []}
    for oRow in poResult.oScan.aRows
        if oLists.HasOwnProp(oRow.sStatus)
            oLists.%oRow.sStatus%.Push(oRow.sRef)
    for sKey in ["missing", "cycle"]
        if oLists.%sKey%.Length
            sText .= fsLoc(sKey = "missing" ? "repMissing" : "repCycle", oLists.%sKey%.Length, fsListText(oLists.%sKey%, 15))
    if oLists.external.Length
        sText .= fsLoc("repExternal", oLists.external.Length)
    if oLists.excluded.Length
        sText .= fsLoc("repExcluded", oLists.excluded.Length)
    return sText
}

; Joins up to piMax items, one per line, with "... and N more" after them.
fsListText(paItems, piMax) {
    sText := ""
    for sItem in paItems {
        if (A_Index > piMax) {
            sText .= "`n" fsLoc("repMore", paItems.Length - piMax)
            break
        }
        sText .= (A_Index > 1 ? "`n" : "") "  " sItem
    }
    return sText
}

; "Open _AIO" button: opens the last created file in the default browser.
fOnOpen(*) {
    global oApp
    if flIsFile(oApp.sLastOut)
        try Run('"' oApp.sLastOut '"')
}

; ---------------------------------------------------------------------------
;  State and GUI (at the end, so every class is ready before it runs)
; ---------------------------------------------------------------------------
oApp := {sLang: "en", oScan: "", oExcluded: foNewMap(), sScannedPath: "", sLastOut: "", lBusy: false, lFilling: false}
oUi := {}

; icon (windows): SingleFilePageCreator.ico in the same folder as the script (the .exe carries its own)
if (!A_IsCompiled && FileExist(A_ScriptDir "\" sAppName ".ico"))
    TraySetIcon(A_ScriptDir "\" sAppName ".ico")
oMainWin := Gui("+Resize +MinSize760x400")
oMainWin.SetFont("s9", "Segoe UI")
oMainWin.OnEvent("Close", (*) => (fSaveSidecar(), ExitApp()))
oMainWin.OnEvent("Size", fOnResize)
oMainWin.OnEvent("DropFiles", fOnDrop)

oUi.lblFile := oMainWin.Add("Text", "x10 y12 w90")
oUi.edFile := oMainWin.Add("Edit", "x100 y8 w560 r1")
oUi.btnPick := oMainWin.Add("Button", "x665 y7 w30", "…")
oUi.btnScan := oMainWin.Add("Button", "x700 y7 w90")
oUi.chkKeepDate := oMainWin.Add("Checkbox", "x10 y42 w440")
oUi.chkDeflate := oMainWin.Add("Checkbox", "x460 y42 w430 Checked")
oUi.chkReadable := oMainWin.Add("Checkbox", "x10 y66 w440")
oUi.btnCreate := oMainWin.Add("Button", "x10 y92 w130 Default")
oUi.btnOpen := oMainWin.Add("Button", "x145 y92 w130")
oUi.hint := oMainWin.Add("Text", "x290 y97 w600 cGray")
oUi.lv := oMainWin.Add("ListView", "x10 y126 w880 h374 Checked Grid NoSortHdr", ["", "", "", "", ""])
; bottom-right corner: language selector
oUi.ddlLang := oMainWin.Add("DropDownList", "x790 y507 w100", ["English", "Português"])
oUi.sb := oMainWin.Add("StatusBar")

oUi.btnPick.OnEvent("Click", fPickFile)
oUi.btnScan.OnEvent("Click", fScanCurrent)
oUi.btnCreate.OnEvent("Click", fOnCreate)
oUi.btnOpen.OnEvent("Click", fOnOpen)
oUi.edFile.OnEvent("Change", (*) => fRefreshState())
oUi.lv.OnEvent("ItemCheck", fOnItemCheck)
oUi.ddlLang.OnEvent("Change", (*) => (fSetLanguage(oUi.ddlLang.Value = 2 ? "pt" : "en"), fSaveSidecar()))
for oCheck in [oUi.chkKeepDate, oUi.chkReadable, oUi.chkDeflate]
    oCheck.OnEvent("Click", fSaveSidecar)

fLoadDefaults()
oUi.ddlLang.Value := (oApp.sLang = "pt" ? 2 : 1)
fSetLanguage(oApp.sLang)
oMainWin.Show("w900 h560")
fScheduleRepaint(oMainWin.Hwnd)   ; first paint after the window shows
fSetupStatusVersion()
fScanCurrent()
