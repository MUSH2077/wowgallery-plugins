import crypto from 'node:crypto';

const KEY = Buffer.from('00112233445566778899aabbccddeeff', 'hex');
const IV = Buffer.from('0102030405060708090a0b0c0d0e0f10', 'hex');

export default function fixtures(req) {
  if (req.url.includes('/v1/videos')) {
    return {
      status: 200,
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        items: [{ id: 'vid-1', title: 'Proxy Sample Video', coverUrl: 'https://api.example.com/v/1.webp' }],
      }),
    };
  }
  const cipher = crypto.createCipheriv('aes-128-ctr', KEY, IV);
  const encrypted = Buffer.concat([cipher.update(Buffer.from('DEMO-MP4-SEGMENT-PAYLOAD')), cipher.final()]);
  return {
    status: req.headers?.Range ? 206 : 200,
    headers: { 'content-type': 'application/octet-stream' },
    body: encrypted,
  };
}
