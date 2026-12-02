// =====================================================================
// حِرفة وبيت | Edge Function: send-fcm-notification
// تستقبل طلبًا من قاعدة البيانات (مشغل على جدول notifications أو broadcasts)
// وترسل إشعار Push عبر Firebase Cloud Messaging (HTTP v1).
//
// المتغيرات السرية المطلوبة (Supabase > Edge Functions > Secrets):
//   (السر المشترك يُتحقق منه تلقائيًا عبر الدالة verify_webhook_secret في قاعدة البيانات)
//   FIREBASE_SERVICE_ACCOUNT  : محتوى ملف JSON لحساب الخدمة من Firebase
// SUPABASE_URL و SUPABASE_SERVICE_ROLE_KEY متوفرة تلقائيًا داخل كل Edge Function.
// =====================================================================

import { createClient } from "jsr:@supabase/supabase-js@2";

type PushPayload = {
  user_id?: string;      // إشعار لمستخدم واحد (كل أجهزته)
  topic?: string;        // أو بث لموضوع: all_users | all_customers | all_families
  title: string;
  body: string;
  data?: Record<string, unknown>;
};

type ServiceAccount = { client_email: string; private_key: string; project_id: string };

// تخزين مؤقت لتوكن Google داخل نفس النسخة لتقليل الطلبات
let cachedToken: { value: string; expiresAt: number } | null = null;

/** يحوّل نصًا إلى Base64URL (مطلوب لتوقيع JWT) */
function base64Url(input: ArrayBuffer | string): string {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : new Uint8Array(input);
  let binary = "";
  bytes.forEach((b) => (binary += String.fromCharCode(b)));
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** يستورد المفتاح الخاص (PEM) لحساب الخدمة لاستخدامه في التوقيع RS256 */
async function importPrivateKey(pem: string): Promise<CryptoKey> {
  const body = pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(body), (c) => c.charCodeAt(0));
  return crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
}

/** يحصل على Access Token من Google باستخدام حساب الخدمة (OAuth2 JWT Bearer) */
async function getGoogleAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.expiresAt > now + 60) return cachedToken.value;

  const header = base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64Url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const key = await importPrivateKey(sa.private_key);
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(`${header}.${claims}`));
  const jwt = `${header}.${claims}.${base64Url(signature)}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: jwt }),
  });
  const json = await res.json();
  if (!res.ok) throw new Error(`Google token error: ${JSON.stringify(json)}`);
  cachedToken = { value: json.access_token, expiresAt: now + (json.expires_in ?? 3600) };
  return json.access_token;
}

/** FCM يقبل قيم data كنصوص فقط */
function stringifyData(data: Record<string, unknown> = {}): Record<string, string> {
  return Object.fromEntries(Object.entries(data).map(([k, v]) => [k, typeof v === "string" ? v : JSON.stringify(v)]));
}

/** يرسل رسالة واحدة إلى توكن جهاز أو موضوع، ويعيد true إذا كان التوكن غير صالح */
async function sendToFcm(sa: ServiceAccount, accessToken: string, target: { token?: string; topic?: string }, p: PushPayload) {
  const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
    method: "POST",
    headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      message: {
        ...target,
        notification: { title: p.title, body: p.body },
        data: stringifyData(p.data),
        android: { priority: "high", notification: { channel_id: "herfa_default", sound: "default" } },
        apns: { payload: { aps: { sound: "default" } } },
      },
    }),
  });
  if (res.ok) return { invalidToken: false };
  const text = await res.text();
  return { invalidToken: text.includes("UNREGISTERED") || text.includes("INVALID_ARGUMENT"), error: text };
}

Deno.serve(async (req) => {
  const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

  // 1) التحقق من أن الطلب قادم من قاعدة بياناتنا (السر مخزن في private.config)
  const secret = req.headers.get("x-webhook-secret") ?? "";
  const { data: valid } = await supabase.rpc("verify_webhook_secret", { p_secret: secret });
  if (valid !== true) return new Response("unauthorized", { status: 401 });

  const rawAccount = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
  if (!rawAccount) {
    // Firebase غير مربوط بعد: الإشعار محفوظ داخل التطبيق ولكن لا يُرسل Push
    return Response.json({ skipped: "FIREBASE_SERVICE_ACCOUNT not set" });
  }

  try {
    const payload = (await req.json()) as PushPayload;
    const sa = JSON.parse(rawAccount) as ServiceAccount;
    const accessToken = await getGoogleAccessToken(sa);

    // 2) بث لموضوع
    if (payload.topic) {
      const r = await sendToFcm(sa, accessToken, { topic: payload.topic }, payload);
      return Response.json({ topic: payload.topic, ok: !r.error, error: r.error });
    }

    // 3) إشعار فردي: جلب كل أجهزة المستخدم
    const { data: devices } = await supabase.from("user_devices").select("fcm_token").eq("user_id", payload.user_id);

    let sent = 0;
    const invalid: string[] = [];
    for (const d of devices ?? []) {
      const r = await sendToFcm(sa, accessToken, { token: d.fcm_token }, payload);
      if (r.invalidToken) invalid.push(d.fcm_token);
      else if (!r.error) sent++;
    }
    // 4) تنظيف التوكنات المنتهية
    if (invalid.length) await supabase.from("user_devices").delete().in("fcm_token", invalid);

    return Response.json({ sent, removed: invalid.length });
  } catch (e) {
    return Response.json({ error: String(e) }, { status: 500 });
  }
});
