// Usado pela página e pelo sw.js. Do código saem quatro valores independentes: o nome do canal, a senha de acesso
// e as duas chaves que abrem os avisos. As chaves nunca saem do aparelho. O par em PowerShell é celular.ps1.
const LETRAS = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';   // sem I, L, O e U, fáceis de confundir
const bytesDe = s => new TextEncoder().encode(s);
const hexDe = b => [...b].map(x => x.toString(16).padStart(2, '0')).join('');
const novoCodigo = () => [...crypto.getRandomValues(new Uint8Array(16))].map(x => LETRAS[x % 32]).join('');
async function chavesDo(codigo) {
  const base = await crypto.subtle.importKey('raw', bytesDe(codigo), { name:'HMAC', hash:'SHA-256' }, false, ['sign']);
  const tirar = async nome => new Uint8Array(await crypto.subtle.sign('HMAC', base, bytesDe('modo-estudo/1/' + nome)));
  return { canal:hexDe((await tirar('canal')).slice(0, 16)), acesso:hexDe(await tirar('acesso')),
    // Não exportáveis: nem a própria página consegue lê-las depois.
    cifra:await crypto.subtle.importKey('raw', await tirar('cifra'), 'AES-CBC', false, ['decrypt']),
    selo:await crypto.subtle.importKey('raw', await tirar('selo'), { name:'HMAC', hash:'SHA-256' }, false, ['verify']) };
}
// Pacote: iv (16) + conteúdo cifrado + selo (32). Devolve { q: hora, t: título, c: texto }.
async function abrirPacote(chaves, pacote) {
  const b = Uint8Array.from(atob(pacote), c => c.charCodeAt(0)), fim = b.length - 32;
  if (!await crypto.subtle.verify('HMAC', chaves.selo, b.slice(fim), b.slice(0, fim))) throw new Error('selo');
  return JSON.parse(new TextDecoder().decode(await crypto.subtle.decrypt({ name:'AES-CBC', iv:b.slice(0, 16) }, chaves.cifra, b.slice(16, fim))));
}
// Uma gaveta só, no banco local da página.
function gaveta(modo, fazer) {
  return new Promise((ok, erro) => {
    const a = indexedDB.open('modo-estudo', 1);
    a.onupgradeneeded = () => a.result.createObjectStore('g');
    a.onerror = () => erro(a.error);
    a.onsuccess = () => { const t = a.result.transaction('g', modo), p = fazer(t.objectStore('g')); t.oncomplete = () => { a.result.close(); ok(p.result); }; t.onerror = t.onabort = () => { a.result.close(); erro(t.error); }; };
  });
}
const lerCanal = () => gaveta('readonly', g => g.get('canal'));
const guardarCanal = c => gaveta('readwrite', g => g.put(c, 'canal'));
const esquecerCanal = () => gaveta('readwrite', g => g.delete('canal'));
