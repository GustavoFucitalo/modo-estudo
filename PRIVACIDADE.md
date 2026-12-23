# Privacidade

[English](PRIVACY.md) | **Português**

O Modo Estudo funciona só no seu computador. Ele não tem conta, servidor, anúncio nem rastreamento, e o autor não recebe nenhum dado seu. Este texto segue os princípios da LGPD (Lei 13.709/2018): finalidade, necessidade, transparência e segurança.

## O que ele guarda

| Dado | Para quê | Onde | Até quando |
|---|---|---|---|
| Horários, matérias, folgas, bloqueios e preferências, inclusive o idioma | Montar as sessões | `%ProgramData%\ModoEstudo\config.json` | Até você apagar |
| Pausas, cancelamento e plano do dia | Controlar a sessão | `%ProgramData%\ModoEstudo\controle.json` | Vale por um dia e é trocado no próximo uso |
| Tarefas, anotações, histórico e onde você parou | Mostrar no app | `%ProgramData%\ModoEstudo\dados.json` | Até você apagar |
| Programas que o bloqueio fechou, com horário | Avisar o Espectro e achar falhas | `bloqueio.log`, na pasta do app | Só o dia de hoje |
| Volume e arquivos internos da janela | Funcionamento do WebView2 | `%LocalAppData%\ModoEstudo` | Até desinstalar |

Outras contas comuns do mesmo PC não conseguem ler esses arquivos. Administradores conseguem.

## O que ele só consulta, com a sua permissão

- **Apps instalados:** só quando você clica em "Procurar". Lê os nomes no menu Iniciar, na Microsoft Store e entre os programas abertos. A lista aparece na tela e não é guardada.
- **Endereço e título da aba em uso:** só durante a sessão e só se você permitir. São comparados com a sua lista e descartados. A página não é lida. Dá para mudar de ideia em Configurações, Privacidade.

Durante a sessão, ele também confere os nomes dos programas abertos, para fechar os que você bloqueou, e se eles têm janela aberta, para pedir que você salve antes. Ele não lê o conteúdo de nenhum programa.

## O que você pode fazer

Em Configurações, Privacidade: ver e mudar as permissões, baixar seus dados e apagar o histórico ou tudo. Remover o app com `Desinstalar.ps1` também apaga os dados.

## Internet

O app não envia nada. Os links das suas matérias abrem no navegador, e aí vale a política de cada site. O WebView2, da Microsoft, pode ter [comunicação própria](https://learn.microsoft.com/microsoft-edge/webview2/concepts/data-privacy).
