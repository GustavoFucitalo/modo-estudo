# Horários, fases, validações e escrita no hosts. Usa só uma cópia temporária.
$d = Join-Path $env:TEMP ("modo-estudo-teste-" + [guid]::NewGuid().ToString("N")); $null = New-Item -ItemType Directory $d; foreach ($a in "comum.ps1", "avisos.ps1", "painel.html") { Copy-Item "$PSScriptRoot\\..\\$a" $d }; Copy-Item "$PSScriptRoot\config.json" $d
. "$d\comum.ps1"; $script:ok=0; $script:ruim=@()
function Ver($n,$a,$b){ if("$a" -ceq "$b"){$script:ok++}else{$script:ruim+="FALHOU ${n}: veio [$a], esperado [$b]"} }
$base=[IO.File]::ReadAllText("$d\config.json"); function Novo { $base|ConvertFrom-Json }
$c=Novo; function F($h,$ctl,$cfg=$c){ $e=Get-Estado $cfg ([datetime]$h) $ctl; "$($e.Fase)$(if($e.Fase -notin 'fora'){" $($e.Bloco) $($e.Materia) $($e.FimFase.ToString('HH:mm'))"})" }
$s='2026-12-21 '; Ver 'cedo' (F "${s}06:48") 'fora'; Ver 'aviso' (F "${s}06:50") 'antes 0 ler 07:00'; Ver 'foco1' (F "${s}07:00") 'foco 0 ler 07:50'; Ver 'fim foco' (F "${s}07:49:59") 'foco 0 ler 07:50'
Ver 'pausa' (F "${s}07:50") 'pausa 1 praticar 08:00'; Ver 'foco2' (F "${s}08:00") 'foco 1 praticar 08:50'; Ver 'fim' (F "${s}08:50") 'fora'; Ver 'sabado' (F '2026-12-26 07:10') 'fora'; Ver 'folga' (F '2026-12-25 07:10') 'fora'; Ver 'quarta' (F '2026-12-23 19:31') 'foco 0 praticar 20:20'
function Ctl($h){ New-Controle ([datetime]$h) }
$k=Ctl "${s}07:10"; $k.pausadaDesde=ConvertTo-Ms ([datetime]"${s}07:10"); $k.pausaAte=$k.pausadaDesde+15*60000
Ver 'pausada' (F "${s}07:12" $k) 'pausada 0 ler 07:25'; Ver 'pausa vence sozinha' (F "${s}07:26" $k) 'foco 0 ler 08:05'; Ver 'pausa empurra fim' (F "${s}09:04" $k) 'foco 1 praticar 09:05'; Ver 'fim adiado' (F "${s}09:05" $k) 'fora'
$k=Ctl "${s}07:10"; $k.cancelada=$true; Ver 'cancelada' (F "${s}07:12" $k) 'cancelada 0 ler 07:50'
$k=Ctl '2026-12-26 10:00'; $k.extra=[pscustomobject]@{inicio='10:00';blocos=@('revisar')}; Ver 'extra no sabado' (F '2026-12-26 10:01' $k) 'foco 0 revisar 10:50'; Ver 'extra acabou' (F '2026-12-26 10:50' $k) 'fora'
$k=Ctl '2026-12-20'; $k.cancelada=$true; Save-Json $k "$d\ct.json"; Ver 'controle velho' (Read-Controle "$d\ct.json" ([datetime]"${s}07:00")).cancelada 'False'; Ver 'controle do dia' (Read-Controle "$d\ct.json" ([datetime]'2026-12-20 9:00')).cancelada 'True'
Ver 'padrao valido' (Test-Config (Novo)) ''; Ver 'config de fabrica valida' (Test-Config (Read-Config "$PSScriptRoot\..\config.json")) ''
$casos=[ordered]@{ 'foco 4'={$x.minutosFoco=4}; 'pausa 0'={$x.minutosPausa=0}; 'aviso 61'={$x.minutosAviso=61}; 'hora 24:00'={$x.agenda.segunda.inicio='24:00'}; 'sem blocos'={$x.agenda.segunda.blocos=@()}; '9 blocos'={$x.agenda.segunda.blocos=@('praticar')*9}; 'materia inexistente'={$x.agenda.segunda.blocos=@('fisica')}; 'passa da meia-noite'={$x.agenda.segunda.inicio='23:00'}; 'folga torta'={$x.folgas=@('25/12')}; 'explorer'={$x.bloqueios[0].programas=@('explorer')}; 'ModoEstudo'={$x.bloqueios[0].programas=@('modoestudo')}; 'site com barra'={$x.bloqueios[2].sites=@('videos.example/x')}; 'site com quebra'={$x.bloqueios[2].sites=@("a.com`n1.1.1.1 b.com")}; 'programa com caminho'={$x.bloqueios[0].programas=@('..\x')}; 'bloqueio vazio'={$x.bloqueios[0].programas=@()}; 'id repetido'={$x.bloqueios[1].id='loja'}; 'link javascript'={$x.materias.praticar.link='javascript:1'}; 'nome vazio'={$x.materias.praticar.nome=' '}; 'espectro tamanho 9'={$x.espectro.tamanho=9}; 'voz desconhecida'={$x.espectro.voz='x'}; 'volume 101'={$x.espectro.volumes.voz=101}; 'volume texto'={$x.espectro.volumes.voz='alto'}; 'volume desconhecido'={$x.espectro.volumes=[pscustomobject]@{eco=10}}; 'som texto'={$x.espectro.som='sim'}; 'dia desconhecido'={$x.agenda=[pscustomobject]@{feriado=$x.agenda.segunda}} }
$casos['antivirus']={$x.bloqueios[0].programas=@('MsMpEng')}; $casos['privacidade torta']={$x.privacidade.navegador='sim'}
$cat=@([IO.File]::ReadAllText("$PSScriptRoot\..\catalogo.json")|ConvertFrom-Json|ForEach-Object{$_}); $x=Novo; $x.bloqueios=@($cat|ForEach-Object{[pscustomobject]@{id=$_.id;nome=$_.nome;liberadoNaPausa=$false;programas=$_.programas;sites=$_.sites}}); Ver 'catalogo valido' (Test-Config $x) ''
Ver 'fabrica sem bloqueios' @((Read-Config "$PSScriptRoot\..\config.json").bloqueios).Count 0
foreach($n in $casos.Keys){ $x=Novo; . $casos[$n]; Ver "recusa $n" ([bool](Test-Config $x)) 'True' }
foreach($v in 0,1){ $b=[Text.Encoding]::GetEncoding(28591).GetBytes("127.0.0.1 casa`r`n# a"+[char]231+[char]227+"o"+$(if($v){"`r`n"})); [IO.File]::WriteAllBytes("$d\h.txt",$b)
 Ver "hosts muda $v" (Set-SitesBloqueados @('a.com','www.a.com') "$d\h.txt") 'True'; Ver "hosts estavel $v" (Set-SitesBloqueados @('a.com','www.a.com') "$d\h.txt") 'False'; Ver "hosts troca $v" (Set-SitesBloqueados @('b.com') "$d\h.txt") 'True'; Ver "hosts sem a.com $v" ([IO.File]::ReadAllText("$d\h.txt") -match 'a\.com') 'False'; $null=Set-SitesBloqueados @() "$d\h.txt"; Ver "hosts original $v" ([Convert]::ToBase64String([IO.File]::ReadAllBytes("$d\h.txt"))) ([Convert]::ToBase64String($b)) }
Ver 'gatilhos de acordar' (@(New-GatilhosAcordar $c).Count) 5
"REGRAS: $ok passaram, $($ruim.Count) falharam"; $ruim
Remove-Item -LiteralPath $d -Recurse
exit $ruim.Count
