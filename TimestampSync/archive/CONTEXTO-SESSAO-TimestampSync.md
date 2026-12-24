# TimestampSync — contexto para continuar em uma nova sessão

Cole este arquivo, ou anexe-o, no início de uma nova conversa com o Claude (no app, no navegador ou no celular). Anexe junto o script atual, `TimestampSync-1.18.0-20261203.ahk`. Se o cliente aceitar, anexe também o `TimestampSync.ico`.

> Instrução ao Claude: este documento resume uma sessão anterior longa. Continue o trabalho a partir daqui, respondendo em português do Brasil. O script anexado é a fonte da verdade: o cabeçalho dele lista todas as funcionalidades implementadas.

---

## 1. O que é o projeto

Script **AutoHotkey v2** com interface gráfica, chamado **TimestampSync**. Ele copia as datas de **modificação** e de **criação** dos arquivos de uma árvore de origem para uma árvore de destino com estrutura equivalente.

- **Versão atual:** 1.18.0, de 2026-12-03 (`TimestampSync-1.18.0-20261203.ahk`).
- **Pasta do projeto no PC:** `D:\downloads\TimestampSync`, com uma cópia em `D:\desktop\TimestampSync`.
- **Outros arquivos:**
  - todas as versões anteriores, da 1.7.1 em diante;
  - `TimestampSync.ico`, o ícone: um relógio com o símbolo "=", legível em 16 px;
  - `TimestampSync_icone_preview.png`;
  - `gerar_icone-1.6.0-20261018.ps1`, o gerador do ícone.

## 2. Funcionalidades principais (resumo; a lista completa está no cabeçalho do script)

