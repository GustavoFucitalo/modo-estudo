// Testa o serviço e a página do celular sem publicar nada e sem falar com a Apple. Precisa do Node (só este teste).
//   node testes/celular.mjs                 roda os testes
//   node testes/celular.mjs --servir 8795   deixa o serviço no ar neste PC, com um iPhone de mentira
import { readFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { runInThisContext } from 'node:vm';
import servico, { Canal, enderecoValido } from '../celular/servico.js';
const pasta = new URL('../celular/pagina/', import.meta.url);
runInThisContext(readFileSync(new URL('cripto.js', pasta), 'utf8') + ';globalThis.P={novoCodigo,chavesDo,abrirPacote}');
// Feito por celular.ps1 com o código 0123456789ABCDEF.
const PACOTE = 'dSXHX8OXZZmPLfjS4dBRjwoM22hQaAmFnsgANzNw5L7YqsClw9SfHZ+DWFBU9m5gU2I8EbQ3ToQNZV8RPtQ29CTST7WJ51Mq5JfgLILDdWFxUFdOuUL2jhfB9MuiXBtAAVq/ezlyzTDtmfs8Cv/9UBVPxWOgbEh4nT1SBmLa/Rm3U/o3M8gQTGiyixtPHfniiPr6r9xqZvot2h6MtJUiUWeG7OvpIGYZnHyrMzL7WJyans3jCOU5S2vfalGjWoPL0eew4OO8pRVtP5KfrkTNnFzpxqQ/dZ7Vfu5LExRT9JWerpLsl1DdU/4Hlbxn/hDfenMPKFTJXPt5siHC4jC7tE8pEbD/p38yaT1AHi98bFJne8g0NEDdJVx1fSzEIGVjASoudGBgxS+DbpExPYFLfA==';
const u8 = s => new Uint8Array(Buffer.from(s, 'base64url')), url64 = b => Buffer.from(b).toString('base64url');

// O Cloudflare de mentira: um objeto por canal, com guarda e despertador.
const canais = new Map();
class Guarda {
  constructor() { this.m = new Map(); this.alarme = null; }
  async get(k) { return structuredClone(this.m.get(k)); }
  async put(k, v) { for (const [a, b] of typeof k === 'string' ? [[k, v]] : Object.entries(k)) this.m.set(a, structuredClone(b)); }
  async deleteAll() { this.m.clear(); } async setAlarm(t) { this.alarme = t; } async deleteAlarm() { this.alarme = null; }
}
const env = { CANAL:{ idFromName:n => n, get:n => { if (!canais.has(n)) { const guarda = new Guarda(); canais.set(n, { guarda, canal:new Canal({ storage:guarda }, {}) }); } return canais.get(n).canal; } } };
const tocar = async () => { for (const { guarda, canal } of [...canais.values()]) if (guarda.alarme !== null && guarda.alarme <= Date.now()) { guarda.alarme = null; await canal.alarm(); } };

// O iPhone de mentira: abre a cifra do Web Push como o aparelho faria.
async function aparelho() {
  const par = await crypto.subtle.generateKey({ name:'ECDH', namedCurve:'P-256' }, true, ['deriveBits']);
  const publica = new Uint8Array(await crypto.subtle.exportKey('raw', par.publicKey)), auth = crypto.getRandomValues(new Uint8Array(16));
  const hkdf = async (salt, k, info, n) => new Uint8Array(await crypto.subtle.deriveBits({ name:'HKDF', hash:'SHA-256', salt, info }, await crypto.subtle.importKey('raw', k, 'HKDF', false, ['deriveBits']), n * 8));
  return { endpoint:'https://web.push.apple.com/' + url64(crypto.getRandomValues(new Uint8Array(12))), p256dh:url64(publica), auth:url64(auth), async abrir(corpo) {
    const b = Buffer.from(corpo), sal = b.subarray(0, 16), dele = b.subarray(21, 86);
    const comum = await crypto.subtle.deriveBits({ name:'ECDH', public:await crypto.subtle.importKey('raw', dele, { name:'ECDH', namedCurve:'P-256' }, false, []) }, par.privateKey, 256);
    const ikm = await hkdf(auth, comum, Buffer.concat([Buffer.from('WebPush: info\0'), publica, dele]), 32);
    const k = await crypto.subtle.importKey('raw', await hkdf(sal, ikm, Buffer.from('Content-Encoding: aes128gcm\0'), 16), 'AES-GCM', false, ['decrypt']);
    const claro = Buffer.from(await crypto.subtle.decrypt({ name:'AES-GCM', iv:await hkdf(sal, ikm, Buffer.from('Content-Encoding: nonce\0'), 12) }, k, b.subarray(86)));
    if (claro.at(-1) !== 2) throw new Error('fim'); return claro.subarray(0, -1).toString();
  } };
}
const entregas = [];
let respostaApple = 201, noMeio = null;
const fetchReal = globalThis.fetch;
globalThis.fetch = async (url, o) => { entregas.push({ url, ...o }); await noMeio?.(); if (!respostaApple) throw new Error('rede'); return { status:respostaApple }; };
const base = 'https://modo-estudo.example';
const chamar = (canal, acesso, acao, corpo, extra = {}) => servico.fetch(new Request(`${base}/api/canal/${canal}/${acao}`, { method:'POST', headers:{ ...(acesso ? { Authorization:'Bearer ' + acesso } : {}), ...extra }, body:typeof corpo === 'string' ? corpo : JSON.stringify(corpo || {}) }), env);

if (process.argv[2] === '--servir') {
  const tipos = { html:'text/html; charset=utf-8', js:'text/javascript', css:'text/css', png:'image/png', webmanifest:'application/manifest+json' };
  const cabecalhos = Object.fromEntries(readFileSync(new URL('_headers', pasta), 'utf8').split(/\r?\n/).slice(1).filter(Boolean).map(l => [l.slice(0, l.indexOf(':')).trim(), l.slice(l.indexOf(':') + 1).trim()]));
  let fone, chaves, codigo, soltar;
  createServer(async (p, r) => {
    const partes = []; for await (const x of p) partes.push(x);
    const host = 'http://' + p.headers.host, caminho = new URL(p.url, host).pathname, manda = (c, t, h = {}) => { r.writeHead(c, h); r.end(t); };
    try {
      if (caminho.startsWith('/api/')) { const x = await servico.fetch(new Request(host + p.url, { method:p.method, headers:p.headers, body:p.method === 'POST' ? Buffer.concat(partes) : undefined }), env); return manda(x.status, await x.text(), Object.fromEntries(x.headers)); }
      if (caminho === '/_teste/parear') { fone = await aparelho(); codigo = P.novoCodigo(); chaves = await P.chavesDo(codigo); await chamar(chaves.canal, chaves.acesso, 'abrir'); await chamar(chaves.canal, chaves.acesso, 'inscrever', fone); return manda(200, codigo); }
      if (caminho === '/_teste/ver') { const g = canais.get(chaves.canal).guarda, avisos = await g.get('avisos') || []; return manda(200, JSON.stringify({ guardado:JSON.stringify([...g.m]), existe:g.m.size > 0, avisos:await Promise.all(avisos.map(async a => ({ quando:a.quando, ...await P.abrirPacote(chaves, a.pacote) }))), recebidos:await Promise.all(entregas.filter(e => e.url === fone.endpoint).map(async e => P.abrirPacote(chaves, await fone.abrir(e.body)))) }), { 'Content-Type':'application/json; charset=utf-8' }); }
      // Num navegador de verdade: o sw.js instala e abre um pacote do PC com as regras da página valendo.
      if (caminho === '/_teste/sw') return manda(200, '<!DOCTYPE html><title>teste</title><pre id=r>rodando</pre><img src="/_teste/espera"><script src="/cripto.js"></script><script src="/_teste/sw.js"></script>', { ...cabecalhos, 'Content-Type':tipos.html });
      if (caminho === '/_teste/sw.js') return manda(200, `(async()=>{const r=document.getElementById('r');try{await navigator.serviceWorker.register('/sw.js');const s=await navigator.serviceWorker.ready;const c=await chavesDo('0123456789ABCDEF');await guardarCanal(c);const g=await lerCanal();const a=await abrirPacote(g,'${PACOTE}');let fora='passou';try{await fetch('https://example.com/')}catch{fora='barrado'}r.textContent='sw:'+s.active.state+' texto:'+a.t+' fora:'+fora}catch(e){r.textContent='erro '+e}fetch('/_teste/pronto')})()`, { ...cabecalhos, 'Content-Type':tipos.js });
      // A imagem segura o carregamento até o teste acabar; assim o navegador invisível espera o resultado.
      if (caminho === '/_teste/espera') { soltar = () => manda(404, ''); return; }
      if (caminho === '/_teste/pronto') { manda(200, ''); setTimeout(() => soltar?.(), 200); return; }
      const nome = caminho === '/' ? 'index.html' : caminho.slice(1);
      if (!/^[\w-]+\.\w+$/.test(nome)) return manda(404, '');
      manda(200, readFileSync(new URL(nome, pasta)), { ...cabecalhos, 'Content-Type':tipos[nome.split('.').pop()] });
    } catch (e) { manda(500, String(e)); }
  }).listen(+process.argv[3] || 8795, () => console.log('no ar'));
  setInterval(tocar, 500);
} else {
  let ok = 0; const ruim = [];
  const ver = (n, a, b) => { a = JSON.stringify(a); b = JSON.stringify(b); a === b ? ok++ : ruim.push(`FALHOU ${n}: veio ${a}, esperado ${b}`); };
  // O relógio anda à mão.
  const hoje = Date.now(); let agora = hoje; Date.now = () => agora;
  const avancar = async ms => { agora += ms; await tocar(); };
  const pacote = c => Buffer.alloc(304, c).toString('base64');
  const novo = async () => { const f = await aparelho(), c = await P.chavesDo(P.novoCodigo()); return { f, c, pede:(acao, corpo, extra) => chamar(c.canal, c.acesso, acao, corpo, extra), guarda:() => canais.get(c.canal).guarda }; };
  const pronto = async avisos => { const x = await novo(); await x.pede('abrir'); await x.pede('inscrever', x.f); if (avisos) ver('agenda aceita', (await x.pede('agenda', { avisos })).status, 200); return x; };

  // As chaves saem iguais nos dois lados e o pacote feito pelo PowerShell abre aqui (valores fixos, também em regras.ps1).
  const fixo = await P.chavesDo('0123456789ABCDEF');
  ver('canal igual ao do PC', fixo.canal, 'd3be47b842f97dad9e38e828343f5fcd');
  ver('pacote do PC abre', await P.abrirPacote(fixo, PACOTE), { q:1700000000000, t:'Estudo às 07:00', c:'Você tem 2 tarefas no PC.' });
  const mexido = Buffer.from(PACOTE, 'base64'); mexido[40] ^= 1;
  ver('pacote alterado nao abre', await P.abrirPacote(fixo, mexido.toString('base64')).then(() => 'abriu', () => 'recusou'), 'recusou');
  ver('codigo', /^[0-9A-HJKMNP-TV-Z]{16}$/.test(P.novoCodigo()), true);
  ver('chave nao sai do aparelho', [fixo.cifra.extractable, fixo.selo.extractable], [false, false]);

  // Quem pode o quê.
  const a = await novo();
  ver('sem senha', (await chamar(a.c.canal, '', 'abrir')).status, 401);
  ver('canal que nao existe', (await a.pede('agenda', { avisos:[] })).status, 404);
  ver('nao cria nada ao recusar', a.guarda().m.size, 0);
  ver('abrir', (await (await a.pede('abrir')).json()).chave.length, 87);
  ver('senha errada', (await chamar(a.c.canal, 'f'.repeat(64), 'estado')).status, 403);
  ver('outro site', (await a.pede('estado', {}, { Origin:'https://outro.example' })).status, 403);
  ver('PC antes do celular', (await a.pede('agenda', { avisos:[] })).status, 404);
  ver('rota errada', (await servico.fetch(new Request(base + '/api/canal/x/abrir', { method:'POST' }), env)).status, 404);
  const semS = (caminho, metodo) => servico.fetch(new Request('http://modo-estudo.example' + caminho, { method:metodo }), env);
  const desvio = await semS('/', 'GET'); ver('http vai para https', [desvio.status, desvio.headers.get('Location')], [308, 'https://modo-estudo.example/']);
  ver('http nao aceita pedidos', (await semS(`/api/canal/${a.c.canal}/abrir`, 'POST')).status, 403);
  ver('so POST', (await servico.fetch(new Request(`${base}/api/canal/${a.c.canal}/estado`), env)).status, 405);
  for (const e of ['http://web.push.apple.com/a', 'https://example.com/a', 'https://push.apple.com.example/a', 'https://xpush.apple.com/a', 'https://web.push.apple.com:8443/a', 'https://u:s@web.push.apple.com/a', 'https://127.0.0.1/a', 'x']) ver('so a Apple: ' + e, [enderecoValido(e), (await a.pede('inscrever', { ...a.f, endpoint:e })).status], [false, 400]);
  ver('inscrever', (await a.pede('inscrever', a.f)).status, 200);
  for (const [n, l] of Object.entries({ tamanho:[{ quando:agora, pacote:'curto' }], texto:[{ quando:agora, pacote:'ç'.repeat(408) }], hora:[{ quando:'x', pacote:pacote(1) }], longe:[{ quando:agora + 30 * 864e5, pacote:pacote(1) }], muitos:Array(41).fill({ quando:agora, pacote:pacote(1) }), nada:null })) ver('agenda ruim: ' + n, (await a.pede('agenda', { avisos:l })).status, 400);
  ver('json quebrado', (await a.pede('agenda', '{{')).status, 400); ver('grande demais', (await a.pede('agenda', 'x'.repeat(40000))).status, 413);
  ver('ainda sem PC', (await (await a.pede('estado')).json()).ligado, false);

  // Entrega na hora, uma vez só.
  const h = 3600e3, b = await pronto([{ quando:agora + 2 * h, pacote:pacote(2) }, { quando:agora + h, pacote:pacote(1) }]);
  entregas.length = 0; await avancar(h - 1000); ver('cedo demais', entregas.length, 0);
  await avancar(1000); ver('na hora', entregas.length, 1); ver('o iPhone abre', await b.f.abrir(entregas[0].body), pacote(1));
  const [, jwt, k] = /^vapid t=(.+), k=(.+)$/.exec(entregas[0].headers.Authorization), [c1, c2, c3] = jwt.split('.');
  ver('assinatura confere', await crypto.subtle.verify({ name:'ECDSA', hash:'SHA-256' }, await crypto.subtle.importKey('raw', u8(k), { name:'ECDSA', namedCurve:'P-256' }, false, ['verify']), u8(c3), Buffer.from(c1 + '.' + c2)), true);
  const jw = JSON.parse(Buffer.from(c2, 'base64url')); ver('assinatura para a Apple', [jw.aud, jw.sub, jw.exp > agora / 1000 && jw.exp < agora / 1000 + 86400], ['https://web.push.apple.com', base, true]);
  ver('nao segue desvio e vence em 30 min', [entregas[0].redirect, entregas[0].headers.TTL], ['manual', '1800']);
  await b.pede('agenda', { avisos:[{ quando:hoje + h, pacote:pacote(9) }, { quando:hoje + 2 * h, pacote:pacote(3) }] }); await avancar(1000); ver('nao repete o entregue', entregas.length, 1);
  await avancar(h); ver('segue com a agenda nova', await b.f.abrir(entregas[1].body), pacote(3));

  // Falhas: tenta de novo, não insiste para sempre, não entrega velho nem repetido.
  const c = await pronto([{ quando:agora + h, pacote:pacote(4) }]); entregas.length = 0; respostaApple = 500; await avancar(h); ver('Apple fora', entregas.length, 1);
  respostaApple = 201; await avancar(60e3); ver('tenta de novo', entregas.length, 2); await avancar(300e3); ver('e para', entregas.length, 2);
  await c.pede('agenda', { avisos:[{ quando:agora + h, pacote:pacote(5) }] }); entregas.length = 0; respostaApple = 0; for (let i = 0; i < 12; i++) await avancar(i ? 60e3 : h); ver('sem rede: 5 vezes', entregas.length, 5); respostaApple = 201;
  await c.pede('agenda', { avisos:[{ quando:agora + h, pacote:pacote(6) }] }); entregas.length = 0; await avancar(2 * h); ver('velho demais nao vai', entregas.length, 0);
  const t = agora + h; await c.pede('agenda', { avisos:[{ quando:t, pacote:pacote(7) }] }); noMeio = () => { noMeio = null; return c.pede('agenda', { avisos:[{ quando:t, pacote:pacote(8) }] }); }; await avancar(h); await avancar(60e3); ver('agenda trocada no meio do envio nao repete', entregas.length, 1);
  await c.pede('agenda', { avisos:[{ quando:agora + h, pacote:pacote(7) }] }); respostaApple = 410; await avancar(h); respostaApple = 201; ver('celular saiu: apaga tudo', [c.guarda().m.size, c.guarda().alarme], [0, null]);

  // O que fica guardado, e por quanto tempo.
  const d = await pronto([{ quando:agora + h, pacote:pacote(1) }]), guardado = JSON.stringify([...d.guarda().m]);
  ver('senha nao fica guardada', guardado.includes(d.c.acesso), false);
  ver('so o necessario', Object.keys(await d.guarda().get('canal')).sort(), ['acesso', 'criado', 'inscricao', 'origem', 'privada', 'publica', 'ultimo', 'visto']);
  ver('apagar', [(await d.pede('apagar')).status, d.guarda().m.size, d.guarda().alarme], [200, 0, null]);
  const e = await pronto(); await avancar(h); ver('sem PC em 1 hora: some', e.guarda().m.size, 0);
  const g = await pronto([]); await avancar(44 * 864e5); ver('44 dias: fica', g.guarda().m.size > 0, true); await avancar(864e5); ver('45 dias sem uso: some', g.guarda().m.size, 0);

  // A página só fala com o próprio endereço e não pede nada além de notificar.
  const fontes = ['app.js', 'sw.js', 'cripto.js', 'index.html', 'estilo.css', 'manifesto.webmanifest'].map(f => readFileSync(new URL(f, pasta), 'utf8')).join('\n');
  ver('nenhum endereco de fora', fontes.match(/https?:\/\/|\/\/[a-z]+\./g), null);
  ver('nenhum outro acesso ao iPhone', fontes.match(/geolocation|mediaDevices|getUserMedia|contacts|clipboard|DeviceMotion|DeviceOrientation|bluetooth|localStorage|document\.cookie|navigator\.share|type="file"/g), null);
  ver('regra do navegador bloqueia o resto', /default-src 'none'.*connect-src 'self'/.test(readFileSync(new URL('_headers', pasta), 'utf8')), true);
  console.log(`CELULAR: ${ok} passaram, ${ruim.length} falharam`); ruim.forEach(x => console.log(x)); process.exitCode = ruim.length ? 1 : 0;
}
