// Uji waktu respons Groq API (ringan, tidak memakai token chat).
// Jalankan: k6 run -e GROQ_API_KEY=kunci_anda groq.js
import http from 'k6/http';
import { check, sleep } from 'k6';
export const options = { vus: 1, duration: '30s' };
export default function () {
  const r = http.get('https://api.groq.com/openai/v1/models',
    { headers: { Authorization: `Bearer ${__ENV.GROQ_API_KEY}` } });
  check(r, {
    'Status HTTP 200': (x) => x.status === 200,
    'Model openai/gpt-oss-120b tersedia': (x) => x.status === 200 && x.body.includes('openai/gpt-oss-120b'),
  });
  sleep(2);
}
