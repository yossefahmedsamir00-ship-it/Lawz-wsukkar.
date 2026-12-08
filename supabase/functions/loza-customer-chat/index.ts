const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";

function parseKeyMap(name: string): string[] {
  try {
    const value = JSON.parse(Deno.env.get(name) ?? "{}");
    return Object.values(value).filter((item): item is string => typeof item === "string" && item.length > 0);
  } catch {
    return [];
  }
}

const publicKeys = [
  ...parseKeyMap("SUPABASE_PUBLISHABLE_KEYS"),
  Deno.env.get("SUPABASE_ANON_KEY") ?? "",
].filter(Boolean);

const secretKeys = [
  ...parseKeyMap("SUPABASE_SECRET_KEYS"),
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
].filter(Boolean);

const databaseKey = secretKeys[0] ?? "";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "apikey, authorization, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
  "Vary": "Origin",
};

function respond(payload: unknown, status = 200): Response {
  return new Response(JSON.stringify(payload), { status, headers: corsHeaders });
}

function cleanText(value: unknown, maxLength: number): string {
  return typeof value === "string" ? value.trim().slice(0, maxLength) : "";
}

function validAccessCode(value: string): boolean {
  return /^[A-Za-z0-9_-]{32,64}$/.test(value);
}

async function hashAccessCode(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

function databaseHeaders(extra: Record<string, string> = {}): Headers {
  const headers = new Headers({
    apikey: databaseKey,
    "Content-Type": "application/json",
    ...extra,
  });

  // New Supabase secret keys are sent on apikey only. Legacy service_role keys are JWTs.
  if (!databaseKey.startsWith("sb_secret_")) {
    headers.set("Authorization", `Bearer ${databaseKey}`);
  }
  return headers;
}

async function databaseRequest(path: string, method = "GET", body?: unknown): Promise<any> {
  const response = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    method,
    headers: databaseHeaders(method === "POST" ? { Prefer: "return=representation" } : {}),
    body: body === undefined ? undefined : JSON.stringify(body),
  });

  const raw = await response.text();
  if (!response.ok) {
    console.error("Loza chat database request failed:", response.status);
    throw new Error("تعذر حفظ أو قراءة المحادثة من قاعدة البيانات.");
  }
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch {
    return raw;
  }
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return respond({ ok: false, error: "Method not allowed" }, 405);

  if (!SUPABASE_URL || !databaseKey || publicKeys.length === 0) {
    return respond({ ok: false, error: "خدمة المحادثة غير مكتملة الإعداد." }, 503);
  }

  const requestKey = request.headers.get("apikey") ?? "";
  if (!publicKeys.includes(requestKey)) {
    return respond({ ok: false, error: "مفتاح الاتصال غير صالح." }, 401);
  }

  try {
    const input = await request.json();
    const action = cleanText(input?.action, 20);
    const accessCode = cleanText(input?.access_code, 64);
    if (!validAccessCode(accessCode)) {
      return respond({ ok: false, error: "كود المحادثة غير صحيح." }, 400);
    }

    const tokenHash = await hashAccessCode(accessCode);

    if (action === "history") {
      const params = new URLSearchParams({
        select: "id,customer_name,phone,body,reply,status,created_at,replied_at",
        conversation_token_hash: `eq.${tokenHash}`,
        order: "created_at.asc",
        limit: "100",
      });
      const messages = await databaseRequest(`messages?${params.toString()}`);
      return respond({ ok: true, messages: Array.isArray(messages) ? messages : [] });
    }

    if (action === "send") {
      const customerName = cleanText(input?.customer_name, 100);
      const phone = cleanText(input?.phone, 30);
      const body = cleanText(input?.body, 2000);
      const digits = phone.replace(/\D/g, "");

      if (customerName.length < 2 || body.length < 2 || digits.length < 7) {
        return respond({ ok: false, error: "راجعي الاسم ورقم الهاتف والرسالة." }, 400);
      }
      if (!/^(?:\+|00)[0-9()\s.-]{7,28}$/.test(phone) || digits.length < 8 || digits.length > 15) {
        return respond({ ok: false, error: "صيغة رقم الهاتف غير صحيحة." }, 400);
      }

      // Basic anti-spam limit: at most four messages per phone number in five minutes.
      const since = new Date(Date.now() - 5 * 60 * 1000).toISOString();
      const rateParams = new URLSearchParams({
        select: "id",
        phone: `eq.${phone}`,
        created_at: `gte.${since}`,
        limit: "4",
      });
      const recent = await databaseRequest(`messages?${rateParams.toString()}`);
      if (Array.isArray(recent) && recent.length >= 4) {
        return respond({ ok: false, error: "وصلت رسائل كتير في وقت قصير. جربي بعد شوية." }, 429);
      }

      const inserted = await databaseRequest("messages?select=id,created_at", "POST", {
        customer_name: customerName,
        phone,
        body,
        status: "new",
        reply: null,
        conversation_token_hash: tokenHash,
      });
      const message = Array.isArray(inserted) ? inserted[0] : null;
      if (!message?.id) throw new Error("Message insert did not return an ID");
      return respond({ ok: true, message: { id: message.id, created_at: message.created_at } }, 201);
    }

    return respond({ ok: false, error: "طلب غير معروف." }, 400);
  } catch (error) {
    console.error("Loza customer chat request failed:", error instanceof Error ? error.message : "unknown");
    return respond({ ok: false, error: error instanceof Error ? error.message : "حدث خطأ غير متوقع." }, 400);
  }
});
