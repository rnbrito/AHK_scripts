#!/usr/bin/env python3
# =============================================================================
#  ProjectHistoryExport — turns the history of a Claude project (project chat,
#  every thread, the files of the project folder) into ONE self-contained HTML
#  file, plus the same conversations as loose Markdown files.
#
#  Version 1.0.0 — 2026-11-28
#    1.0.0: first version.
#
#  The HTML uses the SingleFilePageCreator "_AIO" format (bootloader model):
#    1. Top: <html><head><meta charset="utf-8"> and the SingleFilePageCreator
#       loader (copied verbatim from SingleFilePageCreator 1.0.2).
#    2. <script type="application/x-inn-html">: the viewer page. It refers to
#       embedded files with markers inn:<key>; the loader swaps them for blob:
#       URLs and writes the page with document.open/write/close.
#    3. One block per embedded file, identified by data-inn="<key>":
#         x-inn-css / x-inn-js   viewer stylesheet and script (plain text)
#         x-inn-text             every Markdown conversation and every text
#                                attachment, as RAW text (greppable with any
#                                tool; nothing is base64 here)
#         x-inn-img/media/bin    images, video and other binaries in base64,
#                                deflated (data-z) when that is smaller
#    * Inside blocks the "<" of "</script" and "<!--" is written as %inn%
#      (the loader gives it back). If any text already contains %inn% or
#      "inn:", the base becomes inn1, inn2... as in SingleFilePageCreator.
#    * HTML parsing turns CR LF into LF inside blocks: the manifest records
#      eol=crlf for such files and the viewer's "download" gives CR LF back.
#      Text with lone CR, NUL or other control characters is stored as binary.
#
#  Conversation Markdown (one file per thread + project-chat.md + index.md):
#    ###### ⟦msg <id> | <local time> | <user|agent> | <name>⟧
#    <message body, Markdown as written>
#    ⁂ anexos: <names>           (only when the message has attachments)
#  System cards (checklists, routing, memory updates, errors...) are written
#  as one readable line (checklists keep their full text).
#
#  Viewer (pt-BR): index with the thread list (title, dates, state, PRs) and
#  the project chat in order; one page per thread; a page per file; full-text
#  search over every message (all terms, "phrases", accents ignored), with an
#  option to search the text attachments too; results jump to the message.
#  Hash routes: #/t/<thread>/<msg>, #/c/<msg>, #/f/<path>, #/files, #/s/<q>.
#
#  Usage:
#    1. Extract the project data from a session transcript that read the whole
#       history with read_project_chat / read_thread (full_bodies) and
#       list_threads:
#         python3 ProjectHistoryExport-1.0.0-20261128.py extract \
#             --transcript <session>.jsonl --out history.json
#    2. Build:
#         python3 ProjectHistoryExport-1.0.0-20261128.py build \
#             --data history.json --files /mnt/project-files \
#             --project "Scripts AutoHotkey" --repo-url https://github.com/o/r \
#             --out-html out.html --out-md out-md/
#    Files larger than --max-file-mb (default 16) and the folders given with
#    --skip (default: backups, exports/ProjectHistory*) are listed but not
#    embedded. Uploads in uploads/hearth/ (no names, no extension) get a
#    descriptive name from their content and are attached to the user message
#    sent at the same moment (marked "estimado").
#  Long paths: os.walk/open are used with plain paths; on Windows run it with
#  Python 3.6+ and long paths enabled, or pass a \\?\ prefixed --files path.
# =============================================================================

import argparse
import base64
import datetime
import fnmatch
import html
import json
import mimetypes
import os
import re
import sys
import unicodedata
import zlib

sAppName = 'ProjectHistoryExport'
sAppVersion = '1.0.0'
sAppDate = '2026-11-28'
sViewerDir = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'viewer')
sTimeZone = 'America/Sao_Paulo'
iTzOffsetHours = -3          # Sao Paulo has no daylight saving time since 2019
sMsgMark = '\u27E6msg'      # ⟦msg
sAttMark = '\u2042 anexos: '  # ⁂ anexos:

# SingleFilePageCreator 1.0.2 loader, verbatim (keep in step with it).
sLoaderSource = r'''// SingleFilePageCreator loader: rebuilds the original page from the blocks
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
'''