**Varredura e comparação**
- Varre a origem recursivamente e monta uma listagem com caminho relativo, tamanho, data de modificação e data de criação (frações de segundo preservadas). A listagem pode ser exportada e carregada depois.
- Compara a listagem com o destino e mostra o resultado em uma grade preenchida ao vivo.
- Filtro de tamanho (mín./máx., inclusivos, como no FastCopy): só os arquivos dentro da faixa são comparados. Aceita bytes ou sufixos k, m, g, t, p (exibidos em minúsculas; separador de milhar só quando o campo não está em foco), conforme o sistema de unidades escolhido; os botões ▲▼ trocam o múltiplo mantendo o valor exato, só quando o resultado é inteiro, décimo ou quarto exato (0,1, 0,2, 0,25, 0,3…; sem arredondar; senão não fazem nada). Ex.: 1,3g ▼ dá 1.331,2m no binário e 1.300m no SI. Mudar o filtro depois de comparar atualiza a grade sem varrer de novo (só compara os arquivos que entraram na faixa e nunca foram comparados).
- Na grade, cada linha tem uma caixa de marcação; as datas são aplicadas só às linhas marcadas. O botão "Alternar selecionadas" inverte a marcação das linhas selecionadas.
- Caminhos longos são tratados com os prefixos `\\?\` e `\\?\UNC\`.
- Opção de seguir symlinks e junctions (desligada por padrão). As datas são sempre gravadas no próprio link, nunca no alvo.

**Filtros (1.18.0)**
- Mesma sintaxe do ChecksumSidecars e do ArchiveRepacker: linha comum = inclusão, linha iniciada por `-` ou `!` = exclusão (exclusões prevalecem). Com alguma inclusão, só os itens que combinam são comparados/exportados; inclusão de pasta leva a pasta e todo o conteúdo.
- Exclusões valem na varredura e de novo ao comparar/exportar; inclusões só ao comparar/exportar (sem nova varredura).
- Listagens e estados antigos (só exclusões, sem prefixo) carregam as regras como linhas `-`.
- `TimestampSync.ini` ao lado do script lembra só a última origem, o último destino e a caixa de filtros (pedido do Rafael: nada além disso).

**Exclusões**
- Por padrão de texto (pastas terminam com `\`), por seleção de arquivos ou pastas, e por revisão em árvore depois da varredura.
- Quando a origem é a raiz de um volume, `System Volume Information\` e `$RECYCLE.BIN\` entram como exclusões padrão.

**Opções**
- Arquivos só online (OneDrive, Dropbox, Google Drive) incluídos ou não.
- Incluir pastas.
- Escolher quais datas comparar: modificação e/ou criação.
- Listar ou não os itens que faltam no destino.
- Considerar frações de segundo (desligado por padrão).

**Diferenças de data**
- Detecta diferenças em horas inteiras, que costumam indicar fuso ou horário de verão; botões de ±1 h ajustam a tolerância.
- Tolerância FAT de +2 s.

**Verificação de conteúdo**
- Compara os 512 bytes iniciais, os finais e os do meio; só calcula o hash (SHA-256 ou SHA-512) se esses blocos forem iguais.
- Verifica do menor arquivo para o maior (a grade mantém a ordem da listagem).
- Mostra o progresso como "arquivo X de Y".

**Hardlinks** (só são verificados nos arquivos com datas diferentes), com três modos:
- aplicar mesmo assim;
- não aplicar, que é o padrão;
- criar uma cópia idêntica do destino (dados, ADS, atributos estendidos, permissões, atributos e datas) e aplicar nela.

**Interface**
- Inglês ou português, sempre iniciando em inglês.
- Tamanhos em múltiplos binários (KiB, o padrão) ou SI (kB).
- Números no formato EU (1.234,56, o padrão) ou US.

**Grade**
- Linhas com fundo alternado.
- A coluna Tipo só aparece com "incluir pastas" marcado, e as colunas de data só com a opção de cada data marcada.
- Status, tamanho e datas se ajustam ao conteúdo.
- Há uma única coluna "Size"; uma diferença de tamanho é descrita nas notas.
- A coluna de tamanho ordena pelo valor real em bytes, inclusive acima de 2 GiB.
- A coluna de notas ordena pela primeira diferença de data citada, com sinal; linhas sem diferença ficam sempre no fim.
- As diferenças nas notas aparecem como `Xd Xh Xm Xs`, sem as partes zeradas.

**Botões e diálogos**
- Os botões ficam desativados enquanto faltam os requisitos, em vez de mostrar caixas de mensagem.
- Todos os diálogos são modais.
- Um botão reinicia o script como administrador (somente via UAC), mantendo os caminhos.

**Caminhos**
- Podem vir da linha de comando (posicionais, ou `/src` e `/dst`) ou de arrastar e soltar duas pastas.
- Um botão ⇅ troca origem e destino.
- Os campos têm autocompletar e ficam desativados durante a varredura.

**Outros**
- Sem ícone na bandeja.
- Exporta os resultados em TSV, com o tamanho em bytes.

## 3. Regras e convenções do usuário (obrigatórias)

**Idioma**
- Conversa em português. Cabeçalho, comentários e memórias em inglês.

**Nomes**
- Nunca use identificadores de uma letra só.
- Use prefixo de tipo em camelCase:
  - variáveis: `<tipo><Nome>`;
  - funções: `f<tipoRetorno><Nome>()`, ou `f<Nome>()` quando não retornam nada;
  - parâmetros: `p<tipo><Nome>`;
  - chaves e propriedades de objetos também levam o prefixo.
- Exceções ao prefixo:
  - nomes de controles da GUI (`edSrc`, `btnScan`, `chkMod`, `lv`…);
  - chaves gravadas em arquivos (listagem e configuração).
- Letras de tipo:
  - `s` string, `i` inteiro, `f` float (função que retorna float é `ff…`), `l` lógico;
  - `a` array; `o` objeto (inclui Map, Buffer, GUI e Func);
  - `h` handle ou ponteiro (inclui handles de arquivo); `w` handle de janela (HWND); `x` tipo misto.
- Timestamps usam `t`, guardado em tipo primitivo, nesta prioridade:
  1. Unix inteiro;
  2. Unix float;
  3. ISO 8601 em UTC.

  O nome indica quando o formato não é o padrão (por exemplo `tModifiedFiletime`) ou quando o valor guarda só a data (`tExpiryDateOnly`).
- `d` fica apenas para tipos nativos de data, o que não se aplica ao AHK. Um horário sem data é string.
- `v` está reservado pelo usuário para uso futuro.

**Cabeçalho e comentários**
- Cabeçalho em inglês com descrição, a linha `Version X.Y.Z — YYYY-MM-DD` e a lista de funcionalidades.
- Antes de cada função (inclusive as aninhadas), um comentário em inglês com a finalidade e os parâmetros.

**Versionamento**
- Cada entrega é um arquivo novo `TimestampSync-X.Y.Z-YYYYMMDD.ahk`; as versões antigas nunca são apagadas.
- Semver: patch para correções, comentários e eficiência; minor para funcionalidades novas.

**Segurança**
- A elevação é somente por UAC (admin). Não implementar nem explicar reinício como SYSTEM ou TrustedInstaller.

## 4. Notas técnicas úteis

**Colunas da grade (1.13.0, iguais na 1.14.0)**

| Coluna | Conteúdo |
|---|---|
| 1 | Status |
| 2 | Caminho |
| 3 | Tipo |
| 4 | Tamanho |
| 5 | Modificação, origem |
| 6 | Modificação, destino |
| 7 | Criação, origem |
| 8 | Criação, destino |
| 9 | Notas |
| 10 (oculta) | Índice do resultado, `iColumnIndex` |
| 11 (oculta, Float) | Bytes, `iBytesColumn` |
| 12 (oculta, Float) | Chave de ordenação das notas, `iDeltaSortColumn` |

O tipo "Integer" da ListView do AHK só ordena números de 32 bits; por isso as colunas ocultas de ordenação usam "Float".

**Funções centrais**
- Comparação e resultados: `fDoScan`, `fDoCompare`, `foCompareBatch`, `fEvaluate`, `faRowFields`.
- Filtro de tamanho: `foParseSize`, `foReadSizeFilter`, `fStepSizeField`, `fOnSizeFilterChanged`, `fRefreshSizeFilter`, `fRebuildGrid`.
- Grade: `fApplyColumnLayout`, `fFitColumn`, `fOnGridColumnClick`, `fOnGridCustomDraw`.
- Aplicação e hardlinks: `fDoApply`, `fsSetTimes`, `fsBreakHardlink`.
- Botões e estado: `fUpdateButtonStates`, `fSaveState`/`fRestoreState`, `fParseCommandLine`.

**Testes que eram feitos no PC (só servem onde há acesso ao Windows)**
- Validar a sintaxe com `AutoHotkey64.exe /ErrorStdOut=UTF-8 /validate <arquivo>`.
- Scripts "driver" em `%TEMP%` fazem `#Include` do script e mostram a janela fora da tela (`x-4000`).
- Os dados de teste eram gerados por arquivos `.ps1`.

