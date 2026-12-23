// Gera as falas do Espectro em ../../sons, nas duas vozes. Só é preciso ao mudar uma frase ou uma receita.
// Uso, nesta pasta (Node 20 ou mais novo; baixa cerca de 700 MB): npm install kokoro-js@1.2.1 && node gerar.mjs [pasta] [falas, por vírgula]
import { KokoroTTS } from 'kokoro-js';
import fs from 'fs';
import { ler, passo, sombrio, receitas } from './sombrio.mjs';

const saida = process.argv[2] || '../../sons', so = process.argv[3]?.split(',');
// A escrita aqui é para o ritmo da fala; o texto do balão fica em Espectro.cs.
const falas = { voz: 'Go back, to work.', resmungo1: 'Hmm. This should be blocked.', resmungo2: 'Why are you here? Go study.', resmungo3: 'Hmm. You are wasting time again.', vitoria: 'Yes!', volta: 'Back to work. Stay focused, fella.', adeus: 'Finally. Goodbye.' };
// Quantos "HA" vêm depois da frase.
const risos = { vitoria: 4, adeus: 6 };
const voz = await KokoroTTS.from_pretrained('onnx-community/Kokoro-82M-v1.0-ONNX', { dtype: 'fp32', device: 'cpu' });
const dizer = async (texto, nome) => { await (await voz.generate(texto, { voice: 'am_onyx', speed: .86 })).save(`bruto/${nome}.wav`); return ler(`bruto/${nome}.wav`); };

// O gerador ri baixo e para no meio. Aqui a risada é um "HA!" só, repetido: cada um mais grave, e o último se alonga.
function comRisada({ r, s }, ha, quantos) {
  const aparar = (x, corte) => { let a = x.findIndex(v => Math.abs(v) > corte), b = x.length - 1; while (Math.abs(x[b]) < corte) b--; return x.slice(Math.max(0, a - .01 * r), b + .01 * r); };
  const frase = aparar(s, .01), h = aparar(ha.s, .015), pico = x => x.reduce((m, v) => Math.max(m, Math.abs(v)), 0), forca = pico(frase) / pico(h);
  const cada = Math.round(.27 * r), inicio = frase.length + Math.round(.16 * r), o = new Float64Array(inicio + cada * quantos + Math.round(.3 * r));
  o.set(frase);
  for (let i = 0; i < quantos; i++) {
    const ultimo = i === quantos - 1, x = passo(h, 1.08 - .2 * i / (quantos - 1)), n = Math.min(x.length, Math.round((ultimo ? .5 : .25) * r)), some = Math.round((ultimo ? .25 : .06) * r);
    for (let j = 0; j < n; j++) o[inicio + i * cada + j] += x[j] * forca * (1 - .18 * i / quantos) * Math.min(1, j / 60, (n - j) / some);
  }
  return { r, s: o };
}
function gravar(f, { r, s }) {
  const b = Buffer.alloc(44 + s.length * 2); b.write('RIFF'); b.writeUInt32LE(36 + s.length * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22); b.writeUInt32LE(r, 24); b.writeUInt32LE(r * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(s.length * 2, 40);
  s.forEach((v, i) => b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, v)) * 32767), 44 + i * 2)); fs.writeFileSync(f, b);
}

fs.mkdirSync('bruto', { recursive: true });
for (const f in falas) {
  if (so && !so.includes(f)) continue;
  const fala = await dizer(falas[f], f);
  if (risos[f]) gravar(`bruto/${f}.wav`, comRisada(fala, await dizer('Ha!', 'ha'), risos[f]));
  for (const r in receitas) console.log(`${r}-${f}.wav`, sombrio(`bruto/${f}.wav`, `${saida}/${r}-${f}.wav`, receitas[r]).toFixed(2) + ' s');
}
