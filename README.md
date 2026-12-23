# Modo Estudo

App de Windows para sessões de estudo com horário, bloqueio de distrações e o Espectro, um personagem que vigia seu foco.

**[Como usar](COMO-USAR.md)**: instalação, primeira sessão, configurações e problemas comuns.

## O que ele faz
- Sessões com hora marcada ou na hora, em blocos de foco e intervalo da duração que você quiser.
- Bloqueia os apps e sites que você escolher, em qualquer um dos principais navegadores.
- Não fecha um app com janela aberta sem o seu sim, e o tempo só conta quando tudo estiver fechado.
- Pausar, desbloquear e cancelar são sempre possíveis, com uma confirmação.
- Tarefas, anotação rápida de distrações, histórico e sons de fundo.
- O Espectro ataca as distrações, comemora cada bloco e se despede no fim.

## Precisa de
- Windows 10 ou 11, com Windows PowerShell 5.1 e .NET Framework 4.8 (já vêm no Windows 11)
- [WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/) (já vem no Windows 11)

## Instalar
```powershell
powershell -ExecutionPolicy Bypass -File Compilar.ps1
powershell -ExecutionPolicy Bypass -File Instalar.ps1
```
O primeiro gera o `ModoEstudo.exe`; o segundo instala e pede administrador. Para atualizar, repita os dois fora de uma sessão: suas configurações são mantidas. Para remover, use `Desinstalar.ps1`. Se o painel travar com tudo bloqueado, use `Liberar.ps1`.

Depois, abra o **Modo Estudo**, ajuste os horários em Configurações e escolha o que bloquear. O passo a passo está em [COMO-USAR.md](COMO-USAR.md).

O app fica no ar com a janela fechada, com um ícone perto do relógio (talvez entre os ícones escondidos). Para fechar por completo, clique nele com o botão direito e escolha **Encerrar**. Ele volta quando você abrir o app ou entrar de novo no Windows.

## Desenvolver
Arquitetura, regras e testes estão em [AGENTS.md](AGENTS.md).

## Privacidade
Tudo fica no seu computador: nada é enviado, e não há conta nem rastreamento. O app pergunta antes de listar seus programas ou de olhar o endereço da aba. Veja [PRIVACIDADE.md](PRIVACIDADE.md).

## O que ele altera no Windows
Pede administrador para instalar. Durante as sessões, escreve no arquivo `hosts` e impede que os programas da sua lista abram. O que já estava aberto só fecha depois de você salvar e confirmar, e o tempo de foco só começa a contar quando tudo estiver fechado. O `Desinstalar.ps1` desfaz.

## Licença e créditos
Código e arte sob a licença [MIT](LICENSE). O WebView2 é da Microsoft e tem [licença própria](licencas/WebView2-LICENSE.txt). Os efeitos sonoros são gerados por `ferramentas/sons.pl`, e as falas, com o [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M) (Apache 2.0).

O `catalogo.json` cita apps conhecidos só para você achá-los na lista. Os nomes são marcas de seus donos. Este projeto não tem ligação com eles.
