// Acorda quando chega um aviso, abre o pacote com as chaves deste aparelho e o mostra. Não guarda nada.
importScripts('cripto.js');
const ptBR = (self.navigator.language || '').startsWith('pt');
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('push', e => e.waitUntil((async () => {
  // O iPhone exige mostrar algo a cada entrega. Se o pacote não abrir, sai um texto neutro.
  let aviso = { t:'Modo Estudo', c:ptBR ? 'Abra o app no PC.' : 'Open the app on your PC.' };
  try { aviso = await abrirPacote(await lerCanal(), e.data.text()); } catch { }
  await self.registration.showNotification(aviso.t, { body:aviso.c, icon:'icone-512.png' });
})()));
self.addEventListener('notificationclick', e => {
  e.notification.close();
  e.waitUntil(self.clients.matchAll({ type:'window' }).then(j => j.length ? j[0].focus() : self.clients.openWindow('/')));
});
