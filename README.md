# Modo Estudo

App de Windows para sessões de estudo com horário, bloqueio de distrações e o Espectro, um personagem que vigia seu foco.

## Precisa de
- Windows 10 ou 11, com Windows PowerShell 5.1 e .NET Framework 4.8 (já vêm no Windows 11)
- [WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/) (já vem no Windows 11)

## Usar
```powershell
powershell -ExecutionPolicy Bypass -File Compilar.ps1
powershell -ExecutionPolicy Bypass -File Instalar.ps1
```
O primeiro gera o `ModoEstudo.exe`; o segundo instala e pede administrador. Para atualizar, repita os dois fora de uma sessão: suas configurações são mantidas. Para remover, use `Desinstalar.ps1`. Se o painel travar com tudo bloqueado, use `Liberar.ps1`.

## Desenvolver
Arquitetura, regras e testes estão em [AGENTS.md](AGENTS.md).

## Privacidade
Tudo fica no seu computador: nada é enviado, e não há conta nem rastreamento. O app pergunta antes de listar seus programas ou de olhar o endereço da aba. Veja [PRIVACIDADE.md](PRIVACIDADE.md).

## O que ele altera no Windows
Pede administrador para instalar. Durante as sessões, escreve no arquivo `hosts` e fecha os programas da sua lista. O `Desinstalar.ps1` desfaz.

## Licença e créditos
Código e arte sob a licença [MIT](LICENSE). O WebView2 é da Microsoft e tem [licença própria](licencas/WebView2-LICENSE.txt). Os efeitos sonoros são gerados por `ferramentas/sons.pl`, e as falas, com o [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M) (Apache 2.0).

O `catalogo.json` cita apps conhecidos só para você achá-los na lista. Os nomes são marcas de seus donos. Este projeto não tem ligação com eles.
