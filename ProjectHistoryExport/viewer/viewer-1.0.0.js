// ProjectHistoryExport viewer: index, threads, files and full-text search,
// built from the manifest (#phe-data) and the embedded Markdown files.
(function () {
    'use strict';
    var oData = JSON.parse(document.getElementById('phe-data').textContent);
    var oApp = document.getElementById('app');
    var oMsgs = {};          // id -> message (manifest entry + body)
    var oThreads = {};       // id -> thread
    var oFiles = {};         // key -> file entry
    var oFileByPath = {};    // project path -> file entry
    var oFileText = {};      // key -> text (loaded on demand)
    var aSearchIndex = [];   // {sKind, sId, sNorm, sText}
    var lShowSystem = fsStore('phe-system') !== '0';
    var sTz = oData.timeZone || 'America/Sao_Paulo';

    // ---------------------------------------------------------------- helpers
    function fsStore(sKey, sValue) {
        try {
            if (sValue === undefined) {
                return localStorage.getItem(sKey);
            }
            localStorage.setItem(sKey, sValue);
        } catch (oError) { }
        return null;
    }

    function fsEsc(sText) {
        return String(sText).replace(/&/g, '&amp;').replace(/</g, '&lt;')
            .replace(/>/g, '&gt;').replace(/"/g, '&quot;');
    }

    // Lower case without accents, for search.
    function fsNorm(sText) {
        return String(sText).normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
    }

    var oFmt = null;
    function fsTime(sIso, lShort) {
        if (!sIso) {
            return '';
        }
        try {
            if (!oFmt) {
                oFmt = new Intl.DateTimeFormat('pt-BR', {timeZone: sTz, year: 'numeric', month: '2-digit',
                    day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit', hour12: false});
            }
            var oParts = {};
            oFmt.formatToParts(new Date(sIso)).forEach(function (oPart) {
                oParts[oPart.type] = oPart.value;
            });
            var sDate = oParts.year + '-' + oParts.month + '-' + oParts.day;
            return lShort ? sDate : sDate + ' ' + oParts.hour + ':' + oParts.minute + ':' + oParts.second;
        } catch (oError) {
            return sIso.replace('T', ' ').replace('Z', ' UTC');
        }
    }

    function fsSize(iBytes) {
        if (iBytes < 1024) {
            return iBytes + ' B';
        }
        if (iBytes < 1048576) {
            return (iBytes / 1024).toFixed(1) + ' KB';
        }
        return (iBytes / 1048576).toFixed(1) + ' MB';
    }

    function fsFileHref(sPath) {
        return '#/f/' + encodeURIComponent(sPath);
    }

    function fsMsgHref(sId) {
        var oMsg = oMsgs[sId];
        if (!oMsg) {
            return '#/';
        }
        if (oMsg.sScope === 'chat') {
            return '#/c/' + sId;
        }
        return '#/t/' + oMsg.sThread + '/' + sId;
    }

    // ---------------------------------------------------------------- Markdown
    // Small Markdown renderer (headings, lists, quotes, code, tables, links,
    // emphasis). Input is escaped first, so message text can never inject HTML.
    function fsInline(sText) {
        var aCode = [];
        sText = sText.replace(/`([^`]+)`/g, function (sAll, sCode) {
            aCode.push('<code>' + sCode + '</code>');
            return '\u0001' + (aCode.length - 1) + '\u0001';
        });
        sText = sText.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, function (sAll, sLabel, sUrl) {
            return '<a href="' + fsLinkHref(sUrl) + '"' + fsLinkTarget(sUrl) + '>' + sLabel + '</a>';
        });
        sText = sText.replace(/(^|[\s(])(https?:\/\/[^\s<)]+[^\s<).,;:!?'"])/g, function (sAll, sLead, sUrl) {
            return sLead + '<a href="' + sUrl + '" target="_blank" rel="noopener">' + sUrl + '</a>';
        });
        sText = sText.replace(/@&quot;(\/mnt\/project-files\/[^&]+?)&quot;/g, function (sAll, sPath) {
            return '<a href="' + fsLinkHref(sPath) + '">@' + sPath.replace(/^\/mnt\/project-files\//, '') + '</a>';
        });
        sText = sText.replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
            .replace(/(^|[^\w*])\*([^*\s][^*]*?)\*(?!\w)/g, '$1<em>$2</em>')
            .replace(/(^|[^\w])_([^_\s][^_]*?)_(?!\w)/g, '$1<em>$2</em>')
            .replace(/~~([^~]+)~~/g, '<del>$1</del>');
        return sText.replace(/\u0001(\d+)\u0001/g, function (sAll, sIndex) {
            return aCode[+sIndex];
        });
    }

    function fsLinkHref(sUrl) {
        var sRaw = sUrl.replace(/&amp;/g, '&');
        if (sRaw.indexOf('/mnt/project-files/') === 0) {
            return fsFileHref(decodeURIComponent(sRaw.slice('/mnt/project-files/'.length)));
        }
        var oMatch = /#(cmsg_[A-Za-z0-9]+)/.exec(sRaw);
        if (oMatch && oMsgs[oMatch[1]]) {
            return fsMsgHref(oMatch[1]);
        }
        return sUrl;
    }

    function fsLinkTarget(sUrl) {
        return /^https?:/.test(sUrl) ? ' target="_blank" rel="noopener"' : '';
    }

    function fsMarkdown(sSource) {
        var aLines = fsEsc(sSource).split('\n');
        var aOut = [];
        var aPara = [];
        var aList = [];   // stack of 'ul'/'ol'
        var i = 0;
        function fFlushPara() {
            if (aPara.length) {
                aOut.push('<p>' + aPara.map(fsInline).join('<br>') + '</p>');
                aPara = [];
            }
        }
        function fCloseLists(iDepth) {
            while (aList.length > iDepth) {
                aOut.push('</li></' + aList.pop() + '>');
            }
        }
        while (i < aLines.length) {
            var sLine = aLines[i];
            var oMatch;
            if ((oMatch = /^(\s*)```(.*)$/.exec(sLine))) {
                fFlushPara();
                fCloseLists(0);
                var aCode = [];
                i++;
                while (i < aLines.length && !/^\s*```\s*$/.test(aLines[i])) {
                    aCode.push(aLines[i]);
                    i++;
                }
                aOut.push('<pre class="code"><code>' + aCode.join('\n') + '</code></pre>');
                i++;
                continue;
            }
            if (/^\s*$/.test(sLine)) {
                fFlushPara();
                if (aList.length && i + 1 < aLines.length && /^\s*([-*+]|\d+[.)])\s/.test(aLines[i + 1])) {
                    i++;
                    continue;
                }
                fCloseLists(0);
                i++;
                continue;
            }
            if ((oMatch = /^(#{1,6})\s+(.*)$/.exec(sLine))) {
                fFlushPara();
                fCloseLists(0);
                var iLevel = Math.min(oMatch[1].length + 2, 6);
                aOut.push('<h' + iLevel + '>' + fsInline(oMatch[2]) + '</h' + iLevel + '>');
                i++;
                continue;
            }
            if (/^\s*([-*_])(\s*\1){2,}\s*$/.test(sLine)) {
                fFlushPara();
                fCloseLists(0);
                aOut.push('<hr>');
                i++;
                continue;
            }
            if (/^&gt;/.test(sLine)) {
                fFlushPara();
                fCloseLists(0);
                var aQuote = [];
                while (i < aLines.length && /^&gt;/.test(aLines[i])) {
                    aQuote.push(aLines[i].replace(/^&gt;\s?/, ''));
                    i++;
                }
                aOut.push('<blockquote>' + fsMarkdownEscaped(aQuote.join('\n')) + '</blockquote>');
                continue;
            }
            if (/^\s*\|.*\|\s*$/.test(sLine) && i + 1 < aLines.length && /^\s*\|[\s:|-]+\|\s*$/.test(aLines[i + 1])) {
                fFlushPara();
                fCloseLists(0);
                var fCells = function (sRow) {
                    return sRow.trim().replace(/^\||\|$/g, '').split('|').map(function (sCell) {
                        return fsInline(sCell.trim());
                    });
                };
                var aHtml = ['<table><thead><tr><th>' + fCells(sLine).join('</th><th>') + '</th></tr></thead><tbody>'];
                i += 2;
                while (i < aLines.length && /^\s*\|.*\|\s*$/.test(aLines[i])) {
                    aHtml.push('<tr><td>' + fCells(aLines[i]).join('</td><td>') + '</td></tr>');
                    i++;
                }
                aOut.push(aHtml.join('') + '</tbody></table>');
                continue;
            }
            if ((oMatch = /^(\s*)([-*+]|\d+[.)])\s+(.*)$/.exec(sLine))) {
                fFlushPara();
                var iDepth = Math.floor(oMatch[1].replace(/\t/g, '    ').length / 2) + 1;
                var sType = /\d/.test(oMatch[2]) ? 'ol' : 'ul';
                if (iDepth > aList.length + 1) {
                    iDepth = aList.length + 1;
                }
                if (aList.length >= iDepth) {
                    fCloseLists(iDepth);
                    if (aList[iDepth - 1] !== sType) {
                        fCloseLists(iDepth - 1);
                    } else {
                        aOut.push('</li><li>' + fsInline(oMatch[3]));
                        i++;
                        continue;
                    }
                }
                aList.push(sType);
                aOut.push('<' + sType + '><li>' + fsInline(oMatch[3]));
                i++;
                continue;
            }
            if (aList.length && /^\s+\S/.test(sLine)) {
                aOut.push('<br>' + fsInline(sLine.trim()));
                i++;
                continue;
            }
            fCloseLists(0);
            aPara.push(sLine);
            i++;
        }
        fFlushPara();
        fCloseLists(0);
        return aOut.join('\n');
    }

    // Same renderer on text that is already escaped (blockquote contents).
    function fsMarkdownEscaped(sEscaped) {
        var oBox = document.createElement('textarea');
        oBox.innerHTML = sEscaped;
        return fsMarkdown(oBox.value);
    }

    // ---------------------------------------------------------------- loading
    function fpText(sUrl) {
        return fetch(sUrl).then(function (oResponse) {
            return oResponse.text();
        }).catch(function () {
            return new Promise(function (fResolve, fReject) {
                var oXhr = new XMLHttpRequest();
                oXhr.open('GET', sUrl);
                oXhr.onload = function () { fResolve(oXhr.responseText); };
                oXhr.onerror = fReject;
                oXhr.send();
            });
        });
    }

    // Splits one embedded Markdown file into messages by their header lines.
    var reHead = /^###### ⟦msg (cmsg_[A-Za-z0-9]+) \|[^\n]*⟧[ \t]*$/gm;
    function fParseMarkdown(sText) {
        var aHeads = [];
        var oMatch;
        reHead.lastIndex = 0;
        while ((oMatch = reHead.exec(sText))) {
            aHeads.push({sId: oMatch[1], iStart: oMatch.index, iBody: oMatch.index + oMatch[0].length});
        }
        aHeads.forEach(function (oHead, iIndex) {
            var iEnd = iIndex + 1 < aHeads.length ? aHeads[iIndex + 1].iStart : sText.length;
            var sBody = sText.slice(oHead.iBody, iEnd).replace(/^\n/, '').replace(/\n+$/, '');
            sBody = sBody.replace(/\n*\u2042 anexos: [^\n]*$/, '');
            if (oMsgs[oHead.sId]) {
                oMsgs[oHead.sId].body = sBody;
            }
        });
    }

    function fpLoad() {
        oData.files.forEach(function (oFile) {
            oFiles[oFile.key] = oFile;
            oFileByPath[oFile.path] = oFile;
        });
        oData.messages.forEach(function (oMsg) {
            oMsgs[oMsg.id] = oMsg;
            oMsg.body = '';
        });
        oData.threads.forEach(function (oThread) {
            oThreads[oThread.id] = oThread;
        });
        return Promise.all(oData.markdown.map(function (oMd) {
            return fpText(oMd.url).then(fParseMarkdown);
        })).then(function () {
            oData.messages.forEach(function (oMsg) {
                var sText = oMsg.body + ' ' + (oMsg.name || '') + ' ' +
                    (oMsg.att || []).map(function (oAtt) { return oAtt.name; }).join(' ');
                aSearchIndex.push({sKind: 'msg', sId: oMsg.id, sNorm: fsNorm(sText), sText: oMsg.body});
            });
        });
    }

    function fpFileText(oFile) {
        if (oFileText[oFile.key] !== undefined) {
            return Promise.resolve(oFileText[oFile.key]);
        }
        return fpText(oFile.url).then(function (sText) {
            oFileText[oFile.key] = sText;
            return sText;
        });
    }

    // ---------------------------------------------------------------- rendering
    function fsAuthor(oMsg) {
        if (oMsg.author === 'user') {
            return fsEsc(oMsg.name || 'user');
        }
        return oMsg.sScope === 'chat' ? 'Claude (coordenador)' : 'Claude';
    }

    function fsAttachments(oMsg) {
        if (!oMsg.att || !oMsg.att.length) {
            return '';
        }
        return '<div class="atts">' + oMsg.att.map(function (oAtt) {
            if (oAtt.kind === 'link') {
                return '<a class="att" href="' + fsEsc(oAtt.href) + '" target="_blank" rel="noopener">🔗 ' + fsEsc(oAtt.name) + '</a>';
            }
            var oFile = oFileByPath[oAtt.path];
            var sNote = oAtt.est ? ' <span class="muted" title="Associado pela data do envio">(estimado)</span>' : '';
            if (!oFile) {
                return '<span class="att missing" title="Arquivo não encontrado na pasta do projeto">📎 ' + fsEsc(oAtt.name) + ' (ausente)</span>';
            }
            var sThumb = oFile.kind === 'img' ? '<img src="' + oFile.url + '" alt="" loading="lazy">' : '📎 ';
            return '<a class="att' + (oFile.kind === 'img' ? ' img' : '') + '" href="' + fsFileHref(oFile.path) + '">' + sThumb +
                fsEsc(oAtt.name) + (oFile.skipped ? ' (não embutido)' : '') + '</a>' + sNote;
        }).join('') + '</div>';
    }

    function fsReactions(oMsg) {
        if (!oMsg.reactions || !oMsg.reactions.length) {
            return '';
        }
        return '<div class="reacts">' + oMsg.reactions.map(function (oReact) {
            return '<span class="react" title="' + fsEsc((oReact.by || []).join(', ')) + '">' + fsEsc(oReact.emoji) +
                (oReact.count > 1 ? ' ' + oReact.count : '') + '</span>';
        }).join('') + '</div>';
    }

    function fsMessage(oMsg, lInChat) {
        var sCls = 'msg ' + (oMsg.author === 'user' ? 'user' : 'agent');
        var sMeta = '<a class="time" href="' + fsMsgHref(oMsg.id) + '" title="' + fsEsc(oMsg.t) + '">' + fsTime(oMsg.t) + '</a>' +
            (oMsg.edited ? ' <span class="muted" title="' + fsEsc(fsTime(oMsg.edited)) + '">(editada)</span>' : '');
        if (oMsg.sys) {
            var sExtra = '';
            if (oMsg.sys === 'thread_started' && oThreads[oMsg.ref]) {
                sExtra = ' <a href="#/t/' + oMsg.ref + '">' + fsEsc(oThreads[oMsg.ref].title) + '</a>';
            } else if (oMsg.sys === 'message_routed' && oThreads[oMsg.ref]) {
                sExtra = ' <a href="#/t/' + oMsg.ref + '">' + fsEsc(oThreads[oMsg.ref].title) + '</a>';
            }
            var sBody = oMsg.sys === 'status' || oMsg.sys === 'send_message' || oMsg.sys === 'ask_decision' || oMsg.sys === 'onboarding'
                ? '<details><summary>' + fsEsc(oMsg.label) + sExtra + '</summary><div class="md">' + fsMarkdown(oMsg.body) + '</div></details>'
                : '<span>' + fsEsc(oMsg.label) + '</span>' + sExtra;
            return '<div class="sys' + (lShowSystem ? '' : ' hidden') + '" id="' + oMsg.id + '">' + sMeta + ' ' + sBody + '</div>';
        }
        var sRoot = oMsg.root && oThreads[oMsg.id] && lInChat
            ? '<div class="threadlink">🧵 <a href="#/t/' + oMsg.id + '">' + fsEsc(oThreads[oMsg.id].title) + '</a> · ' +
              oThreads[oMsg.id].count + ' mensagens</div>' : '';
        return '<div class="' + sCls + '" id="' + oMsg.id + '"><div class="head"><b>' + fsAuthor(oMsg) + '</b> ' + sMeta + '</div>' +
            '<div class="md">' + (oMsg.body ? fsMarkdown(oMsg.body) : '<span class="muted">(sem texto)</span>') + '</div>' +
            fsAttachments(oMsg) + fsReactions(oMsg) + sRoot + '</div>';
    }

    function fsToolbar(sTitle, sCrumb) {
        return '<header class="bar"><a class="home" href="#/">' + fsEsc(oData.project) + '</a>' + (sCrumb || '') +
            '<form class="search" onsubmit="return false"><input id="q" type="search" placeholder="Buscar em todas as mensagens…" ' +
            'value="' + fsEsc(sLastQuery) + '"></form>' +
            '<label class="tog"><input type="checkbox" id="sys"' + (lShowSystem ? ' checked' : '') + '> eventos</label></header>' +
            (sTitle ? '<h1>' + sTitle + '</h1>' : '');
    }

    function fsStateLabel(sState) {
        return {done: 'concluída', working: 'em andamento', blocked: 'aguardando', review_ready: 'para revisão',
            failed: 'falhou', stopped: 'parada'}[sState] || sState || '';
    }

    function fRenderIndex() {
        var aRows = oData.threads.slice().sort(function (oA, oB) {
            return oA.created < oB.created ? -1 : 1;
        }).map(function (oThread) {
            var sPrs = (oThread.prs || []).map(function (iPr) {
                return '<a href="' + fsEsc(oData.repoUrl) + '/pull/' + iPr + '" target="_blank" rel="noopener">#' + iPr + '</a>';
            }).join(' ');
            return '<tr><td><a href="#/t/' + oThread.id + '">' + fsEsc(oThread.title) + '</a></td><td>' + fsTime(oThread.created, true) +
                '</td><td>' + fsTime(oThread.last, true) + '</td><td><span class="state ' + fsEsc(oThread.state) + '">' +
                fsStateLabel(oThread.state) + '</span></td><td class="num">' + oThread.count + '</td><td>' + sPrs + '</td></tr>';
        });
        var aChat = oData.chat.map(function (sId) {
            return fsMessage(oMsgs[sId], true);
        });
        oApp.innerHTML = fsToolbar(fsEsc(oData.project)) +
            '<p class="muted">Exportado em ' + fsTime(oData.exported) + ' (' + fsEsc(sTz) + ') · ' + oData.messages.length +
            ' mensagens · ' + oData.threads.length + ' threads · <a href="#/files">' + oData.files.length + ' arquivos</a></p>' +
            '<h2>Threads</h2><div class="tablewrap"><table class="threads"><thead><tr><th>Título</th><th>Criada</th><th>Última atividade</th>' +
            '<th>Estado</th><th>Msgs</th><th>PRs</th></tr></thead><tbody>' + aRows.join('') + '</tbody></table></div>' +
            '<h2>Chat do projeto</h2><div class="stream">' + aChat.join('') + '</div>';
    }

    function fRenderThread(sId, sMsgId) {
        var oThread = oThreads[sId];
        if (!oThread) {
            oApp.innerHTML = fsToolbar('Thread não encontrada');
            return;
        }
        var sPrs = (oThread.prs || []).map(function (iPr) {
            return '<a href="' + fsEsc(oData.repoUrl) + '/pull/' + iPr + '" target="_blank" rel="noopener">PR #' + iPr + '</a>';
        }).join(' · ');
        oApp.innerHTML = fsToolbar(fsEsc(oThread.title), ' › thread') +
            '<p class="muted">Criada ' + fsTime(oThread.created) + ' · última atividade ' + fsTime(oThread.last) + ' · ' +
            '<span class="state ' + fsEsc(oThread.state) + '">' + fsStateLabel(oThread.state) + '</span>' + (sPrs ? ' · ' + sPrs : '') +
            ' · <a href="' + fsFileHref(oThread.mdPath) + '">Markdown</a></p>' +
            '<div class="stream">' + oThread.ids.map(function (sMsg) {
                return fsMessage(oMsgs[sMsg]);
            }).join('') + '</div>';
        fFocus(sMsgId);
    }

    function fFocus(sMsgId) {
        if (!sMsgId) {
            window.scrollTo(0, 0);
            return;
        }
        var oNode = document.getElementById(sMsgId);
        if (oNode) {
            if (oNode.classList.contains('hidden')) {
                oNode.classList.remove('hidden');
            }
            oNode.classList.add('focus');
            oNode.scrollIntoView({block: 'center'});
        }
    }

    function fRenderFiles() {
        var aRows = oData.files.slice().sort(function (oA, oB) {
            return oA.path < oB.path ? -1 : 1;
        }).map(function (oFile) {
            return '<tr><td><a href="' + fsFileHref(oFile.path) + '">' + fsEsc(oFile.path) + '</a></td><td>' + fsEsc(oFile.kind) +
                '</td><td class="num">' + fsSize(oFile.size) + '</td><td>' + (oFile.refs || []).length + '</td></tr>';
        });
        oApp.innerHTML = fsToolbar('Arquivos', ' › arquivos') +
            '<p class="muted">Texto embutido como texto puro; imagens e binários em base64. Uploads sem nome receberam um nome descritivo.</p>' +
            '<div class="tablewrap"><table class="threads"><thead><tr><th>Arquivo</th><th>Tipo</th><th>Tamanho</th><th>Citado em</th></tr></thead><tbody>' +
            aRows.join('') + '</tbody></table></div>';
    }

    function fRenderFile(sPath) {
        var oFile = oFileByPath[sPath];
        if (!oFile) {
            oApp.innerHTML = fsToolbar(fsEsc(sPath), ' › arquivo') +
                '<p>Este arquivo não está no export (renomeado ou removido da pasta do projeto).</p>';
            return;
        }
        var sRefs = (oFile.refs || []).map(function (sId) {
            var oMsg = oMsgs[sId];
            return oMsg ? '<li><a href="' + fsMsgHref(sId) + '">' + fsTime(oMsg.t) + ' — ' + fsAuthor(oMsg) + '</a> ' +
                fsEsc((oMsg.sThread && oThreads[oMsg.sThread] ? oThreads[oMsg.sThread].title : 'chat do projeto')) + '</li>' : '';
        }).join('');
        var sHead = fsToolbar(fsEsc(oFile.name), ' › <a href="#/files">arquivos</a>') +
            '<p class="muted">' + fsEsc(oFile.path) + ' · ' + fsSize(oFile.size) + (oFile.note ? ' · ' + fsEsc(oFile.note) : '') +
            (oFile.url ? ' · <a id="dl" href="' + oFile.url + '" download="' + fsEsc(oFile.name) + '">baixar</a>' : '') + '</p>' +
            (sRefs ? '<details class="refs"><summary>Citado em ' + oFile.refs.length + ' mensagem(ns)</summary><ul>' + sRefs + '</ul></details>' : '');
        if (!oFile.url) {
            oApp.innerHTML = sHead + '<p>Não embutido no export.</p>';
            return;
        }
        if (oFile.kind === 'img') {
            oApp.innerHTML = sHead + '<p><img class="full" src="' + oFile.url + '" alt=""></p>';
        } else if (oFile.kind === 'media' && /^(video|audio)\//.test(oFile.mime)) {
            var sTag = oFile.mime.indexOf('audio') === 0 ? 'audio' : 'video';
            oApp.innerHTML = sHead + '<p><' + sTag + ' class="full" controls src="' + oFile.url + '"></' + sTag + '></p>' +
                '<p class="muted">Se o navegador não tocar este formato, use "baixar".</p>';
        } else if (oFile.kind === 'text') {
            oApp.innerHTML = sHead + '<pre class="file">carregando…</pre>';
            fpFileText(oFile).then(function (sText) {
                var oPre = oApp.querySelector('pre.file');
                if (oPre) {
                    oPre.textContent = sText;
                }
                // Text blocks lose CR when the page is parsed: the download gives CRLF back.
                if (oFile.eol === 'crlf') {
                    var oLink = document.getElementById('dl');
                    if (oLink) {
                        oLink.href = URL.createObjectURL(new Blob([sText.replace(/\n/g, '\r\n')], {type: oFile.mime}));
                    }
                }
            });
        } else {
            oApp.innerHTML = sHead + '<p>Arquivo binário: use "baixar".</p>';
        }
    }

    // ---------------------------------------------------------------- search
    var sLastQuery = '';
    function faTerms(sQuery) {
        var aTerms = [];
        sQuery.replace(/"([^"]+)"|(\S+)/g, function (sAll, sPhrase, sWord) {
            aTerms.push(fsNorm(sPhrase || sWord));
            return sAll;
        });
        return aTerms;
    }

    function fsSnippet(sText, aTerms) {
        var sNorm = fsNorm(sText);
        var iPos = sNorm.indexOf(aTerms[0]);
        var iStart = Math.max(0, iPos - 80);
        var sPart = sText.slice(iStart, iStart + 260);
        var sOut = fsEsc(sPart);
        aTerms.forEach(function (sTerm) {
            // Highlight on the normalized copy so accents do not matter.
            var sPartNorm = fsNorm(sPart);
            var aHits = [];
            var iAt = sPartNorm.indexOf(sTerm);
            while (iAt >= 0 && sTerm) {
                aHits.push(iAt);
                iAt = sPartNorm.indexOf(sTerm, iAt + sTerm.length);
            }
            if (aHits.length) {
                var sBuilt = '';
                var iLast = 0;
                aHits.forEach(function (iHit) {
                    sBuilt += fsEsc(sPart.slice(iLast, iHit)) + '<mark>' + fsEsc(sPart.slice(iHit, iHit + sTerm.length)) + '</mark>';
                    iLast = iHit + sTerm.length;
                });
                sOut = sBuilt + fsEsc(sPart.slice(iLast));
                sPart = null;
            }
        });
        return (iStart > 0 ? '… ' : '') + sOut + (iStart + 260 < sText.length ? ' …' : '');
    }

    function fRenderSearch(sQuery, lFiles) {
        sLastQuery = sQuery;
        var aTerms = faTerms(sQuery);
        var aHits = [];
        if (aTerms.length) {
            aSearchIndex.forEach(function (oEntry) {
                for (var i = 0; i < aTerms.length; i++) {
                    if (oEntry.sNorm.indexOf(aTerms[i]) < 0) {
                        return;
                    }
                }
                aHits.push(oEntry);
            });
        }
        var sHtml = fsToolbar('Busca: ' + fsEsc(sQuery), ' › busca') +
            '<p class="muted">' + aHits.length + ' mensagem(ns). Termos separados por espaço (todos precisam aparecer); use aspas para frase; acentos e maiúsculas são ignorados. ' +
            '<label><input type="checkbox" id="qf"' + (lFiles ? ' checked' : '') + '> buscar também nos arquivos de texto</label></p><ol class="hits">' +
            aHits.slice(0, 500).map(function (oEntry) {
                var oMsg = oMsgs[oEntry.sId];
                var sWhere = oMsg.sScope === 'chat' ? 'chat do projeto' : (oThreads[oMsg.sThread] || {}).title;
                return '<li><a href="' + fsMsgHref(oMsg.id) + '"><b>' + fsEsc(sWhere || '') + '</b> · ' + fsAuthor(oMsg) + ' · ' +
                    fsTime(oMsg.t) + '</a><div class="snip">' + fsSnippet(oEntry.sText || oMsg.label || '', aTerms) + '</div></li>';
            }).join('') + '</ol>' + (aHits.length > 500 ? '<p class="muted">Mostrando as 500 primeiras.</p>' : '') +
            '<div id="filehits"></div>';
        oApp.innerHTML = sHtml;
        if (lFiles && aTerms.length) {
            var aText = oData.files.filter(function (oFile) {
                return oFile.kind === 'text' && oFile.url;
            });
            Promise.all(aText.map(fpFileText)).then(function () {
                var aFound = aText.filter(function (oFile) {
                    var sNorm = fsNorm(oFileText[oFile.key]);
                    return aTerms.every(function (sTerm) { return sNorm.indexOf(sTerm) >= 0; });
                });
                var oBox = document.getElementById('filehits');
                if (oBox) {
                    oBox.innerHTML = '<h2>Arquivos (' + aFound.length + ')</h2><ol class="hits">' + aFound.map(function (oFile) {
                        return '<li><a href="' + fsFileHref(oFile.path) + '"><b>' + fsEsc(oFile.path) + '</b></a><div class="snip">' +
                            fsSnippet(oFileText[oFile.key], aTerms) + '</div></li>';
                    }).join('') + '</ol>';
                }
            });
        }
        var oInput = document.getElementById('q');
        if (oInput) {
            oInput.focus();
            oInput.setSelectionRange(oInput.value.length, oInput.value.length);
        }
    }

    // ---------------------------------------------------------------- routing
    function fRoute() {
        var sHash = location.hash.replace(/^#\/?/, '');
        var aParts = sHash.split('/');
        if (aParts[0] === 't') {
            fRenderThread(aParts[1], aParts[2]);
        } else if (aParts[0] === 'c') {
            fRenderIndex();
            fFocus(aParts[1]);
        } else if (aParts[0] === 'f') {
            fRenderFile(decodeURIComponent(aParts.slice(1).join('/')));
            window.scrollTo(0, 0);
        } else if (aParts[0] === 'files') {
            fRenderFiles();
        } else if (aParts[0] === 's') {
            var sRest = aParts.slice(1).join('/');
            var lFiles = sRest.indexOf('files:') === 0;
            fRenderSearch(decodeURIComponent(lFiles ? sRest.slice(6) : sRest), lFiles);
        } else {
            fRenderIndex();
            window.scrollTo(0, 0);
        }
        document.title = (document.querySelector('h1') || {}).textContent || oData.project;
    }

    var iTimer = 0;
    document.addEventListener('input', function (oEvent) {
        if (oEvent.target.id === 'q') {
            clearTimeout(iTimer);
            var sValue = oEvent.target.value;
            iTimer = setTimeout(function () {
                var oFiles = document.getElementById('qf');
                var sHash = sValue.trim() ? '#/s/' + (oFiles && oFiles.checked ? 'files:' : '') + encodeURIComponent(sValue) : '#/';
                history.replaceState(null, '', sHash);
                fRoute();
            }, 250);
        }
    });
    document.addEventListener('change', function (oEvent) {
        if (oEvent.target.id === 'sys') {
            lShowSystem = oEvent.target.checked;
            fsStore('phe-system', lShowSystem ? '1' : '0');
            Array.prototype.forEach.call(document.querySelectorAll('.sys'), function (oNode) {
                oNode.classList.toggle('hidden', !lShowSystem);
            });
        } else if (oEvent.target.id === 'qf') {
            location.hash = '#/s/' + (oEvent.target.checked ? 'files:' : '') + encodeURIComponent(sLastQuery);
        }
    });
    document.addEventListener('keydown', function (oEvent) {
        if (oEvent.key === '/' && document.activeElement.tagName !== 'INPUT') {
            oEvent.preventDefault();
            document.getElementById('q').focus();
        }
    });
    window.addEventListener('hashchange', fRoute);

    fpLoad().then(fRoute).catch(function (oError) {
        oApp.innerHTML = '<pre>Falha ao carregar o histórico: ' + fsEsc(oError) + '</pre>';
    });
})();
