// Deixa uma fala grave e sombria sem borrar as consoantes. Usado por gerar.mjs.
import fs from 'fs';
const R = 44100, P = 2 * Math.PI;
export function ler(f) { const b = fs.readFileSync(f); let p = 12, fmt, d; while (p + 8 <= b.length) { const id = b.toString('latin1', p, p + 4), n = b.readUInt32LE(p + 4); if (id == 'fmt ') fmt = { t: b.readUInt16LE(p + 8), c: b.readUInt16LE(p + 10), r: b.readUInt32LE(p + 12), b: b.readUInt16LE(p + 22) }; if (id == 'data') d = b.subarray(p + 8, p + 8 + n); p += 8 + n + n % 2; } const w = fmt.b / 8, o = new Float64Array(d.length / w / fmt.c); for (let i = 0; i < o.length; i++) { const q = i * w * fmt.c; o[i] = fmt.b == 32 ? d.readFloatLE(q) : d.readInt16LE(q) / 32768; } return { r: fmt.r, s: o }; }
// Interpolação cúbica: passo > 1 encurta e deixa agudo; < 1 alonga e deixa grave.
export function passo(s, k) { const o = new Float64Array(Math.floor((s.length - 3) / k)); for (let i = 0; i < o.length; i++) { const x = i * k, j = Math.floor(x), t = x - j, a = s[j - 1] || 0, b = s[j], c = s[j + 1], d = s[j + 2]; o[i] = b + .5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a))); } return o; }
// Muda a duração sem mudar o tom (WSOLA).
function tempo(s, k) { const N = 1764, H = N / 2, B = 500, n = Math.floor(s.length * k), o = new Float64Array(n + N); let ant = 0; for (let y = 0; y < n; y += H) { let c = Math.floor(y / k); if (y) { const alvo = ant + H; let m = -1e9, z = c; for (let e = -B; e <= B; e += 4) { const q = c + e; if (q < 0) continue; let v = 0, u = 1e-9; for (let i = 0; i < H; i += 4) { const g = s[q + i] || 0; v += (s[alvo + i] || 0) * g; u += g * g; } v /= Math.sqrt(u); if (v > m) { m = v; z = q; } } c = z; } for (let i = 0; i < N; i++) o[y + i] += (s[c + i] || 0) * (.5 - .5 * Math.cos(P * i / N)); ant = c; } return o.subarray(0, n); }
const tom = (s, k) => tempo(passo(s, k), k);
// Contorno da voz (LPC): separa a "boca" (articulação) das cordas (tom).
function lpc(x, o) { const r = []; for (let k = 0; k <= o; k++) { let v = 0; for (let i = k; i < x.length; i++) v += x[i] * x[i - k]; r.push(v); } r[0] = r[0] * 1.0005 + 1e-7; let a = [1], e = r[0]; for (let i = 1; i <= o; i++) { let k = 0; for (let j = 0; j < i; j++) k -= a[j] * r[i - j]; k /= e; const b = a.concat(0); for (let j = 1; j <= i; j++) b[j] += k * (a[i - j]); a = b; e *= 1 - k * k; } return { a, g: Math.sqrt(e) }; }
// Tom de um, articulação do outro.
function grave(s, k, boca) { const c = tom(s, k), m = tom(s, boca), N = 1536, H = 384, O = 46, n = Math.min(c.length, m.length), o = new Float64Array(n + N), pre = x => x.map((v, i) => v - .9 * (x[i - 1] || 0)), cp = pre(c), mp = pre(m), w = Float64Array.from({ length: N }, (_, i) => .5 - .5 * Math.cos(P * i / N));
  for (let y = 0; y + N < n; y += H) { const jc = w.map((v, i) => v * cp[y + i]), A = lpc(jc, O), B = lpc(w.map((v, i) => v * mp[y + i]), O), g = B.g / A.g, u = new Float64Array(N); for (let i = 0; i < N; i++) { let v = 0; for (let j = 0; j <= O && j <= i; j++) v += A.a[j] * jc[i - j]; v *= Math.min(g, 30); for (let j = 1; j <= O && j <= i; j++) v -= B.a[j] * u[i - j]; u[i] = v; o[y + i] += v * .667 * w[i]; } }
  let z = 0; return o.subarray(0, n).map(v => z = v + .9 * z); }