# ---------------------------------------------------------------------------
#  extract: hearthbot read results from a session transcript (JSONL)
# ---------------------------------------------------------------------------
def fdExtract(sTranscript):
    """Collects every message returned by read_project_chat / read_thread and
    the last list_threads result found in a Claude Code transcript."""
    oTools = {}
    oMsgs = {}
    oChatIds = set()
    dThreads = None
    reJson = re.compile(r'<child-session-output[^>]*>.*?\n\s*(\{.*\})\s*\n?</child-session-output', re.S)
    with open(sTranscript, encoding='utf-8') as oFile:
        for sLine in oFile:
            try:
                dLine = json.loads(sLine)
            except ValueError:
                continue
            xContent = (dLine.get('message') or {}).get('content')
            if not isinstance(xContent, list):
                continue
            for dBlock in xContent:
                if dBlock.get('type') == 'tool_use':
                    oTools[dBlock['id']] = dBlock.get('name', '')
                if dBlock.get('type') != 'tool_result':
                    continue
                sTool = oTools.get(dBlock.get('tool_use_id'), '')
                if not re.search(r'(read_project_chat|read_thread|list_threads)$', sTool):
                    continue
                xResult = dBlock.get('content')
                sText = xResult if isinstance(xResult, str) else ''.join(
                    x.get('text', '') for x in (xResult or []) if isinstance(x, dict))
                oMatch = reJson.search(sText)
                if not oMatch:
                    continue
                dData = json.loads(oMatch.group(1))
                if sTool.endswith('list_threads'):
                    dThreads = dData
                    continue
                for dMsg in dData.get('messages', []):
                    if sTool.endswith('read_project_chat'):
                        oChatIds.add(dMsg['id'])
                    dOld = oMsgs.get(dMsg['id'])
                    if dOld is None or len(json.dumps(dMsg)) > len(json.dumps(dOld)):
                        oMsgs[dMsg['id']] = dMsg
    return {'messages': sorted(oMsgs.values(), key=lambda d: (d['created_at'], d['id'])),
            'threads': dThreads or {'sessions': []},
            'project_chat_ids': sorted(oChatIds)}


# ---------------------------------------------------------------------------
#  helpers
# ---------------------------------------------------------------------------
def fsLocal(sIso):
    """UTC ISO time -> 'YYYY-MM-DD HH:MM:SS -03' (project time zone)."""
    if not sIso:
        return ''
    oTime = datetime.datetime.strptime(sIso[:19], '%Y-%m-%dT%H:%M:%S')
    oTime += datetime.timedelta(hours=iTzOffsetHours)
    return oTime.strftime('%Y-%m-%d %H:%M:%S') + ' %+03d' % iTzOffsetHours


def fsSlug(sText, iMax=48):
    sText = unicodedata.normalize('NFKD', sText).encode('ascii', 'ignore').decode('ascii')
    sText = re.sub(r'[^\w]+', '-', sText.lower(), flags=re.U).strip('-')
    return sText[:iMax].strip('-') or 'x'


def fsKeySafe(sName):
    return re.sub(r'[^A-Za-z0-9._-]+', '_', sName)[:80] or 'file'


def fsEolKind(sText):
    """'lf', 'crlf', or None when the text cannot survive HTML parsing."""
    if re.search(r'[\x00-\x08\x0b\x0e-\x1f\x7f]', sText):
        return None
    iCr = sText.count('\r')
    if iCr == 0:
        return 'lf'
    if iCr == sText.count('\r\n') and iCr == sText.count('\n'):
        return 'crlf'
    return None


def fsSniff(aBytes):
    """Extension and MIME type of an upload that has no name."""
    aSigs = [(b'\x89PNG', 'png', 'image/png'), (b'\xff\xd8\xff', 'jpg', 'image/jpeg'), (b'GIF8', 'gif', 'image/gif'),
             (b'\x00\x00\x01\x00', 'ico', 'image/x-icon'), (b'PK\x03\x04', 'zip', 'application/zip'),
             (b'\x1aE\xdf\xa3', 'mkv', 'video/x-matroska'), (b'7z\xbc\xaf', '7z', 'application/x-7z-compressed'),
             (b'%PDF', 'pdf', 'application/pdf')]
    for aSig, sExt, sMime in aSigs:
        if aBytes.startswith(aSig):
            return sExt, sMime
    if aBytes[:4] == b'RIFF':
        sSub = aBytes[8:12]
        if sSub == b'ACON':
            return 'ani', 'application/x-navi-animation'
        if sSub == b'WEBP':
            return 'webp', 'image/webp'
        if sSub == b'AVI ':
            return 'avi', 'video/x-msvideo'
        return 'riff', 'application/octet-stream'
    if aBytes[4:8] == b'ftyp':
        return 'mp4', 'video/mp4'
    try:
        sText = aBytes.decode('utf-8-sig')
    except UnicodeDecodeError:
        return 'bin', 'application/octet-stream'
    sHead = sText[:4000]
    if re.search(r'#Requires\s+AutoHotkey|^\s*#SingleInstance|::\s*$|\bDllCall\(|\bMsgBox\b', sHead, re.M | re.I):
        return 'ahk', 'text/plain'
    if re.match(r'\s*(;[^\n]*\n\s*)*\[[^\]\n]+\]', sHead):
        return 'ini', 'text/plain'
    if re.match(r'\s*[\[{]', sHead):
        return 'json', 'application/json'
    if '\t' in sHead.split('\n', 1)[0]:
        return 'tsv', 'text/tab-separated-values'
    if re.search(r'^#{1,3} |\*\*', sHead, re.M):
        return 'md', 'text/markdown'
    return 'txt', 'text/plain'


