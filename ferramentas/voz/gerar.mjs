// Gera as falas do Espectro em ../../sons, nas duas vozes. Só é preciso ao mudar uma frase ou uma receita.
// Uso, nesta pasta (Node 20 ou mais novo; baixa cerca de 700 MB): npm install kokoro-js@1.2.1 && node gerar.mjs
import { KokoroTTS } from 'kokoro-js';
import fs from 'fs';
import { sombrio, receitas } from './sombrio.mjs';

const saida = process.argv[2] || '../../sons';
// A escrita aqui é para o ritmo da fala; o texto do balão fica em Espectro.cs.
const falas = { voz: 'Go back, to work.', resmungo1: 'Hmm. This should be blocked.', resmungo2: 'Why are you here? Go study.', resmungo3: 'Hmm. You are wasting time again.' };
const voz = await KokoroTTS.from_pretrained('onnx-community/Kokoro-82M-v1.0-ONNX', { dtype: 'fp32', device: 'cpu' });
fs.mkdirSync('bruto', { recursive: true });
for (const f in falas) {
  await (await voz.generate(falas[f], { voice: 'am_onyx', speed: .86 })).save(`bruto/${f}.wav`);
  for (const r in receitas) console.log(`${r}-${f}.wav`, sombrio(`bruto/${f}.wav`, `${saida}/${r}-${f}.wav`, receitas[r]).toFixed(2) + ' s');
}
