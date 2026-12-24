// A página do iPhone: liga os avisos, mostra o código e diz se o PC está conectado. Só fala com o próprio endereço.
const pt = (navigator.language || '').startsWith('pt');
document.documentElement.lang = pt ? 'pt-BR' : 'en';
const F = pt ? {
  abrir:'Abra no iPhone', abrirTexto:'Esta página recebe os avisos do Modo Estudo. Abra este endereço no Safari do seu iPhone.',
  instalar:'Adicione à Tela de Início', instalarTexto:'O iPhone só entrega avisos a páginas instaladas.', passos:['Toque em Compartilhar.', 'Escolha “Adicionar à Tela de Início”.', 'Abra o Modo Estudo pelo ícone novo.'],
  antigo:'Atualize o iPhone', antigoTexto:'Os avisos precisam do iOS 16.4 ou mais novo.',
  ligar:'Avisos do seu estudo', ligarTexto:'O iPhone avisa quando a sessão do PC estiver perto. A página só pede permissão para notificar.', ligarBotao:'Ativar avisos',
  negado:'Avisos desligados', negadoTexto:'Para receber, abra Ajustes, Notificações, Modo Estudo e permita.',
  parear:'Conecte o PC', parearTexto:'No PC, abra Configurações, Celular e digite:', endereco:'Endereço', codigo:'Código', validade:'O código vale por 1 hora.',
  ligado:'Conectado', ligadoTexto:'O PC envia os horários cifrados. Só este iPhone consegue ler.', proximo:'Próximo aviso', nenhum:'Nenhum agendado',
  sair:'Desconectar', sairPergunta:'Desconectar este iPhone? Os avisos param e o que está no serviço é apagado.', cancelar:'Cancelar',
  falha:'Não consegui falar com o serviço. Confira a internet e tente de novo.', falhaLigar:'Não consegui ativar os avisos. Tente de novo.'
} : {
  abrir:'Open on your iPhone', abrirTexto:'This page receives notices from Modo Estudo. Open this address in Safari on your iPhone.',
  instalar:'Add to Home Screen', instalarTexto:'iPhone only delivers notices to installed pages.', passos:['Tap Share.', 'Choose “Add to Home Screen”.', 'Open Modo Estudo from the new icon.'],
  antigo:'Update your iPhone', antigoTexto:'Notices need iOS 16.4 or later.',
  ligar:'Notices for your study', ligarTexto:'Your iPhone tells you when the session on your PC is near. This page only asks for permission to notify.', ligarBotao:'Turn on notices',
  negado:'Notices are off', negadoTexto:'To receive them, open Settings, Notifications, Modo Estudo and allow them.',
  parear:'Connect your PC', parearTexto:'On your PC, open Settings, Phone and enter:', endereco:'Address', codigo:'Code', validade:'The code is valid for 1 hour.',
  ligado:'Connected', ligadoTexto:'Your PC sends the times encrypted. Only this iPhone can read them.', proximo:'Next notice', nenhum:'None scheduled',
  sair:'Disconnect', sairPergunta:'Disconnect this iPhone? Notices stop and what is stored in the service is deleted.', cancelar:'Cancel',
  falha:"I couldn't reach the service. Check your connection and try again.", falhaLigar:"I couldn't turn on notices. Try again."
};
const $ = id => document.getElementById(id);
const el = (nome, props) => Object.assign(document.createElement(nome), props);
let canal = null;

async function pedir(c, acao, corpo = {}) {
  const r = await fetch(`/api/canal/${c.canal}/${acao}`, { method:'POST', headers:{ Authorization:'Bearer ' + c.acesso }, body:JSON.stringify(corpo), credentials:'omit' });
  if (!r.ok) throw Object.assign(new Error(acao), { codigo:r.status });
  return r.json();
}
function tela({ titulo, texto, passos, dados, botao, acao, sair }) {
  $('titulo').textContent = titulo; $('texto').textContent = texto; $('erro').hidden = true;
  $('passos').hidden = !passos; $('passos').replaceChildren(...(passos || []).map(p => el('li', { textContent:p })));
  $('dados').hidden = !dados; $('dados').replaceChildren(...(dados || []).flatMap(([nome, valor, classe]) => [el('dt', { textContent:nome }), el('dd', { textContent:valor, className:classe || '' })]));
  $('principal').hidden = !botao; $('principal').textContent = botao || ''; $('principal').disabled = false; $('principal').onclick = acao || null;
  $('sair').hidden = !sair; $('sair').textContent = F.sair; $('sair').onclick = desconectar;
}
const falhar = m => { $('erro').textContent = m; $('erro').hidden = false; $('principal').disabled = false; };