function bi(s, tipo, f, q, db = 0) { const w = P * f / R, c = Math.cos(w), a = Math.sin(w) / 2 / q, A = 10 ** (db / 40); let b0, b1, b2, a0, a1, a2; if (tipo == 'lp') [b0, b1, b2, a0, a1, a2] = [(1 - c) / 2, 1 - c, (1 - c) / 2, 1 + a, -2 * c, 1 - a]; else if (tipo == 'hp') [b0, b1, b2, a0, a1, a2] = [(1 + c) / 2, -1 - c, (1 + c) / 2, 1 + a, -2 * c, 1 - a]; else [b0, b1, b2, a0, a1, a2] = [1 + a * A, -2 * c, 1 - a * A, 1 + a / A, -2 * c, 1 - a / A]; let x1 = 0, x2 = 0, y1 = 0, y2 = 0; return s.map(x => { const y = (b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0; x2 = x1; x1 = x; y2 = y1; y1 = y; return y; }); }
function nivela(s, alvo) { let e = 0; const g0 = Math.exp(-1 / (.004 * R)), g1 = Math.exp(-1 / (.12 * R)); return s.map(x => { const a = Math.abs(x); e = a > e ? a + (e - a) * g0 : a + (e - a) * g1; return x * Math.min(4, Math.pow(alvo / Math.max(e, .02), .55)); }); }
export const receitas = {
  // tom: altura da voz; boca: articulação (perto de 1 = nítida); baixa: camada uma oitava abaixo; rouco: saturação; sala: eco; rosna: tremor.
  abismo: { tom: .69, boca: .999, baixa: .45, rouco: 2.4, sala: .09, rosna: .12 },
  carrasco: { tom: .8, boca: .999, baixa: .45, rouco: 2.4, sala: .09, rosna: .12 }
};
export function sombrio(ent, sai, r) {
  const e = ler(ent); let s = passo(e.s, e.r / R); let i0 = s.findIndex(x => Math.abs(x) > .012), i1 = s.length - 1; while (Math.abs(s[i1]) < .008) i1--; s = s.slice(Math.max(0, i0 - 900), i1 + 2600);
  const v = r.boca ? grave(s, r.tom, r.boca) : tom(s, r.tom), g = bi(bi(tom(s, r.tom * .5), 'lp', 420, .7), 'hp', 45, .7), n = v.length, cauda = Math.floor(.45 * R);
  // As consoantes vêm da voz original, só um pouco mais grave: é o que mantém a frase clara.
  const ar = bi(tom(s, r.boca || Math.min(1, r.tom + .12)), 'hp', 3200, .7);
  let m = new Float64Array(n + cauda); for (let i = 0; i < n; i++) { const x = v[i] + (r.ar ?? .35) * (ar[i] || 0); m[i] = .7 * x + .3 * Math.tanh(x * r.rouco * 3) / r.rouco + r.baixa * 2 * (g[i] || 0); }
  if (r.rosna) { let fa = 0; for (let i = 0; i < n; i++) { fa += (31 + 5 * Math.sin(i / 5200)) / R; m[i] *= 1 - r.rosna * (.5 + .5 * Math.sin(P * fa)); } }
  m = bi(m, 'hp', 55, .7); m = bi(m, 'pk', 120, .8, 4); m = bi(m, 'pk', 380, 1, -3.5); m = bi(m, 'pk', 2700, .8, 5); m = nivela(m, .35);
  const abre = new Float64Array(m.length); { let e = 0; for (let i = 0; i < m.length; i++) { const a = Math.abs(m[i]); e = a > e ? a : a + (e - a) * Math.exp(-1 / (.06 * R)); abre[i] = Math.max(.06, 1 - e * 5); } }
  const lado = at => { const o = Float64Array.from(m); for (const a of at) { let lp = 0; const l = new Float64Array(m.length), d = Math.floor(a * R); for (let i = d; i < l.length; i++) { lp += .22 * (m[i - d] + .55 * l[i - d] - lp); l[i] = lp; o[i] += r.sala * abre[i] * lp; } } return o; };
  const L = lado([.041, .067, .097]), D = lado([.047, .073, .089]); let p = 0; for (const c of [L, D]) for (const x of c) p = Math.max(p, Math.abs(x)); const f = .92 / p, b = Buffer.alloc(44 + m.length * 4); b.write('RIFF'); b.writeUInt32LE(36 + m.length * 4, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(2, 22); b.writeUInt32LE(R, 24); b.writeUInt32LE(R * 4, 28); b.writeUInt16LE(4, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(m.length * 4, 40); for (let i = 0; i < m.length; i++) { const z = Math.min(1, (m.length - i) / 4000) * f * 32767; b.writeInt16LE(Math.round(L[i] * z), 44 + i * 4); b.writeInt16LE(Math.round(D[i] * z), 46 + i * 4); } fs.writeFileSync(sai, b); return m.length / R;
}
