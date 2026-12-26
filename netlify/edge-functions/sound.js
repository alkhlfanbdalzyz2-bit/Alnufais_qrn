// للمعاينة فقط: GitHub يرسل الصوت بنوع «تنزيل» فيرفضه سفاري، فنمرّره بنوعه الصحيح.
const base = 'https://github.com/alkhlfanbdalzyz2-bit/Alnufais_qrn/releases/download/audio-v1/';
export default async request => {
  const name = new URL(request.url).pathname.split('/').pop();
  if (!/^[st]\d{3}\.(m4a|mp3)$/.test(name)) return new Response('', { status: 404 });
  const range = request.headers.get('range');
  const from = await fetch(base + name, { headers: range ? { range } : {} });
  const headers = new Headers({ 'content-type': name.endsWith('mp3') ? 'audio/mpeg' : 'audio/mp4', 'accept-ranges': 'bytes' });
  for (const key of ['content-length', 'content-range', 'etag']) if (from.headers.get(key)) headers.set(key, from.headers.get(key));
  return new Response(from.body, { status: from.status, headers });
};
export const config = { path: '/tatbiq/sound/*' };