// Garante a inscrição deste aparelho e conta ao serviço para onde entregar.
async function inscrever(c) {
  const { chave } = await pedir(c, 'abrir');
  // Sem o sw.js no ar não há aviso: melhor falhar com uma mensagem do que esperar para sempre.
  await navigator.serviceWorker.register('sw.js');
  const registro = await Promise.race([navigator.serviceWorker.ready, new Promise((_, nao) => setTimeout(nao, 10000))]);
  const bytes = Uint8Array.from(atob(chave.replace(/-/g, '+').replace(/_/g, '/')), x => x.charCodeAt(0));
  let i = await registro.pushManager.getSubscription();
  const igual = i?.options.applicationServerKey && String(new Uint8Array(i.options.applicationServerKey)) === String(bytes);
  if (i && !igual) { await i.unsubscribe(); i = null; }
  i ||= await registro.pushManager.subscribe({ userVisibleOnly:true, applicationServerKey:bytes });
  const { endpoint, keys } = i.toJSON();
  await pedir(c, 'inscrever', { endpoint, p256dh:keys.p256dh, auth:keys.auth });
}
async function ligar() {
  $('principal').disabled = true;
  try {
    // O iPhone só aceita este pedido logo depois do toque.
    if (await Notification.requestPermission() !== 'granted') return mostrar();
    const codigo = novoCodigo(), c = { ...await chavesDo(codigo), codigo };
    await inscrever(c);
    await guardarCanal(c); canal = c;
    await mostrar();
  } catch { falhar(F.falhaLigar); }
}
async function desconectar() {
  if (!confirm(F.sairPergunta)) return;
  try { await pedir(canal, 'apagar'); } catch (e) { if (e.codigo !== 404) return falhar(F.falha); }
  await esquecer(); mostrar();
}
async function esquecer() {
  await esquecerCanal(); canal = null;
  try { await (await (await navigator.serviceWorker.getRegistration())?.pushManager.getSubscription())?.unsubscribe(); } catch { }
}

async function mostrar() {
  if (!('standalone' in navigator)) return tela({ titulo:F.abrir, texto:F.abrirTexto, dados:[[F.endereco, location.host]] });
  if (!navigator.standalone) return tela({ titulo:F.instalar, texto:F.instalarTexto, passos:F.passos });
  if (!('serviceWorker' in navigator) || !('PushManager' in window) || !('Notification' in window)) return tela({ titulo:F.antigo, texto:F.antigoTexto });
  if (Notification.permission === 'denied') return tela({ titulo:F.negado, texto:F.negadoTexto, sair:!!canal });
  if (!canal) return tela({ titulo:F.ligar, texto:F.ligarTexto, botao:F.ligarBotao, acao:ligar });
  let estado;
  try { estado = await pedir(canal, 'estado'); }
  catch (e) {
    // O canal venceu ou foi apagado pelo PC: começa de novo.
    if (e.codigo === 404) { await esquecer(); return mostrar(); }
    if (!$('titulo').textContent) tela({ titulo:'Modo Estudo', texto:'', sair:true });
    return falhar(F.falha);
  }
  if (!estado.ligado) return tela({ titulo:F.parear, texto:F.parearTexto, dados:[[F.endereco, location.host], [F.codigo, canal.codigo.match(/.{4}/g).join(' '), 'codigo'], [F.validade, '']], sair:true });
  if (canal.codigo) { delete canal.codigo; await guardarCanal(canal); }   // já serviu: some daqui também
  let proximo = F.nenhum;
  for (const a of estado.avisos) if (a.quando > Date.now()) try {
    const { t } = await abrirPacote(canal, a.pacote);
    proximo = `${t}, ${new Date(a.quando).toLocaleDateString(pt ? 'pt-BR' : 'en-US', { weekday:'long', day:'numeric', month:'long' })}`; break;
  } catch { }
  tela({ titulo:F.ligado, texto:F.ligadoTexto, dados:[[F.proximo, proximo]], sair:true });
}

(async () => {
  canal = await lerCanal().catch(() => null) || null;
  await mostrar();
  // A inscrição pode mudar com o tempo: confere a cada abertura.
  if (canal && window.Notification?.permission === 'granted') inscrever(canal).catch(() => { });
  setInterval(() => { if (canal?.codigo && !document.hidden) mostrar(); }, 4000);
  document.addEventListener('visibilitychange', () => { if (!document.hidden) mostrar(); });
})();