def fsMimeOf(sName):
    sExt = os.path.splitext(sName)[1].lower()
    dExtra = {'.ahk': 'text/plain', '.ah2': 'text/plain', '.md': 'text/markdown', '.ini': 'text/plain',
              '.tsv': 'text/tab-separated-values', '.ico': 'image/x-icon', '.ani': 'application/x-navi-animation',
              '.mkv': 'video/x-matroska', '.7z': 'application/x-7z-compressed', '.log': 'text/plain',
              '.py': 'text/x-python', '.jsonl': 'application/x-ndjson'}
    return dExtra.get(sExt) or mimetypes.guess_type(sName)[0] or 'application/octet-stream'


def fsBlockEscape(sText, sBase):
    """Writes the '<' of '</script' and '<!--' as %base% (any case)."""
    return re.sub(r'<(?=/script|!--)', '%' + sBase + '%', sText, flags=re.I)


def fsWrap(sText, iWidth=120):
    return '\n'.join(sText[i:i + iWidth] for i in range(0, len(sText), iWidth))


# ---------------------------------------------------------------------------
#  system cards -> readable text
# ---------------------------------------------------------------------------
def fdSystemCard(dMsg, oDecisions):
    """For an agent message whose body is a JSON card returns
    {'sys', 'label', 'body', 'ref'}; None for ordinary messages."""
    sBody = dMsg.get('body') or ''
    if dMsg.get('author') != 'agent' or not sBody.startswith('{'):
        return None
    try:
        dCard = json.loads(sBody)
    except ValueError:
        return None
    if not isinstance(dCard, dict) or 'kind' not in dCard:
        return None
    sKind = dCard['kind']
    sTool = dCard.get('tool', '')
    if sKind == 'status':
        sText = dCard.get('text', '')
        sHead = sText.split('\n', 1)[0]
        return {'sys': 'status', 'label': '\u2611 Checklist: ' + sHead, 'body': sText}
    if sKind == 'thread_started':
        return {'sys': 'thread_started', 'label': '\U0001F9F5 Thread criada:', 'body': '', 'ref': dCard.get('thread_root_id')}
    if sKind == 'message_routed':
        return {'sys': 'message_routed', 'label': '\u21AA Mensagem encaminhada para a thread', 'body': '',
                'ref': dCard.get('thread_root_id')}
    if sKind == 'error':
        return {'sys': 'error', 'label': '\u26A0 ' + dCard.get('text', dCard.get('code', 'erro')), 'body': ''}
    if sKind == 'onboarding':
        return {'sys': 'onboarding', 'label': '\U0001F44B Boas-vindas do projeto', 'body': dCard.get('text', '')}
    if sKind == 'onboarding_grant':
        return {'sys': 'onboarding_grant', 'label': '\U0001F381 ' + dCard.get('card_title', '') + ': ' + dCard.get('card_text', ''),
                'body': ''}
    if sKind == 'activity':
        if sTool == 'send_message':
            sWho = 'do coordenador' if dCard.get('direction') == 'received' else 'enviada'
            return {'sys': 'send_message', 'label': '\u2709 Mensagem ' + sWho + ': ' + (dCard.get('content', '')[:90]),
                    'body': dCard.get('content', ''), 'relay': dCard.get('relay_message_ids') or []}
        if sTool == 'update_memory':
            return {'sys': 'update_memory', 'label': '\U0001F9E0 Memória do projeto atualizada', 'body': ''}
        if sTool == 'set_thread_resolved':
            return {'sys': 'set_thread_resolved',
                    'label': '\u2714 Thread resolvida' if dCard.get('resolved') else '\u21BA Thread reaberta', 'body': ''}
        if sTool == 'ask_decision':
            dDecision = dCard.get('decision') or {}
            aLines = ['**' + dDecision.get('question', '') + '**', '']
            for iIndex, dOption in enumerate(dDecision.get('options') or []):
                sRec = ' (recomendada)' if dDecision.get('recommended') == iIndex else ''
                aLines.append('%d. %s%s: %s' % (iIndex + 1, dOption.get('label', ''), sRec, dOption.get('consequence', '')))
            return {'sys': 'ask_decision', 'label': '\u2753 Decisão: ' + dDecision.get('question', ''), 'body': '\n'.join(aLines)}
        if sTool == 'decide':
            dAsk = oDecisions.get(dCard.get('decision_id')) or {}
            aOptions = dAsk.get('options') or []
            iChosen = dCard.get('option_index', -1)
            sLabel = aOptions[iChosen].get('label', '') if 0 <= iChosen < len(aOptions) else str(iChosen)
            return {'sys': 'decide', 'label': '\u2705 Opção escolhida: ' + sLabel, 'body': ''}
        return {'sys': sTool or 'activity', 'label': '\u2699 ' + dCard.get('text', sTool), 'body': ''}
    return {'sys': sKind, 'label': '\u2699 ' + dCard.get('text', sKind), 'body': ''}


