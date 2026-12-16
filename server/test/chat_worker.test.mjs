import test from 'node:test';
import assert from 'node:assert/strict';

import { handleChat } from '../src/index.js';

const GROQ_KEY = 'kunci_uji_server_jangan_dipakai';

class FakeKV {
  constructor(initial = {}) {
    this.values = new Map(Object.entries(initial));
    this.puts = [];
  }

  async get(key) {
    return this.values.get(key) ?? null;
  }

  async put(key, value) {
    this.values.set(key, value);
    this.puts.push({ key, value });
  }
}

function validBody(overrides = {}) {
  return {
    messages: [{ role: 'user', content: 'Motor saya gredek saat tarikan awal.' }],
    vehicle: {
      name: 'Vario Harian',
      brand: 'Honda',
      model: 'Vario 160',
      currentKm: 1200,
    },
    components: [
      {
        type: 'engine_oil',
        remainingKm: 800,
        healthPercent: 40,
        statusLabel: 'Belum perlu diganti',
      },
    ],
    ...overrides,
  };
}

function request(body = validBody(), { ip = '203.0.113.7', method = 'POST' } = {}) {
  return new Request('https://motocare-chat.example/chat', {
    method,
    headers: {
      'content-type': 'application/json',
      'CF-Connecting-IP': ip,
    },
    body: method === 'POST' ? JSON.stringify(body) : undefined,
  });
}

function groqOk(content = 'Jawaban aman dari MotoAI') {
  return new Response(
    JSON.stringify({ choices: [{ message: { content } }] }),
    { status: 200, headers: { 'content-type': 'application/json' } },
  );
}

function groqStatus(status, body = '{}') {
  return new Response(body, {
    status,
    headers: { 'content-type': 'application/json' },
  });
}

function makeEnv(kv = new FakeKV()) {
  return { GROQ_API_KEY: GROQ_KEY, RATE_LIMIT: kv };
}

function makeFetch(responses) {
  const calls = [];
  const fetchImpl = async (url, init = {}) => {
    calls.push({ url: String(url), init });
    const next = responses.shift();
    if (!next) throw new Error('Tidak ada respons palsu tersisa');
    return typeof next === 'function' ? next() : next;
  };
  return { fetchImpl, calls };
}

function seedDailyLimit(kv, now, amount = 300) {
  const day = new Date(now).toISOString().slice(0, 10);
  kv.values.set(`day:${day}`, String(amount));
}

test('menolak metode selain POST', async () => {
  const env = makeEnv();
  const response = await handleChat(request(validBody(), { method: 'GET' }), env, {
    fetchImpl: async () => groqOk(),
  });

  assert.equal(response.status, 405);
});

test('menolak body JSON yang tidak valid', async () => {
  const env = makeEnv();
  const response = await handleChat(
    new Request('https://motocare-chat.example/chat', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: '{bukan json',
    }),
    env,
    { fetchImpl: async () => groqOk() },
  );

  assert.equal(response.status, 400);
  const body = await response.json();
  assert.equal(body.error, 'invalid_request');
});

test('menolak pesan kosong, terlalu panjang, dan bukan pesan user terakhir', async () => {
  const cases = [
    validBody({ messages: [] }),
    validBody({ messages: [{ role: 'user', content: '   ' }] }),
    validBody({ messages: [{ role: 'user', content: 'A'.repeat(301) }] }),
    validBody({ messages: [{ role: 'assistant', content: 'Halo' }] }),
    validBody({
      messages: Array.from({ length: 11 }, () => ({
        role: 'user',
        content: 'Pesan',
      })),
    }),
  ];

  for (const body of cases) {
    const response = await handleChat(request(body), makeEnv(), {
      fetchImpl: async () => groqOk(),
    });
    assert.equal(response.status, 400);
    const payload = await response.json();
    assert.equal(payload.error, 'invalid_request');
  }
});

