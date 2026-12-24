// O carteiro entre o PC e o iPhone. Guarda, por canal, o endereço de notificação do celular e uma lista de
// "entregar isto a tal hora". O conteúdo chega cifrado pelo PC e só o celular abre: aqui não há chave para ler.
// Cada canal é um objeto isolado, com a própria chave de envio. Nada é registrado em log.

const HORA = 3600e3, DIA = 24 * HORA;
const LIMITES = { corpo:32768, avisos:40, pacote:408, futuro:20 * DIA, atraso:30 * 60e3, semUso:45 * DIA, semParear:HORA, tentativas:5 };
const texto = new TextEncoder();
const b64 = b => btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const deB64 = s => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), c => c.charCodeAt(0));
const juntar = (...partes) => { const tudo = new Uint8Array(partes.reduce((n, p) => n + p.length, 0)); let i = 0; for (const p of partes) { tudo.set(p, i); i += p.length; } return tudo; };
const resumo = async s => b64(await crypto.subtle.digest('SHA-256', texto.encode(s)));
const responder = (codigo, dados = {}) => new Response(JSON.stringify(dados), { status:codigo, headers:{ 'Content-Type':'application/json', 'Cache-Control':'no-store' } });

export default {
  async fetch(pedido, env) {
    // Sem criptografia nada é servido: a página vai para o https e o resto é recusado. Só os testes, neste PC, usam http.
    const url = new URL(pedido.url);
    if (url.protocol === 'http:' && !['localhost', '127.0.0.1'].includes(url.hostname)) {
      if (pedido.method !== 'GET') return responder(403);
      url.protocol = 'https:';
      return Response.redirect(url.href, 308);
    }
    if (!url.pathname.startsWith('/api/')) return env.PAGINA.fetch(pedido);
    const m = /^\/api\/canal\/([0-9a-f]{32})\/(abrir|inscrever|agenda|estado|apagar)$/.exec(url.pathname);
    if (!m) return responder(404);
    // Só a própria página chama daqui. O PC não é um navegador e não manda Origin.
    const origem = pedido.headers.get('Origin');
    if (origem && origem !== url.origin) return responder(403);
    if (pedido.method !== 'POST') return responder(405);
    return env.CANAL.get(env.CANAL.idFromName(m[1])).fetch(pedido);
  }
};

// Só os servidores de notificação da Apple. Sem isto, o serviço poderia ser usado para chamar qualquer endereço.
export function enderecoValido(s) {
  try { const u = new URL(s); return s.length < 1000 && u.protocol === 'https:' && !u.port && !u.username && !u.password && u.hostname.endsWith('.push.apple.com'); } catch { return false; }
}

export class Canal {
  constructor(ctx) { this.guarda = ctx.storage; }

  async fetch(pedido) {
    const url = new URL(pedido.url), acao = url.pathname.split('/').pop(), agora = Date.now();
    const acesso = /^Bearer ([0-9a-f]{64})$/.exec(pedido.headers.get('Authorization') || '')?.[1];
    if (!acesso) return responder(401);
    const bruto = await pedido.text();
    if (bruto.length > LIMITES.corpo) return responder(413);
    let dados;
    try { dados = bruto ? JSON.parse(bruto) : {}; } catch { return responder(400); }
    const marca = await resumo(acesso);
    let c = await this.guarda.get('canal');
    if (c && c.acesso !== marca) return responder(403);

    if (acao === 'abrir') {
      if (!c) {
        const par = await crypto.subtle.generateKey({ name:'ECDSA', namedCurve:'P-256' }, true, ['sign', 'verify']);
        c = { acesso:marca, origem:url.origin, criado:agora, privada:await crypto.subtle.exportKey('jwk', par.privateKey), publica:b64(await crypto.subtle.exportKey('raw', par.publicKey)), ultimo:0 };
        await this.guarda.put('canal', c);
        await this.marcar();
      }
      return responder(200, { chave:c.publica });
    }
    if (!c) return responder(404);

    if (acao === 'inscrever') {
      const { endpoint, p256dh, auth } = dados || {};
      if (typeof endpoint !== 'string' || !enderecoValido(endpoint) || !/^[\w-]{87}$/.test(p256dh) || !/^[\w-]{22}$/.test(auth)) return responder(400);
      c.inscricao = { endpoint, p256dh, auth };
      await this.guarda.put('canal', c);
      return responder(200);
    }
    if (acao === 'agenda') {
      // Sem celular inscrito não há para quem entregar.
      if (!c.inscricao) return responder(404);
      const lista = dados?.avisos;
      if (!Array.isArray(lista) || lista.length > LIMITES.avisos || lista.some(a => !Number.isSafeInteger(a?.quando) || a.quando > agora + LIMITES.futuro || typeof a.pacote !== 'string' || a.pacote.length !== LIMITES.pacote || !/^[A-Za-z0-9+/=]+$/.test(a.pacote))) return responder(400);
      // O que já foi entregue não volta, mesmo com o relógio do PC atrasado.
      const avisos = lista.filter(a => a.quando > c.ultimo).map(({ quando, pacote }) => ({ quando, pacote })).sort((a, b) => a.quando - b.quando);
      c.visto = agora;
      await this.guarda.put({ canal:c, avisos });
      await this.marcar();
      return responder(200);
    }
    if (acao === 'estado') return responder(200, { ligado:!!c.visto, avisos:await this.guarda.get('avisos') || [] });
    if (acao === 'apagar') { await this.limpar(); return responder(200); }
  }