# ---------------------------------------------------------------------------
#  build
# ---------------------------------------------------------------------------
class CExport:
    def __init__(self, oArgs):
        self.oArgs = oArgs
        dData = json.load(open(oArgs.data, encoding='utf-8'))
        self.aRaw = dData['messages']
        self.oRaw = {d['id']: d for d in self.aRaw}
        self.aSessions = (dData.get('threads') or {}).get('sessions') or []
        self.oChatIds = set(dData.get('project_chat_ids') or [])
        self.aFiles = []         # manifest entries
        self.oFileByPath = {}
        self.aBlocks = []        # (kind, key, mime, payload, lDeflated)
        self.aMarkdown = []      # (key, path, text)
        self.oKeys = set()

    # ---- files -------------------------------------------------------------
    def fsNewKey(self, sPrefix, sName):
        sKey = sPrefix + '/' + fsKeySafe(sName)
        iCount = 2
        while sKey in self.oKeys:
            sKey = '%s/%d-%s' % (sPrefix, iCount, fsKeySafe(sName))
            iCount += 1
        self.oKeys.add(sKey)
        return sKey

    def fAddFile(self, sPath, sFull, sName=None, sMime=None, sNote=None):
        iSize = os.path.getsize(sFull)
        sName = sName or os.path.basename(sPath)
        dFile = {'path': sPath, 'name': sName, 'size': iSize, 'refs': []}
        if sNote:
            dFile['note'] = sNote
        if iSize > self.oArgs.max_file_mb * 1048576 or self.flSkipped(sPath):
            dFile.update({'kind': 'bin', 'skipped': True, 'mime': sMime or fsMimeOf(sName),
                          'note': sNote or 'não embutido (backup, export ou maior que %d MB)' % self.oArgs.max_file_mb})
            self.aFiles.append(dFile)
            self.oFileByPath[sPath] = dFile
            return dFile
        with open(sFull, 'rb') as oFile:
            aBytes = oFile.read()
        sMime = sMime or fsMimeOf(sName)
        sKey = self.fsNewKey('f', sName)
        dFile['key'] = sKey
        sText = None
        if not sMime.startswith(('image/', 'video/', 'audio/')) and sMime not in (
                'application/zip', 'application/x-7z-compressed', 'application/pdf', 'application/octet-stream'):
            try:
                sText = aBytes.decode('utf-8')
            except UnicodeDecodeError:
                sText = None
        sEol = fsEolKind(sText) if sText is not None else None
        if sText is not None and sEol:
            if sEol == 'crlf':
                dFile['eol'] = 'crlf'
            sTextMime = (sMime if sMime.startswith('text/') or sMime == 'application/json' else 'text/plain') + ';charset=utf-8'
            dFile.update({'kind': 'text', 'mime': sTextMime})
            self.aBlocks.append(('text', sKey, sTextMime, sText.replace('\r\n', '\n'), False))
        else:
            sKind = 'img' if sMime.startswith('image/') else 'media' if sMime.startswith(('video/', 'audio/')) else 'bin'
            dFile.update({'kind': sKind, 'mime': sMime})
            oZip = zlib.compressobj(9, zlib.DEFLATED, -15)
            aZip = oZip.compress(aBytes) + oZip.flush()
            lZip = len(aZip) < len(aBytes) * 0.9
            self.aBlocks.append((sKind, sKey, sMime, fsWrap(base64.b64encode(aZip if lZip else aBytes).decode('ascii')), lZip))
        self.aFiles.append(dFile)
        self.oFileByPath[sPath] = dFile
        return dFile

    def flSkipped(self, sPath):
        return any(fnmatch.fnmatch(sPath, sPattern) or sPath.startswith(sPattern.rstrip('*') + '/')
                   for sPattern in self.oArgs.skip)

    def fCollectFiles(self):
        sRoot = self.oArgs.files
        self.aUploads = []
        for sDir, aDirs, aNames in os.walk(sRoot):
            aDirs.sort()
            for sName in sorted(aNames):
                sFull = os.path.join(sDir, sName)
                sPath = os.path.relpath(sFull, sRoot).replace(os.sep, '/')
                if sPath.startswith('uploads/hearth/'):
                    self.aUploads.append((sPath, sFull))
                    continue
                self.fAddFile(sPath, sFull)
        # Uploads: name them from their content and their upload time.
        for sPath, sFull in self.aUploads:
            with open(sFull, 'rb') as oFile:
                aHead = oFile.read(65536)
            sExt, sMime = fsSniff(aHead)
            oTime = datetime.datetime.fromtimestamp(os.path.getmtime(sFull), datetime.timezone.utc).replace(tzinfo=None) + datetime.timedelta(hours=iTzOffsetHours)
            sName = 'upload-%s-%s.%s' % (oTime.strftime('%Y%m%d-%H%M%S'), os.path.basename(sPath)[:8], sExt)
            dFile = self.fAddFile(sPath, sFull, sName=sName, sMime=sMime,
                                  sNote='upload sem nome; nome dado pelo conteúdo e pela hora do envio')
            dFile['mtime'] = os.path.getmtime(sFull)

    # ---- messages ----------------------------------------------------------
    def fsResolveName(self, sFileName):
        """attached_outputs filename -> project path (best guess)."""
        if sFileName in self.oFileByPath:
            return sFileName
        aHits = [s for s in self.oFileByPath if s.rsplit('/', 1)[-1] == sFileName]
        if not aHits:
            return None
        return sorted(aHits, key=lambda s: (s.startswith('uploads/'), s.count('/')))[0]

    def fBuildModel(self):
        oDecisions = {}
        for dRaw in self.aRaw:
            if (dRaw.get('body') or '').startswith('{"kind":"activity","tool":"ask_decision"'):
                try:
                    oDecisions[dRaw['id']] = json.loads(dRaw['body']).get('decision') or {}
                except ValueError:
                    pass
        oThreadIds = [d['thread_id'] for d in self.aSessions]
        oThreadSet = set(oThreadIds)
        self.aMsgs = []
        self.oMsgs = {}
        reProjectPath = re.compile(r'/mnt/project-files/([^\s)\]"\'`<>|]+)')
        for dRaw in self.aRaw:
            dMsg = {'id': dRaw['id'], 't': dRaw['created_at'], 'author': dRaw.get('author')}
            sThread = dRaw.get('thread_id') or dRaw['id']
            if dRaw.get('author_name'):
                dMsg['name'] = dRaw['author_name']
            if dRaw.get('edited_at'):
                dMsg['edited'] = dRaw['edited_at']
            if dRaw['id'] in oThreadSet:
                dMsg['root'] = True
            if sThread in oThreadSet:
                dMsg['sThread'] = sThread
                dMsg['sScope'] = 'thread'
            else:
                dMsg['sScope'] = 'chat'
            if dRaw.get('reactions'):
                dMsg['reactions'] = [{'emoji': r.get('emoji'), 'count': r.get('count', 1),
                                      'by': r.get('reactor_names') or (['Claude'] if r.get('agent_reacted') else [])}
                                     for r in dRaw['reactions']]
            dCard = fdSystemCard(dRaw, oDecisions)
            if dCard:
                dMsg['sys'] = dCard['sys']
                dMsg['label'] = dCard['label']
                if dCard.get('ref'):
                    dMsg['ref'] = dCard['ref']
                sBody = dCard['body']
                if dCard.get('relay'):
                    sBody += '\n\nMensagens citadas: ' + ', '.join('[%s](#%s)' % (fsLocal(self.oRaw[s]['created_at']) if s in self.oRaw else s, s)
                                                                  for s in dCard['relay'])
            else:
                sBody = dRaw.get('body') or ''
            dMsg['sBody'] = sBody
            aAtt = []
            for dOut in dRaw.get('attached_outputs') or []:
                if dOut.get('kind') == 'link':
                    aAtt.append({'kind': 'link', 'name': dOut.get('filename') or dOut.get('href'), 'href': dOut.get('href')})
                else:
                    sFileName = dOut.get('filename') or ''
                    sPath = self.fsResolveName(sFileName)
                    aAtt.append({'kind': 'file', 'name': sFileName, 'path': sPath or sFileName})
            dMsg['att'] = aAtt
            # References to project files in the text.
            for sRef in reProjectPath.findall(sBody):
                sRef = sRef.rstrip('.,;:')
                if sRef in self.oFileByPath and dMsg['id'] not in self.oFileByPath[sRef]['refs']:
                    self.oFileByPath[sRef]['refs'].append(dMsg['id'])
            for dAtt in aAtt:
                if dAtt['kind'] == 'file' and dAtt['path'] in self.oFileByPath:
                    if dMsg['id'] not in self.oFileByPath[dAtt['path']]['refs']:
                        self.oFileByPath[dAtt['path']]['refs'].append(dMsg['id'])
            self.aMsgs.append(dMsg)
            self.oMsgs[dMsg['id']] = dMsg
        self.fMapUploads()
        # Threads
        self.aThreads = []
        for iIndex, dSession in enumerate(sorted(self.aSessions, key=lambda d: d.get('created_at', ''))):
            sId = dSession['thread_id']
            aIds = [d['id'] for d in self.aMsgs if d.get('sThread') == sId]
            aIds.sort(key=lambda s: (not self.oMsgs[s].get('root'), self.oMsgs[s]['t'], s))
            sText = '\n'.join(self.oMsgs[s]['sBody'] for s in aIds) + ' ' + ' '.join(
                a.get('href', '') for s in aIds for a in self.oMsgs[s]['att'])
            aPrs = sorted({int(x) for x in re.findall(r'/pull/(\d+)', sText)} |
                          {int(x) for x in re.findall(r'\bPRs? #(\d+)', sText)})
            aTimes = [self.oMsgs[s]['t'] for s in aIds]
            sMdName = 'thread-%02d-%s.md' % (iIndex + 1, fsSlug(dSession.get('title', sId)))
            self.aThreads.append({'id': sId, 'title': dSession.get('title', sId), 'state': dSession.get('state', ''),
                                  'created': (self.oMsgs[sId]['t'] if sId in self.oMsgs else dSession.get('created_at')),
                                  'last': max(aTimes) if aTimes else dSession.get('last_activity_at'),
                                  'resolved': dSession.get('resolved_at'), 'count': len(aIds), 'ids': aIds,
                                  'prs': aPrs, 'mdName': sMdName})
        self.aChat = sorted([s for s in self.oChatIds if s in self.oMsgs and self.oRaw[s].get('thread_id', s) == s],
                            key=lambda s: (self.oMsgs[s]['t'], s))

    def fMapUploads(self):
        """Attaches each upload to the user message sent at the same moment."""
        aUsers = sorted((d for d in self.aMsgs if d['author'] == 'user'), key=lambda d: d['t'])
        for sPath, sFull in self.aUploads:
            dFile = self.oFileByPath[sPath]
            fTime = dFile['mtime']
            dBest = None
            fBest = None
            for dMsg in aUsers:
                fMsg = datetime.datetime.strptime(dMsg['t'][:19], '%Y-%m-%dT%H:%M:%S').replace(
                    tzinfo=datetime.timezone.utc).timestamp()
                fDelta = fMsg - fTime
                if -5 <= fDelta <= 900 and (fBest is None or abs(fDelta) < abs(fBest)):
                    dBest, fBest = dMsg, fDelta
            if dBest:
                dBest['att'].append({'kind': 'file', 'name': dFile['name'], 'path': sPath, 'est': True})
                dFile['refs'].append(dBest['id'])

    # ---- Markdown ----------------------------------------------------------
    def fsMsgMarkdown(self, dMsg):
        sWho = dMsg.get('name') or ('Claude' if dMsg['author'] == 'agent' else dMsg['author'])
        aOut = ['###### %s %s | %s | %s | %s\u27E7' % (sMsgMark, dMsg['id'], fsLocal(dMsg['t']), dMsg['author'], sWho)]
        if dMsg.get('sys'):
            sBody = dMsg['label']
            if dMsg.get('ref') and dMsg['ref'] in self.oThreadById:
                sBody += ' ' + self.oThreadById[dMsg['ref']]['title']
            if dMsg['sBody'] and dMsg['sys'] in ('status', 'send_message', 'ask_decision', 'onboarding'):
                sBody = dMsg['sBody'] if dMsg['sys'] in ('status', 'onboarding') else dMsg['label'] + '\n\n' + dMsg['sBody']
                if dMsg['sys'] == 'status':
                    sBody = '\u2611 Checklist\n\n' + sBody
            aOut.append(sBody)
        else:
            aOut.append(dMsg['sBody'])
        if dMsg['att']:
            aOut.append(sAttMark + ' \u00b7 '.join(a['name'] for a in dMsg['att']))
        return '\n'.join(aOut) + '\n'

    def fWriteMarkdown(self):
        self.oThreadById = {d['id']: d for d in self.aThreads}
        # Plain viewer label/body for system cards.
        for dMsg in self.aMsgs:
            if dMsg.get('sys'):
                dMsg['body_md'] = dMsg['sBody'] if dMsg['sys'] in ('status', 'send_message', 'ask_decision', 'onboarding') else ''
        sHead = '<!-- %s %s -->\n' % (sAppName, sAppVersion)
        aChat = ['# %s — chat do projeto' % self.oArgs.project, '',
                 'Exportado em %s (%s). Horários em %s.' % (fsLocal(self.sExported), sAppName + ' ' + sAppVersion, sTimeZone), '']
        for sId in self.aChat:
            aChat.append(self.fsViewerMarkdown(self.oMsgs[sId]))
        self.aMarkdown.append(('md/project-chat.md', 'export/project-chat.md', '\n'.join(aChat)))
        aIndex = ['# %s — histórico do projeto' % self.oArgs.project, '',
                  'Exportado em %s · %d mensagens · %d threads.' % (fsLocal(self.sExported), len(self.aMsgs), len(self.aThreads)), '',
                  '| # | Thread | Criada | Última atividade | Estado | Msgs | PRs | Arquivo |', '|---|---|---|---|---|---|---|---|']
        for iIndex, dThread in enumerate(self.aThreads):
            aIndex.append('| %d | %s | %s | %s | %s | %d | %s | %s |' % (
                iIndex + 1, dThread['title'].replace('|', '/'), fsLocal(dThread['created'])[:16], fsLocal(dThread['last'])[:16],
                dThread['state'], dThread['count'], ' '.join('#%d' % i for i in dThread['prs']), dThread['mdName']))
            aLines = ['# %s' % dThread['title'], '',
                      '- Projeto: %s' % self.oArgs.project, '- Criada: %s' % fsLocal(dThread['created']),
                      '- Última atividade: %s' % fsLocal(dThread['last']), '- Estado: %s' % dThread['state'],
                      '- PRs: %s' % (', '.join('%s/pull/%d' % (self.oArgs.repo_url, i) for i in dThread['prs']) or '—'),
                      '- Mensagens: %d' % dThread['count'], '']
            for sId in dThread['ids']:
                aLines.append(self.fsViewerMarkdown(self.oMsgs[sId]))
            sPath = 'export/' + dThread['mdName']
            dThread['mdPath'] = sPath
            self.aMarkdown.append(('md/' + dThread['mdName'], sPath, '\n'.join(aLines)))
        aIndex += ['', 'O chat do projeto está em project-chat.md. Cada mensagem começa com uma linha',
                   '`###### %s <id> | <hora local> | <autor> | <nome>\u27E7`.' % sMsgMark]
        self.aMarkdown.insert(0, ('md/index.md', 'export/index.md', '\n'.join(aIndex)))
        del sHead

    def fsViewerMarkdown(self, dMsg):
        """Markdown of one message; the viewer reads the body back from it."""
        return self.fsMsgMarkdown(dMsg)

    # ---- HTML --------------------------------------------------------------
    def fsPickBase(self, aTexts):
        iIndex = 0
        while True:
            sBase = 'inn' if iIndex == 0 else 'inn%d' % iIndex
            if not any(('%' + sBase + '%') in s or (sBase + ':') in s for s in aTexts):
                return sBase
            iIndex += 1

    def fWriteHtml(self):
        sCss = open(os.path.join(sViewerDir, 'viewer-%s.css' % sAppVersion), encoding='utf-8').read()
        sJs = open(os.path.join(sViewerDir, 'viewer-%s.js' % sAppVersion), encoding='utf-8').read()
        aTexts = [sCss, sJs] + [b[3] for b in self.aBlocks if b[0] == 'text'] + [m[2] for m in self.aMarkdown]
        sBase = self.fsPickBase(aTexts)
        # Manifest for the viewer.
        aMdEntries = []
        for sKey, sPath, sText in self.aMarkdown:
            self.oKeys.add(sKey)
            aMdEntries.append({'url': sBase + ':' + sKey})
            dFile = {'path': sPath, 'name': sPath.rsplit('/', 1)[-1], 'size': len(sText.encode('utf-8')), 'refs': [],
                     'kind': 'text', 'mime': 'text/markdown;charset=utf-8', 'key': sKey, 'url': sBase + ':' + sKey,
                     'note': 'conversa em Markdown gerada pelo export'}
            self.aFiles.append(dFile)
        for dFile in self.aFiles:
            if dFile.get('key') and not dFile.get('url'):
                dFile['url'] = sBase + ':' + dFile['key']
        aMsgOut = []
        for dMsg in self.aMsgs:
            dOut = {k: v for k, v in dMsg.items() if k not in ('sBody', 'body_md')}
            aMsgOut.append(dOut)
        aThreadsOut = [{k: v for k, v in d.items() if k != 'mdName'} for d in self.aThreads]
        dManifest = {'format': '%s/%s' % (sAppName, sAppVersion), 'project': self.oArgs.project, 'repoUrl': self.oArgs.repo_url,
                     'exported': self.sExported, 'timeZone': sTimeZone, 'messages': aMsgOut, 'threads': aThreadsOut,
                     'chat': self.aChat, 'files': self.aFiles, 'markdown': aMdEntries}
        sManifest = json.dumps(dManifest, ensure_ascii=False, separators=(',', ':')).replace('<', '\\u003c')
        sTitle = html.escape('%s — histórico do projeto' % self.oArgs.project)
        sPage = ('<!doctype html>\n<html lang="pt-BR">\n<head>\n<meta charset="utf-8">\n'
                 '<meta name="viewport" content="width=device-width, initial-scale=1">\n'
                 '<meta name="generator" content="%s %s">\n<title>%s</title>\n'
                 '<link rel="stylesheet" href="%s:viewer.css">\n</head>\n<body>\n<div id="app"><p>Carregando…</p></div>\n'
                 '<script id="phe-data" type="application/json">%s</script>\n'
                 '<script src="%s:viewer.js"></script>\n</body>\n</html>') % (
                     sAppName, sAppVersion, sTitle, sBase, sManifest, sBase)
        sLoader = sLoaderSource.replace("var sBase = 'inn';", "var sBase = '%s';" % sBase)
        aOut = ['<html><head><meta charset="utf-8"><script>\n', sLoader, '</script></head>\n',
                '<!-- %s %s, %s: SingleFilePageCreator _AIO format. Conversations are the x-inn-text blocks '
                'with data-mime="text/markdown"; search them with any text tool. -->\n' % (sAppName, sAppVersion, self.sExported),
                '<script type="application/x-%s-html">\n' % sBase, fsBlockEscape(sPage, sBase), '\n</script>\n']

        def fBlock(sKind, sKey, sMime, sPayload, lZip):
            aOut.append('<script type="application/x-%s-%s" data-%s="%s" data-mime="%s"%s>\n%s\n</script>\n' % (
                sBase, sKind, sBase, html.escape(sKey, quote=True), html.escape(sMime, quote=True),
                ' data-z' if lZip else '', fsBlockEscape(sPayload, sBase) if sKind in ('css', 'js', 'text') else sPayload))
        fBlock('css', 'viewer.css', 'text/css', sCss, False)
        fBlock('js', 'viewer.js', 'text/javascript', sJs, False)
        for sKey, sPath, sText in self.aMarkdown:
            fBlock('text', sKey, 'text/markdown;charset=utf-8', sText, False)
        for sKind, sKey, sMime, sPayload, lZip in self.aBlocks:
            fBlock(sKind, sKey, sMime, sPayload, lZip)
        with open(self.oArgs.out_html, 'w', encoding='utf-8', newline='\n') as oFile:
            oFile.write(''.join(aOut))

    def fWriteMdFiles(self):
        if not self.oArgs.out_md:
            return
        os.makedirs(self.oArgs.out_md, exist_ok=True)
        for sKey, sPath, sText in self.aMarkdown:
            with open(os.path.join(self.oArgs.out_md, sPath.rsplit('/', 1)[-1]), 'w', encoding='utf-8', newline='\n') as oFile:
                oFile.write(sText)

    def fRun(self):
        self.sExported = self.oArgs.exported or datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
        self.fCollectFiles()
        self.fBuildModel()
        self.fWriteMarkdown()
        self.fWriteHtml()
        self.fWriteMdFiles()
        iEmbedded = sum(1 for d in self.aFiles if d.get('key'))
        print('%s %s: %d messages, %d threads, %d chat messages, %d files (%d embedded) -> %s (%.1f MB)' % (
            sAppName, sAppVersion, len(self.aMsgs), len(self.aThreads), len(self.aChat), len(self.aFiles), iEmbedded,
            self.oArgs.out_html, os.path.getsize(self.oArgs.out_html) / 1048576))


