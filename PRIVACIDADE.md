# Privacidade

[English](PRIVACY.md) | **Português**

O Modo Estudo funciona no seu computador. Ele não tem conta, anúncio nem rastreamento, só usa a internet se você conectar o iPhone, e o autor não recebe nenhum dado seu. Este texto segue os princípios da LGPD (Lei 13.709/2018): finalidade, necessidade, transparência e segurança.

## O que ele guarda

| Dado | Para quê | Onde | Até quando |
|---|---|---|---|
| Horários, matérias, folgas, bloqueios e preferências, inclusive o idioma | Montar as sessões | `%ProgramData%\ModoEstudo\config.json` | Até você apagar |
| Pausas, cancelamento e plano do dia | Controlar a sessão | `%ProgramData%\ModoEstudo\controle.json` | Vale por um dia e é trocado no próximo uso |
| Tarefas, anotações, histórico e onde você parou | Mostrar no app | `%ProgramData%\ModoEstudo\dados.json` | Até você apagar |
| Programas que o bloqueio fechou, com horário | Avisar o Espectro e achar falhas | `bloqueio.log`, na pasta do app | Só o dia de hoje |
| Conexão com o celular: endereço do serviço, código e data | Enviar os avisos | `%ProgramData%\ModoEstudo\celular.json`, com o código cifrado pelo Windows para a sua conta | Até você desconectar |
| Volume e arquivos internos da janela | Funcionamento do WebView2 | `%LocalAppData%\ModoEstudo` | Até desinstalar |

Outras contas comuns do mesmo PC não conseguem ler esses arquivos. Administradores conseguem.

## O que ele só consulta, com a sua permissão

- **Apps instalados:** só quando você clica em "Procurar". Lê os nomes no menu Iniciar, na Microsoft Store e entre os programas abertos. A lista aparece na tela e não é guardada.
- **Endereço e título da aba em uso:** só durante a sessão e só se você permitir. São comparados com a sua lista e descartados. A página não é lida. Dá para mudar de ideia em Configurações, Privacidade.

Durante a sessão, ele também confere os nomes dos programas abertos, para fechar os que você bloqueou, e se eles têm janela aberta, para pedir que você salve antes. Ele não lê o conteúdo de nenhum programa.

## Se você conectar o iPhone

É opcional e vem desligado. O serviço que entrega os avisos roda na sua própria conta do Cloudflare, não na do autor.

| Quem | O que recebe |
|---|---|
| O serviço | A hora de cada aviso das próximas duas semanas, pacotes cifrados todos do mesmo tamanho, o endereço de notificação que a Apple deu ao seu iPhone e as chaves usadas para entregar |
| A Apple | O aviso cifrado, na hora da entrega |
| O seu iPhone | O texto do aviso: horário e número de tarefas pendentes |

- **O que nunca sai do PC:** o texto das tarefas e anotações, as matérias, o histórico e a lista de bloqueios.
- **Quem consegue ler:** só o seu iPhone. As chaves saem do código que aparece nele, e o código nunca é enviado ao serviço.
- **No iPhone:** a página só pede permissão para notificar. As regras dela no navegador proíbem contato com qualquer outro endereço.
- **No PC:** para saber se manda o segundo aviso, o app confere há quanto tempo o teclado e o mouse estão parados. Ele não lê o que é digitado e não guarda nada.
- **Por quanto tempo:** aviso entregue sai do serviço. Tudo é apagado quando você desconecta, 1 hora depois de uma conexão não concluída ou após 45 dias sem contato do PC.
- Como em qualquer site, o Cloudflare e a Apple veem o endereço de internet (IP) de quem se conecta. O serviço não registra isso.

## O que você pode fazer

Em Configurações, Privacidade: ver e mudar as permissões, baixar seus dados e apagar o histórico ou tudo. Remover o app com `Desinstalar.ps1` também apaga os dados.

## Internet

Sem o iPhone conectado, o app não envia nada. Os links das suas matérias abrem no navegador, e aí vale a política de cada site. O WebView2, da Microsoft, pode ter [comunicação própria](https://learn.microsoft.com/microsoft-edge/webview2/concepts/data-privacy).