  async limpar() { await this.guarda.deleteAlarm(); await this.guarda.deleteAll(); }

  // O despertador toca no próximo aviso ou quando o canal vence, o que vier antes.
  async marcar() {
    const c = await this.guarda.get('canal');
    if (!c) return;
    const avisos = await this.guarda.get('avisos') || [];
    const vence = c.visto ? c.visto + LIMITES.semUso : c.criado + LIMITES.semParear;
    await this.guarda.setAlarm(Math.max(Date.now(), Math.min(vence, ...avisos.map(a => a.de || a.quando))));
  }

  async alarm() {
    const c = await this.guarda.get('canal'), agora = Date.now();
    if (!c) return;
    if (agora >= (c.visto ? c.visto + LIMITES.semUso : c.criado + LIMITES.semParear)) return this.limpar();
    const feitos = new Map(), adiados = new Map();
    let sumiu = false;
    for (const a of await this.guarda.get('avisos') || []) {
      if ((a.de || a.quando) > agora) continue;
      if (agora - a.quando > LIMITES.atraso) { feitos.set(a.pacote, a.quando); continue; }
      let codigo = 0;
      try { codigo = await entregar(c, a.pacote); } catch { }
      if (codigo === 404 || codigo === 410) { sumiu = true; break; }   // o celular tirou o app ou a permissão
      const vezes = (a.vezes || 0) + 1;
      if (codigo >= 200 && codigo < 300 || (codigo && codigo < 500 && codigo !== 429) || vezes >= LIMITES.tentativas) feitos.set(a.pacote, a.quando);
      else adiados.set(a.pacote, { ...a, vezes, de:agora + 60e3 });
    }
    if (sumiu) return this.limpar();
    // Lê de novo: durante o envio, o PC pode ter trocado a agenda ou o celular pode ter desconectado.
    const atual = await this.guarda.get('canal');
    if (!atual) return;
    const avisos = await this.guarda.get('avisos') || [];
    atual.ultimo = Math.max(atual.ultimo, ...feitos.values());
    // A agenda trocada no meio do envio traz pacotes novos para a mesma hora: a hora entregue vale para eles também.
    await this.guarda.put({ canal:atual, avisos:avisos.filter(a => a.quando > atual.ultimo || adiados.has(a.pacote)).map(a => adiados.get(a.pacote) || a) });
    await this.marcar();
  }
}

// Web Push: RFC 8291 (cifra para o aparelho) e RFC 8292 (assinatura de quem envia).
export async function entregar(c, pacote) {
  const { endpoint, p256dh, auth } = c.inscricao;
  if (!enderecoValido(endpoint)) return 400;
  return (await fetch(endpoint, { method:'POST', redirect:'manual', body:await cifrarParaAparelho(texto.encode(pacote), deB64(p256dh), deB64(auth)),
    headers:{ TTL:'1800', Urgency:'high', 'Content-Type':'application/octet-stream', 'Content-Encoding':'aes128gcm', Authorization:`vapid t=${await assinar(c, new URL(endpoint).origin)}, k=${c.publica}` } })).status;
}
async function assinar(c, destino) {
  const chave = await crypto.subtle.importKey('jwk', c.privada, { name:'ECDSA', namedCurve:'P-256' }, false, ['sign']);
  const base = [{ typ:'JWT', alg:'ES256' }, { aud:destino, exp:Math.floor(Date.now() / 1000) + 3600, sub:c.origem }].map(x => b64(texto.encode(JSON.stringify(x)))).join('.');
  return base + '.' + b64(await crypto.subtle.sign({ name:'ECDSA', hash:'SHA-256' }, chave, texto.encode(base)));
}
async function hkdf(sal, segredo, info, bytes) {
  const k = await crypto.subtle.importKey('raw', segredo, 'HKDF', false, ['deriveBits']);
  return new Uint8Array(await crypto.subtle.deriveBits({ name:'HKDF', hash:'SHA-256', salt:sal, info }, k, bytes * 8));
}
async function cifrarParaAparelho(claro, chaveAparelho, auth) {
  const curva = { name:'ECDH', namedCurve:'P-256' };
  const par = await crypto.subtle.generateKey(curva, true, ['deriveBits']);
  const minha = new Uint8Array(await crypto.subtle.exportKey('raw', par.publicKey));
  const comum = new Uint8Array(await crypto.subtle.deriveBits({ name:'ECDH', public:await crypto.subtle.importKey('raw', chaveAparelho, curva, false, []) }, par.privateKey, 256));
  const segredo = await hkdf(auth, comum, juntar(texto.encode('WebPush: info\0'), chaveAparelho, minha), 32);
  const sal = crypto.getRandomValues(new Uint8Array(16));
  const chave = await crypto.subtle.importKey('raw', await hkdf(sal, segredo, texto.encode('Content-Encoding: aes128gcm\0'), 16), 'AES-GCM', false, ['encrypt']);
  const iv = await hkdf(sal, segredo, texto.encode('Content-Encoding: nonce\0'), 12);
  const cifrado = new Uint8Array(await crypto.subtle.encrypt({ name:'AES-GCM', iv }, chave, juntar(claro, new Uint8Array([2]))));
  return juntar(sal, new Uint8Array([0, 0, 16, 0, minha.length]), minha, cifrado);
}