**Limites em clientes sem acesso ao PC (web, celular)**
- O Claude não consegue rodar nem testar o script.
- Ele pode ler, explicar e editar o arquivo anexado e devolver uma nova versão para você baixar.

## 5. Últimos pedidos atendidos (1.12.0 → 1.17.0)

**1.12.0**
- Linhas da grade com fundo alternado.
- As colunas de data aparecem conforme as opções de modificação e criação.

**1.12.1**
- Coluna Status ajustada ao conteúdo.

**1.13.0**
- Uma única coluna "Size", com a diferença de tamanho nas notas.
- A coluna de tamanho ordena pelo valor real, inclusive acima de 2 GiB.
- A coluna de notas ordena pela diferença de data com sinal.

**1.14.0**
- Filtro de tamanho mín./máx. com sufixos e botões ▲▼, aplicado sem nova varredura.
- Botão "Alternar selecionadas".
- Verificação de conteúdo do menor para o maior arquivo.

**1.14.1**
- Os botões ▲▼ só agem quando o novo número é inteiro ou quarto exato (antes arredondavam: 1G ▲ virava 0,25T).

**1.14.2**
- A regra dos botões ▲▼ passou de quartos exatos para décimos exatos (0,1 a 0,9).

**1.14.3**
- Regra dos botões ▲▼: décimos ou quartos exatos.
- Múltiplos exibidos em minúsculas e números com separador de milhar (também aceito ao digitar).

