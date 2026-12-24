# Modo Estudo: guia para quem (ou qual IA) for mexer no código

App de Windows que organiza sessões de estudo, bloqueia distrações e tem um personagem em pixel art, o Espectro. Tudo roda localmente; só a conexão opcional com o iPhone usa a internet (veja [Celular](#celular)). O dono do projeto fala português: responda em pt-BR. A interface existe em português e em inglês (veja [Idioma](#idioma)); as falas do Espectro são sempre em inglês.

## Tecnologias
- **C# 5 / .NET Framework 4.8** (WinForms, WebView2): `*.cs`. Compilado pelo `csc.exe` que vem no Windows. Não use sintaxe mais nova (`$""`, `?.`, `nameof`, `out var`).
- **Windows PowerShell 5.1**: `*.ps1`. Não use recursos do PowerShell 7.
- **HTML, CSS e JavaScript puros**, em um só arquivo: `painel.html`. Sem framework, npm ou etapa de build.
- Não é preciso instalar Node, Python nem Visual Studio.

## Mapa
| Arquivo | Papel |
|---|---|
| `comum.ps1` | Regras de horário e fases, validação da configuração, escrita no `hosts` |
| `bloqueio.ps1` | Roda como SYSTEM: escreve no `hosts` e fecha programas que tentam abrir (vigia de 40 ms em C# embutido) |
| `avisos.ps1` | Roda na conta do usuário: servidor `http://localhost:8791`, avisos, abre o Espectro |
| `celular.ps1` | Conexão com o iPhone: chaves, pacotes cifrados, o que enviar e quando. Carregado por `avisos.ps1` |
| `celular/` | Fora do app instalado: `servico.js` (entrega, no Cloudflare) e `pagina/` (o que abre no iPhone) |
| `painel.html` | Toda a interface; só mostra o `momento` que o servidor calcula |
| `ModoEstudo.cs` | Janela do app e escolha do modo: `--aviso`, `--espectro <porta>`, `--sessao`, `--porta`, `--dados` |
| `Bandeja.cs` | Ícone perto do relógio (`--bandeja <porta>`) e encerramento por completo |
| `Aviso.cs`, `Captura.cs` | Aviso no centro da tela; anotar distração (Ctrl+Alt+D) |
| `Espectro.cs` | Movimento, ataque, resmungo, cliques e sons do personagem |
| `Desenho.cs`, `Balao.cs` | Pixel art 64x64 por código; balão de fala |
| `Som.cs` | Misturador: zumbido contínuo do sabre por baixo, falas e golpes por cima |
| `Uso.cs` | Lê o endereço do navegador (UI Automation), tira de site bloqueado, nota uso do que foi desbloqueado |
| `ferramentas/` | `sons.pl` gera os efeitos; `voz/` gera as falas |
| `config.json` | Configuração de fábrica, com exemplos neutros e **sem bloqueios** |
| `ingles.json`, `Idioma.cs` | Tradução da interface; a parte em C# que a lê |
| `catalogo.json` | Apps e sites que costumam distrair, mostrados primeiro em "Escolher apps e sites" |
| `Compilar.ps1`, `Instalar.ps1`, `Desinstalar.ps1`, `Liberar.ps1` | Compilar, instalar, remover, saída de emergência |

Dados do usuário: `%ProgramData%\ModoEstudo\` (`config.json`, `controle.json` do dia, `dados.json`). Instalado em `C:\Program Files\ModoEstudo`. Tarefas agendadas em `\ModoEstudo\`: Bloqueio, Avisos e Acordar.

## Regras de negócio
- Fases: `fora`, `antes`, `foco`, `pausa` (intervalo), `pausada` (pelo usuário), `cancelada`.
- O usuário manda: pode pausar, cancelar, desbloquear e mudar tudo, **sempre com uma confirmação antes** do que alivia o bloqueio.
- **Nunca perder o que não foi salvo.** `bloqueio.ps1` só fecha à força o que nasceu com o bloqueio já valendo. O que já estava aberto fica por conta de `avisos.ps1` (`Update-Abertos`): pede para salvar, espera o "Pode fechar" e manda o mesmo que o clique no X, para o programa perguntar. À força, só o que passou 20 s sem janela nenhuma. No navegador, se a página não sair, espera um minuto antes de tentar de novo.
- O foco só conta com os apps bloqueados fechados. Com um aberto, `Update-Espera` grava `esperandoDesde` no `controle.json` e o relógio para no início do bloco; a fase continua `foco`, com o bloqueio valendo. Fechar ou desbloquear o app solta o relógio.
- Foco e intervalo têm qualquer duração a partir de 1 minuto; só não podem passar da meia-noite.
- Bloqueio vale em `foco` e `pausa`; itens com `liberadoNaPausa` ficam livres no intervalo.
- Desbloquear vale até o fim da sessão. Sessão nova começa com tudo bloqueado.
- Nada do app bloqueado deve aparecer na tela. Site bloqueado aberto vai para `about:blank`; sem barra de endereço, a aba fecha.
- Ataque: só em foco, para programa ou site bloqueado. Sites atacam sempre; programas, com 5 s de carência e 8 s entre ataques.
- Resmungo: item da lista desbloqueado e em uso, após 3 s e a cada 60 s. Fica no canto.
- Fechar a janela não encerra o app. "Encerrar", no ícone, sempre confirma, cancela a sessão em andamento e grava a marca `encerrado` ao lado do `controle.json`. Enquanto ela existir e for mais nova que a entrada no Windows, `avisos.ps1` sai e `bloqueio.ps1` não bloqueia. Abrir o app a apaga.
- Fim de um bloco de foco (foco para intervalo): muda `festa` no `GET /espectro`, e ele comemora no canto. Fim do intervalo (intervalo para foco): muda `volta`, e ele chama de volta ao trabalho; retomar de uma pausa pedida pelo usuário não conta. Fim da sessão: pose `adeus`; ele se despede, atravessa a tela até o lado oposto e sai. Cancelar ou encerrar não tem comemoração.
- Toda fala tem balão, mesmo com o som desligado. Há duas vozes, `abismo` (padrão) e `carrasco`: fala nova precisa existir nas duas e ter o texto em `Espectro.cs`.
- O brilho da lâmina pulsa sem parar (`Pulsar`, em `Desenho.cs`), e ela nunca some: é desenhada depois da cabeça e volta à guarda aos poucos.
- Volumes de 0 a 100 em `espectro.volumes`. O painel toca as prévias por `GET /som/<arquivo>.wav`, que lê de dentro do exe.
- A chave "Efeitos do Espectro", na tela da sessão, cala golpe, zumbido e avanço (`espectro.efeitos`), nunca a voz: ele segue falando ataque e resmungo. O mudo total é "Sons e voz", nas configurações (`espectro.som`); usar a chave o desfaz. `POST /acao` (`efeitos`) não silencia os avisos.
- O sabre nunca fica mudo com os efeitos ligados: zumbe baixo em repouso e reage a cada ação. O impacto da `espada.wav` (400 ms) chega junto com a lâmina; quem mudar um ajusta o outro (`GolpeNoSom`, `Som.Atraso`).
- Espectro desligado nas configurações fica invisível (`oculto`), mas continua tirando dos sites.
- Botão esquerdo no Espectro abre o app; direito o afasta por 10 s. Ele desvia de notificações, central e calendário.

## Idioma
- O texto em português é a chave: `T('Voltar')` no painel, `T 'Voltar'` no PowerShell, `Idioma.T("Voltar")` em C#. A tradução fica em `ingles.json`; sem ela, sai o português.
- Texto novo na tela entra em `ingles.json` no mesmo commit. `testes\regras.ps1` falha se faltar algum.
- Valores vão em `{0}`, `{1}`: `T('Foco até {0}', hora)`. Não monte frase somando pedaços: a ordem muda de um idioma para o outro.
- No HTML, escreva em português; `fixos`, no fim do `painel.html`, troca textos, `title`, `aria-label` e `placeholder` que estejam em `ingles.json`. Texto de `::after` tem regra `:lang(en)` no CSS.
- Nunca traduza o que a pessoa escreveu (matérias, tarefas, bloqueios).
- A escolha é `idioma` (`pt` ou `en`) no `config.json`; ausente quer dizer português. O botão do alto usa `POST /acao` (`idioma`) e vale na hora. Instalação nova segue o Windows (`Get-IdiomaInicial`).
- Em inglês, "block" é bloco de foco. Para bloqueio, use "block list", "item" ou "blocking".
- O `bloqueio.log` fica em português: `avisos.ps1` procura "Fechado:" nele.

## Celular
- **Isolamento é a regra.** O PC só fala com o endereço que a pessoa digitou; a página do iPhone, só com o próprio serviço (`_headers`); o serviço, só com `*.push.apple.com` (`enderecoValido`). Não acrescente bibliotecas, fontes, medições nem permissões de fora.
- Do código de 16 letras saem quatro valores por HMAC: canal, acesso, cifra e selo. O serviço conhece os dois primeiros; os outros nunca saem do PC e do iPhone. `celular.ps1` e `cripto.js` precisam mudar juntos: há um valor fixo nos dois testes.
- O aviso leva horário e **quantidade** de tarefas. Nunca texto de tarefa, matéria, plano ou bloqueio. Todo pacote tem 408 letras, para o tamanho não dizer nada.
- Cada canal é um Durable Object com a própria chave de envio. Vence em 1 hora sem PC e em 45 dias sem contato. Os registros do Cloudflare ficam desligados (`wrangler.toml`).
- O laço de `avisos.ps1` nunca espera a rede: `Update-Celular` recolhe a resposta na volta seguinte.
- O aviso fica na lista por 10 minutos depois da hora, e o serviço descarta o repetido (`ultimo`). Sem isso, um relógio adiantado apagaria o aviso antes da entrega.
- `celular.json` fica fora de `config.json` de propósito: `GET /config.json` e o painel não mostram o código.
- Teste com `node testes/celular.mjs` (só ele precisa do Node). `--servir 8795` põe o serviço no ar neste PC, com um iPhone simulado.

## Documentação
Toda mudança que a pessoa percebe atualiza o guia no mesmo commit, nos dois idiomas: [HOW-TO-USE.md](HOW-TO-USE.md) primeiro, depois [COMO-USAR.md](COMO-USAR.md). Vale para botão, texto, comportamento, limite ou problema novo. Use os nomes exatos da tela em cada idioma. O README fica curto e aponta para o guia; tem inglês primeiro e português depois, e os dois mudam juntos. Regra interna vai aqui; dado guardado, em `PRIVACY.md` e `PRIVACIDADE.md`.

## Estilo
Escuro, minimalista, poucas palavras, sem redundância. O Espectro é um personagem original: não copiar Batman, Star Wars ou outros. Nomes, comentários e textos em português.

## Armadilhas
- `.ps1` precisa ser **UTF-8 com BOM**, senão os acentos quebram. `.cs`, `.html` e `.json` ficam sem BOM.
- `WebView2`, `UpdateLayeredWindow` e WinForms: `Bounds`/`Location` do Espectro não valem; use `ocupado`.
- O `hosts` só barra conexões novas. Por isso `Uso.cs` também confere a aba.
- `config.json` é editável pelo usuário e lido como SYSTEM: tudo passa por `Test-Config`.
- Regra de fase só existe em `comum.ps1` (`Get-Sessao`, `Get-Relogio`, `Get-Estado`). O painel recebe tudo em `momento`, no `GET /controle` (`Get-Momento`): a linha do tempo e o relógio. Não calcule fase em JS. Para saber se uma configuração ainda não salva abriria sessão agora, use `POST /conferir`, que não grava nada.
- Arquivo novo que precise ser instalado entra em `$arquivos` no `Instalar.ps1`; `.cs` novo, no `Compilar.ps1`. Os `.wav` de `sons/` entram sozinhos, mas precisam ser estéreo, 16 bits, 44100 Hz.
- `conhost --headless` sai na hora se quem chama tiver um console: use `CreateNoWindow`.

## Compilar e testar
```powershell
powershell -ExecutionPolicy Bypass -File Compilar.ps1
powershell -ExecutionPolicy Bypass -File testes\regras.ps1
powershell -ExecutionPolicy Bypass -File testes\servidor.ps1
```
Os testes usam cópias temporárias e a porta 8797; não tocam no `hosts` nem no app instalado. Eles leem `testes/config.json`, não a de fábrica. Rode os dois antes de concluir uma mudança. Instalar pede administrador: deixe para o usuário, fora de uma sessão.

## MCP e skills
O app não depende de nenhum. Para uma IA enxergar a interface, um MCP de navegador (Playwright ou Chrome DevTools) apontado para o painel ajuda. Skills de React/Next.js não se aplicam aqui.

## Privacidade e sons
- O que cada pessoa bloqueia fica só na máquina dela. Nunca ponha a lista de ninguém em `config.json`, testes, comentários ou exemplos; use nomes inventados e domínios `.example`.
- Os apps instalados só são lidos depois do clique em "Procurar" (`GET /instalados`, exige o cabeçalho). Devolve nome e programa, nada mais; não guarde nem registre a lista.
- `privacidade.navegador` precisa ser `true` para `Uso.cs` e `Espectro.cs` olharem endereço ou título. Ausente quer dizer que a pessoa ainda não respondeu: não leia.
- App com possível informação delicada (`DELICADOS`, em `painel.html`) pede confirmação antes de entrar na lista.
- Dado novo guardado sobre a pessoa entra em `PRIVACY.md` e `PRIVACIDADE.md`, no "Baixar meus dados" e no `Clear-Dados`.
- Nunca copie para o repositório nada de `%ProgramData%\ModoEstudo\` nem a rotina, o nome ou o e-mail do usuário.
- Todo som é próprio: efeitos por `ferramentas/sons.pl`, falas pelo Kokoro (Apache 2.0). Não inclua áudio de terceiros sem licença para redistribuir.
