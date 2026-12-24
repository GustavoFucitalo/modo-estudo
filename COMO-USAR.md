# Como usar o Modo Estudo

[English](HOW-TO-USE.md) | **Português**

Guia para quem vai estudar com o app. Para mexer no código, veja [AGENTS.md](AGENTS.md).

- [Instalar](#instalar)
- [Primeiros passos](#primeiros-passos)
- [Idioma](#idioma)
- [Uma sessão, do início ao fim](#uma-sessão-do-início-ao-fim)
- [Apps abertos quando o foco começa](#apps-abertos-quando-o-foco-começa)
- [Pausar, desbloquear e cancelar](#pausar-desbloquear-e-cancelar)
- [O Espectro](#o-espectro)
- [Tarefas, anotações e histórico](#tarefas-anotações-e-histórico)
- [Avisos no iPhone](#avisos-no-iphone)
- [Configurações](#configurações)
- [Fechar, encerrar e remover](#fechar-encerrar-e-remover)
- [Problemas comuns](#problemas-comuns)

## Instalar

1. No GitHub, clique em **Code** e em **Download ZIP**. Extraia a pasta.
2. Abra o PowerShell dentro da pasta extraída.
3. Gere o programa:
   ```powershell
   powershell -ExecutionPolicy Bypass -File Compilar.ps1
   ```
4. Instale:
   ```powershell
   powershell -ExecutionPolicy Bypass -File Instalar.ps1
   ```
5. O Windows pede permissão de administrador. Aceite e espere a mensagem "Modo Estudo instalado e no ar".

**Para atualizar**, baixe a versão nova e repita os passos fora de uma sessão. Suas configurações são mantidas.

## Primeiros passos

1. Abra o **Modo Estudo** pela área de trabalho ou pelo menu Iniciar.
2. Responda se o app pode conferir o endereço da aba aberta. Sem essa permissão, um site bloqueado que já estava aberto pode continuar funcionando.
3. Abra as **Configurações**, no alto da janela, e ajuste:
   - **Horários:** o app vem com um exemplo, de segunda a sexta às 08:00. Troque pelos seus dias.
   - **Matérias:** dê nome a cada uma e, se quiser, coloque o link da aula.
   - **Bloqueios:** a lista vem vazia. Clique em **Escolher apps e sites**.
4. Clique em **Salvar**.

Para estudar fora do horário marcado, use **Estudar agora**: escolha a matéria e quantos blocos quer fazer.

## Idioma

O app funciona em português e em inglês. Há dois jeitos de trocar:

- **No alto da janela:** clique em **EN** ou **PT**. O botão mostra o idioma para o qual ele troca, e a mudança é imediata.
- **Em Configurações, Idioma:** escolha e clique em **Salvar**.

O idioma vale para a janela, os avisos e o ícone perto do relógio. Trocar não para a sessão. Os nomes que você deu a matérias, tarefas e bloqueios ficam como você escreveu, e o Espectro sempre fala inglês.

Uma instalação nova começa em português se o Windows estiver em português, e em inglês nos outros casos. Quem já usava o app continua em português até trocar.

## Uma sessão, do início ao fim

1. **Aviso:** minutos antes, um aviso no centro da tela lembra do estudo e pergunta o que você quer terminar.
2. **Foco:** o relógio conta o bloco, e sua lista fica bloqueada.
3. **Intervalo:** a lista continua bloqueada, menos o que você marcou como "Livre no intervalo".
4. **Próximo bloco:** o foco recomeça sozinho.
5. **Fim:** tudo é liberado. Escreva o que aprendeu, se quiser, e clique em **Registrar sessão**. Só as sessões registradas contam na sua sequência.

O ícone de alto-falante, no alto, toca um som de fundo: chuva, cidade à noite, ondas do mar ou ruídos.

## Apps abertos quando o foco começa

O Modo Estudo não fecha um app com janela aberta sem o seu sim. Se algum da sua lista estiver aberto:

- O relógio **espera**, parado no tempo cheio, com a mensagem "O foco começa quando você fechar".
- **Vou salvar antes** deixa você salvar e fechar com calma. O aviso volta a cada 3 minutos.
- **Pode fechar** pede ao app que feche, como um clique no X. Se ele perguntar se quer salvar, responda normalmente.
- Quando tudo estiver fechado, o foco começa com o tempo inteiro.

**Atenção:** alguns programas, como certos jogos, fecham sem perguntar nada. Salve neles antes de clicar em "Pode fechar". Um app da lista sem nenhuma janela, só perto do relógio, é fechado depois de 20 segundos.

Já um app bloqueado que você tenta abrir **durante** a sessão fecha na hora: ainda não há nada para salvar.

## Pausar, desbloquear e cancelar

Você manda no app. O que alivia o bloqueio só pede uma confirmação.

| Quero | Faça | O que acontece |
|---|---|---|
| Um tempo | **Pausar**, por 5, 15, 30 ou 60 minutos | Tudo é liberado e o fim da sessão é adiado |
| Voltar antes | **Retomar** | Os bloqueios voltam |
| Usar um item da lista | Abra "bloqueios ativos" e clique em **Desbloquear** | Só ele é liberado, até o fim da sessão |
| Parar por hoje | **Cancelar sessão** | Tudo é liberado e a sessão não conta como feita |
| Desistir do cancelamento | **Reativar sessão** | A sessão continua, se ainda estiver no horário |

## O Espectro

É o personagem que medita no canto da tela enquanto você estuda.

| Quando | O que ele faz |
|---|---|
| Você tenta abrir algo bloqueado | Vem ao centro e ataca: "Go back to work!" |
| Você usa algo da lista que desbloqueou | Resmunga depois de 3 segundos e a cada minuto |
| Um bloco de foco termina | Comemora: "Yes! HAHAHA!" |
| O intervalo termina | Chama de volta: "Back to work. Stay focused, Fella." |
| A sessão termina | Despede-se, "Finally, goodbye. HAHAHA...", e atravessa a tela |

- **Clique nele** para abrir o app.
- **Clique com o botão direito** para ele sair da frente por 10 segundos.
- **Efeitos do Espectro**, na tela da sessão, desliga golpe, zumbido e avanço. A voz continua.
- **Sons e voz**, nas configurações, desliga tudo. Os balões continuam aparecendo.

## Tarefas, anotações e histórico

- **Tarefas:** até três pendentes por vez. Marque para concluir.
- **Para depois:** lembrou de algo no meio do foco? Anote e volte ao estudo. Durante a sessão, **Ctrl + Alt + D** abre a anotação em qualquer programa.
- **Onde você parou:** no intervalo e no fim, anote o ponto em que parou. Ele aparece quando a matéria voltar.
- **Histórico:** no rodapé, mostra seus dias de estudo, anotações e tarefas concluídas.

## Avisos no iPhone

É opcional e fica desligado até você conectar. O iPhone avisa quando a sessão estiver perto, mesmo com o PC desligado.

**Do que precisa:** iOS 16.4 ou mais novo e uma cópia sua do serviço de entrega, que está na pasta `celular` e roda numa conta do [Cloudflare](https://www.cloudflare.com/). Cada pessoa usa o próprio serviço.

**Publicar o serviço** (uma vez, com o [Node.js](https://nodejs.org/) instalado). Na pasta `celular`:

```powershell
npx wrangler deploy
```

Ele pede para entrar no Cloudflare e mostra no fim o endereço do seu serviço.

**Conectar:**

1. No iPhone, abra esse endereço no Safari, toque em **Compartilhar** e em **Adicionar à Tela de Início**.
2. Abra o **Modo Estudo** pelo ícone novo, toque em **Ativar avisos** e permita as notificações.
3. No PC, abra **Configurações**, **Celular**, digite o endereço e o código que aparecem no iPhone e clique em **Conectar**. O código vale por 1 hora.
4. O aviso "PC conectado" chega no iPhone.

**O que você recebe:**

- Antes de cada sessão marcada, com o horário e o número de tarefas pendentes.
- 5 minutos depois do início, se houver tarefas pendentes e ninguém estiver usando o PC.

As próximas duas semanas já ficam agendadas, por isso os avisos chegam com o PC desligado. O que você muda no PC só chega ao iPhone com o PC ligado e na internet. **Estudar agora** não manda aviso, porque você já está lá.

**Para parar**, use **Desconectar** no PC ou no iPhone: o que está no serviço é apagado. **Encerrar**, no ícone perto do relógio, também para os avisos até você abrir o app de novo. Desconecte antes de remover o app.

A página no iPhone só pede permissão para notificar. Ela não vê outros apps, contatos, fotos, localização nem ajustes, e não bloqueia nada no celular.

## Configurações

| Parte | O que dá para mudar |
|---|---|
| Idioma | Português ou inglês |
| Horários | Dias, hora de início e a matéria de cada bloco, até 8 por dia |
| Folgas | Datas sem sessão |
| Duração | Foco e intervalo a partir de 1 minuto. O aviso vai de 1 a 60 minutos antes. A sessão não pode passar da meia-noite |
| Matérias | Nome e link da aula |
| Bloqueios | Apps e sites, e o que fica livre no intervalo |
| Espectro | Mostrar, canto, tamanho, voz e volume de cada som, com o botão **Ouvir** |
| Celular | Conectar ou desconectar o iPhone. Vale na hora, sem **Salvar** |
| Privacidade | Permissão do navegador, baixar seus dados e apagar o histórico ou tudo |

**Escolher apps e sites** mostra as distrações mais comuns. Se você clicar em **Procurar**, aparecem também os apps instalados no seu PC. **Adicionar manualmente** aceita qualquer site, como `exemplo.com`, ou o nome de um programa. Programas essenciais do Windows não podem ser bloqueados.

Os sites são conferidos no Chrome, Edge, Firefox, Brave, Opera e Vivaldi.

## Fechar, encerrar e remover

- **Fechar a janela** não para nada: o tempo e os bloqueios continuam.
- **Encerrar por completo:** clique com o botão direito no ícone perto do relógio, que pode estar entre os ícones escondidos, e escolha **Encerrar**. Se houver uma sessão em andamento, ela é cancelada. O app volta quando você o abrir ou entrar de novo no Windows.
- **Remover:** nas Configurações do Windows, abra Aplicativos instalados, Modo Estudo, Desinstalar. **Isso apaga também tarefas, histórico e configurações.** Para guardar uma cópia, use antes **Baixar meus dados**.

## Problemas comuns

**O painel não responde e tudo está bloqueado.** Use a saída de emergência, que cancela a sessão de hoje e libera tudo. Na pasta do projeto:

```powershell
powershell -ExecutionPolicy Bypass -File Liberar.ps1
```

**"Os controles não estão respondendo."** Eles religam sozinhos em até 5 minutos. Se você encerrou o app pelo ícone, abra-o de novo.

**O relógio não sai do lugar.** Há um app da sua lista aberto, com o nome dentro do círculo. Feche-o ou desbloqueie-o.

**Um site bloqueado continua abrindo.** Em Configurações, Privacidade, veja se o app pode conferir o endereço da aba. Se o navegador perguntar se você quer sair da página, o app espera 1 minuto antes de tentar de novo.

**O Espectro não faz som.** Em Configurações, Espectro, confira **Sons e voz** e os volumes.

**O Espectro não aparece.** Ele só fica na tela perto da sessão e durante ela. Veja também se **Mostrar** está marcado.

**Os avisos não chegam no iPhone.** Em Configurações, Celular, veja se aparece "Conectado". No iPhone, confira Ajustes, Notificações, Modo Estudo, e se um modo de Foco não está silenciando.

**Onde ficam meus dados?** No seu PC. Se você conectar o iPhone, uma parte cifrada passa pelo serviço. Veja [PRIVACIDADE.md](PRIVACIDADE.md).
