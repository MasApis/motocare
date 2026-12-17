import {
  buildSystemPrompt,
  validateChatRequest,
} from './prompt.js';

const GROQ_CHAT_URL = 'https://api.groq.com/openai/v1/chat/completions';
const GROQ_MODELS_URL = 'https://api.groq.com/openai/v1/models';
const REQUEST_TIMEOUT_MS = 50000;

// Batas laju sederhana; pemakaian normal tidak terblokir.
const RATE_LIMIT_PER_MINUTE = 15;
const RATE_LIMIT_PER_DAY = 300;

const PREFERRED_MODELS = [
  'openai/gpt-oss-120b',
  'openai/gpt-oss-20b',
  'qwen/qwen3.8-27b',
  'llama-3.3-70b-versatile',
  'llama-3.1-8b-instant',
  'llama3-70b-8192',
  'llama3-8b-8192',
];

// Model pengganti diingat selama isolate hidup agar tidak mengulang percobaan.
let activeModel = PREFERRED_MODELS[0];

export default {
  async fetch(request, env) {
    return handleChat(request, env);
  },
};

function json(status, body) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
    },
  });
}

function friendly(status, error, message) {
  return json(status, { error, message });
}

async function sha256Hex(text) {
  const digest = await crypto.subtle.digest(
    'SHA-256',
    new TextEncoder().encode(text),
  );
  return [...new Uint8Array(digest)]
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
}

async function checkRateLimit(request, env, now) {
  const kv = env.RATE_LIMIT;
  if (!kv) return { ok: true };

  const ip = request.headers.get('CF-Connecting-IP') || 'unknown';
  const minuteKey = `ip:${await sha256Hex(ip)}:${Math.floor(now / 60000)}`;
  const dayKey = `day:${new Date(now).toISOString().slice(0, 10)}`;

  try {
    const [minuteRaw, dayRaw] = await Promise.all([
      kv.get(minuteKey),
      kv.get(dayKey),
    ]);
    const minuteCount = Number(minuteRaw) || 0;
    const dayCount = Number(dayRaw) || 0;
    if (minuteCount >= RATE_LIMIT_PER_MINUTE || dayCount >= RATE_LIMIT_PER_DAY) {
      return { ok: false };
    }

    // shortcut: batas laju KV bersifat perkiraan (eventual consistency), cukup
    // untuk menjaga kuota gratis. Ganti ke Durable Object bila butuh ketat.
    await Promise.all([
      kv.put(minuteKey, String(minuteCount + 1), { expirationTtl: 120 }),
      kv.put(dayKey, String(dayCount + 1), { expirationTtl: 172800 }),
    ]);
    return { ok: true };
  } catch (_) {
    // Gangguan KV tidak boleh memblokir pemakaian normal.
    console.error('Rate limit KV error');
    return { ok: true };
  }
}

async function requestGroq(messages, model, apiKey, fetchImpl) {
  return fetchImpl(GROQ_CHAT_URL, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${apiKey}`,
    },
    body: JSON.stringify({
      model,
      messages,
      temperature: 0.2,
      max_tokens: 600,
    }),
    signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
  });
}

async function findFallbackModel(apiKey, currentModel, fetchImpl) {
  try {
    const response = await fetchImpl(GROQ_MODELS_URL, {
      headers: { Authorization: `Bearer ${apiKey}` },
      signal: AbortSignal.timeout(10000),
    });
    if (!response.ok) return null;
    const data = await response.json();
    const available = new Set(
      (Array.isArray(data.data) ? data.data : []).map((item) => item.id),
    );
    return (
      PREFERRED_MODELS.find(
        (model) => model !== currentModel && available.has(model),
      ) ?? null
    );
  } catch (_) {
    console.error('Gagal mengambil daftar model Groq');
    return null;
  }
}

async function readReply(response) {
  const data = await response.json();
  const content = data?.choices?.[0]?.message?.content;
  return typeof content === 'string' && content.trim()
    ? content.trim()
    : null;
}

export async function handleChat(
  request,
  env,
  { fetchImpl = fetch, now = Date.now() } = {},
) {
  if (request.method !== 'POST') {
    return friendly(405, 'method_not_allowed', 'Metode tidak didukung.');
  }

  const apiKey = String(env.GROQ_API_KEY ?? '').trim();
  if (!apiKey) {
    return friendly(
      503,
      'not_configured',
      'Layanan MotoAI belum siap. Coba lagi nanti.',
    );
  }

  let payload;
  try {
    payload = await request.json();
  } catch (_) {
    return friendly(400, 'invalid_request', 'Permintaan tidak valid.');
  }

  const validated = validateChatRequest(payload);
  if (!validated.ok) {
    return friendly(400, 'invalid_request', 'Permintaan tidak valid.');
  }

  const rate = await checkRateLimit(request, env, now);
  if (!rate.ok) {
    return friendly(
      429,
      'rate_limited',
      'Terlalu banyak permintaan. Coba lagi nanti.',
    );
  }

  const { messages, vehicle, components } = validated.data;
  const groqMessages = [
    { role: 'system', content: buildSystemPrompt(vehicle, components) },
    ...messages,
  ];

  let model = activeModel;
  let response;
  try {
    response = await requestGroq(groqMessages, model, apiKey, fetchImpl);
  } catch (error) {
    console.error('Groq request failed');
    return friendly(
      504,
      'ai_timeout',
      'Layanan MotoAI terlalu lama merespons. Coba lagi nanti.',
    );
  }

  if (response.ok) {
    const reply = await readReply(response);
    if (!reply) {
      return friendly(
        502,
        'empty_reply',
        'MotoAI belum bisa membalas. Coba lagi nanti.',
      );
    }
    return json(200, { reply });
  }

  const errorBody = await response.text().catch(() => '');
  const modelDecommissioned =
    response.status === 404 ||
    (response.status === 400 && errorBody.includes('model_decommissioned'));

  if (modelDecommissioned) {
    const fallback = await findFallbackModel(apiKey, model, fetchImpl);
    if (fallback) {
      model = fallback;
      activeModel = fallback;
      try {
        const retry = await requestGroq(
          groqMessages,
          model,
          apiKey,
          fetchImpl,
        );
        if (retry.ok) {
          const reply = await readReply(retry);
          if (reply) return json(200, { reply });
        }
      } catch (_) {
        console.error('Groq fallback request failed');
      }
    }
    return friendly(
      503,
      'model_unavailable',
      'MotoAI belum bisa menggunakan layanan AI saat ini. Coba lagi nanti.',
    );
  }

  if (response.status === 429) {
    return friendly(
      429,
      'rate_limited',
      'Batas penggunaan gratis AI tercapai. Coba lagi nanti.',
    );
  }
  if (response.status === 401 || response.status === 403) {
    console.error('Groq menolak kredensial server');
    return friendly(
      503,
      'ai_unavailable',
      'Layanan MotoAI sedang tidak tersedia. Coba lagi nanti.',
    );
  }
  if (response.status >= 500) {
    return friendly(
      502,
      'ai_unavailable',
      'Layanan MotoAI sedang mengalami gangguan sementara. Coba lagi nanti.',
    );
  }

  return friendly(
    502,
    'ai_unavailable',
    'MotoAI belum bisa membalas. Coba lagi nanti.',
  );
}