test('menyusun prompt sistem dari konteks motor dan komponen di server', async () => {
  const { fetchImpl, calls } = makeFetch([groqOk('Penyebab: CVT kotor.')]);
  const response = await handleChat(request(), makeEnv(), { fetchImpl });

  assert.equal(response.status, 200);
  const payload = await response.json();
  assert.equal(payload.reply, 'Penyebab: CVT kotor.');
  assert.equal(calls.length, 1);
  assert.equal(calls[0].url, 'https://api.groq.com/openai/v1/chat/completions');
  assert.equal(
    calls[0].init.headers.Authorization ?? calls[0].init.headers.authorization,
    `Bearer ${GROQ_KEY}`,
  );

  const sent = JSON.parse(calls[0].init.body);
  assert.equal(sent.model, 'openai/gpt-oss-120b');
  assert.equal(sent.messages[0].role, 'system');
  assert.match(sent.messages[0].content, /MotoAI/);
  assert.match(sent.messages[0].content, /Vario Harian \(Honda Vario 160\)/);
  assert.match(sent.messages[0].content, /1200 km/);
  assert.match(sent.messages[0].content, /Oli Mesin: sisa 800 km \(40%/);
  assert.equal(sent.messages.at(-1).role, 'user');
  assert.equal(sent.messages.at(-1).content, 'Motor saya gredek saat tarikan awal.');

  const responseText = JSON.stringify(payload);
  assert.doesNotMatch(responseText, /gsk_/);
});

test('mencoba model cadangan saat model dipensiunkan', async () => {
  const { fetchImpl, calls } = makeFetch([
    groqStatus(
      400,
      '{"error":{"code":"model_decommissioned","message":"Model decommissioned"}}',
    ),
    new Response(
      JSON.stringify({ data: [{ id: 'openai/gpt-oss-120b' }, { id: 'openai/gpt-oss-20b' }] }),
      { status: 200 },
    ),
    groqOk('Jawaban cadangan'),
  ]);

  const response = await handleChat(request(), makeEnv(), { fetchImpl });
  const payload = await response.json();

  assert.equal(response.status, 200);
  assert.equal(payload.reply, 'Jawaban cadangan');
  assert.equal(calls.length, 3);
  assert.equal(JSON.parse(calls[0].init.body).model, 'openai/gpt-oss-120b');
  assert.equal(JSON.parse(calls[2].init.body).model, 'openai/gpt-oss-20b');
});

test('mengubah kuota Groq menjadi pesan ramah tanpa membocorkan kunci', async () => {
  const { fetchImpl } = makeFetch([
    groqStatus(429, '{"error":{"message":"rate limit reached"}}'),
  ]);
  const response = await handleChat(request(), makeEnv(), { fetchImpl });
  const payload = await response.json();

  assert.equal(response.status, 429);
  assert.match(payload.message, /coba lagi/i);
  assert.doesNotMatch(JSON.stringify(payload), /gsk_/);
});

test('membatasi 15 pesan per menit per IP', async () => {
  const env = makeEnv();
  const fetchImpl = async () => groqOk();

  for (let i = 0; i < 15; i++) {
    const response = await handleChat(request(), env, { fetchImpl });
    assert.equal(response.status, 200);
  }

  const blocked = await handleChat(request(), env, { fetchImpl });
  assert.equal(blocked.status, 429);
  const payload = await blocked.json();
  assert.equal(payload.error, 'rate_limited');
});

test('membatasi 300 pesan per hari secara global', async () => {
  const now = Date.now();
  const kv = new FakeKV();
  seedDailyLimit(kv, now);
  const env = makeEnv(kv);
  let groqCalls = 0;

  const response = await handleChat(request(), env, {
    fetchImpl: async () => {
      groqCalls++;
      return groqOk();
    },
    now,
  });

  assert.equal(response.status, 429);
  assert.equal(groqCalls, 0);
});

test('menolak permintaan jika GROQ_API_KEY belum diatur', async () => {
  const env = { RATE_LIMIT: new FakeKV() };
  const response = await handleChat(request(), env, {
    fetchImpl: async () => groqOk(),
  });

  assert.equal(response.status, 503);
  const payload = await response.json();
  assert.equal(payload.error, 'not_configured');
});