def fMain():
    oParser = argparse.ArgumentParser(description='%s %s' % (sAppName, sAppVersion))
    oSub = oParser.add_subparsers(dest='sCommand', required=True)
    oExtract = oSub.add_parser('extract', help='collect the project history from a session transcript')
    oExtract.add_argument('--transcript', required=True)
    oExtract.add_argument('--out', required=True)
    oBuild = oSub.add_parser('build', help='write the single HTML file and the Markdown files')
    oBuild.add_argument('--data', required=True)
    oBuild.add_argument('--files', required=True, help='project folder (e.g. /mnt/project-files)')
    oBuild.add_argument('--project', default='Project')
    oBuild.add_argument('--repo-url', default='')
    oBuild.add_argument('--out-html', required=True)
    oBuild.add_argument('--out-md', default='')
    oBuild.add_argument('--max-file-mb', type=float, default=16)
    oBuild.add_argument('--skip', nargs='*', default=['backups', 'exports/ProjectHistory*'])
    oBuild.add_argument('--exported', default='', help='export time (UTC ISO); default now')
    oArgs = oParser.parse_args()
    if oArgs.sCommand == 'extract':
        dData = fdExtract(oArgs.transcript)
        with open(oArgs.out, 'w', encoding='utf-8') as oFile:
            json.dump(dData, oFile, ensure_ascii=False, indent=1)
        print('%d messages, %d threads, %d project chat ids -> %s' % (
            len(dData['messages']), len(dData['threads'].get('sessions', [])), len(dData['project_chat_ids']), oArgs.out))
    else:
        CExport(oArgs).fRun()


if __name__ == '__main__':
    fMain()