**1.14.4**
- O separador de milhar sai quando o campo de tamanho ganha foco e volta quando perde.

**1.15.0**
- Botão "⇄" entre os campos de tamanho: passa o valor para o outro campo; ativo só com exatamente um campo preenchido.

**1.15.1**
- Botões de troca com os símbolos ⇅ (pastas) e ⇄ (tamanhos), mais legíveis.

**1.15.2**
- Setas dos botões de troca em fonte maior (12) e negrito.

**1.15.3**
- Clique direito no cabeçalho das colunas (ou numa linha sem resultado) não abre mais o menu de contexto nem gera erro "Failed" em `GetText`.

**1.15.4**
- Nomes de arquivo com UTF-16 inválido (surrogate solto, que o Windows aceita) não quebram mais as exclusões: antes dava "PCRE execution error -10" ao escanear com uma regra de nome (ex.: `sync.ffs_db`). O nome é testado com U+FFFD no lugar do caractere quebrado.
- `sync.ffs_db` virou a terceira exclusão padrão de raiz de volume.

**1.15.5**
- Seletor de pastas ("...") abre em "Este Computador" quando o campo está vazio ou a pasta não existe; a raiz da árvore continua sendo a Área de Trabalho.

**1.15.6**
- O erro PCRE -10 voltou na 1.15.5: além de surrogates soltos, nomes com "não-caracteres" (U+FFFF, U+FFFE, U+FDD0–U+FDEF) também são recusados pelo PCRE do AutoHotkey. Agora esses também viram U+FFFD; em último caso, todo caractere não ASCII vira U+FFFD. Se ainda assim falhar, a mensagem mostra o nome e os códigos UTF-16 em hexadecimal.
- "Este Computador" já aparece expandido no seletor de pastas.

**1.15.7**
- O diagnóstico da 1.15.6 mostrou que o PCRE dava erro -10 até num nome só com caracteres válidos (`＜img＞꞉ The Image Embed element ... ⏐ MDN ►2025-02-10_07-19-52.url`), mesmo depois de trocar tudo que não é ASCII. Agora, se o RegEx falhar, a regra é testada por um comparador de curingas próprio (sem PCRE), com o mesmo resultado. `fsApiPath` não usa mais RegEx.
- Causa confirmada no código-fonte do AutoHotkey (PCRE 8.30, validação UTF desligada): a checagem rápida do 1º/último caractere usa a máscara 0xDC00 em vez de 0xFC00, então todo texto que começa com U+FC00–U+FFFF (ex.: ＜ de largura total) ou termina com U+F800–U+FBFF dá erro -10. No M:\ eram 5 arquivos .url começando com ＜.

**1.16.0**
- Listagem também como `.tsv.zip`: na exportação, depois de escolher o nome, o script pergunta se zipa (Sim/Não/Cancelar; o padrão segue a extensão digitada). A carga (botão, arrastar e soltar, linha de comando) aceita `.tsv.zip`/`.zip` e descompacta o `.tsv` de dentro. Zip via PowerShell + .NET (`System.IO.Compression.ZipFile`), script passado com `-EncodedCommand`.

**1.17.0**
- Além de `.tsv.zip`, também `.tsv.gz` (gzip) e `.tsv.z` (zlib). Depois do nome, uma janelinha pergunta o formato (Texto simples / ZIP / gzip / zlib), já marcando o da extensão digitada. Tudo em .NET via PowerShell + `Add-Type` com uma classe C# pequena (zlib = cabeçalho 78 DA + Deflate + Adler-32), sem programas externos.

**Pendências:** testar a 1.17.0 no PC (não foi validada com o AutoHotkey).
