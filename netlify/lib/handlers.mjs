import crypto from "node:crypto";
import { sendPush } from "./webpush.mjs";

const json = (obj, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json; charset=utf-8" } });
const keyFor = (endpoint) => crypto.createHash("sha256").update(endpoint).digest("hex");

// خوادم الإشعارات المعروفة فقط (قوقل، أبل، موزيلا، مايكروسوفت): غيرها ممكن يستغل خادمنا لإرسال طلبات لأي عنوان
const PUSH_HOSTS = /^(fcm\.googleapis\.com|android\.googleapis\.com|jmt17\.google\.com|([a-z0-9-]+\.)*push\.apple\.com|([a-z0-9-]+\.)*push\.services\.mozilla\.com|([a-z0-9-]+\.)+notify\.windows\.com)$/;
const bytes = (s) => (typeof s === "string" && s.length < 200 ? Buffer.from(s, "base64url").length : 0);

function validSub(s) {
  if (!s || typeof s.endpoint !== "string" || s.endpoint.length >= 1000 || !s.keys) return false;
  let u;
  try { u = new URL(s.endpoint); } catch { return false; }
  return u.protocol === "https:" && !u.port && !u.username && !u.password && PUSH_HOSTS.test(u.hostname) &&
    bytes(s.keys.p256dh) === 65 && bytes(s.keys.auth) === 16;
}

// قراءة JSON بحد أقصى للحجم
async function readJson(req, max = 8000) {
  const text = await req.text();
  if (text.length > max) throw new Error("too large");
  return JSON.parse(text);
}

// مسار داخل الموقع فقط
const localPath = (v) => { const s = String(v || "/").trim(); return /^\/(?![/\\])/.test(s) ? s.slice(0, 200) : "/"; };

// POST = اشتراك ، DELETE = إلغاء
export async function handleSubscribe(req, store) {
  let body;
  try { body = await readJson(req); } catch { return json({ error: "bad json" }, 400); }
  const sub = body && body.subscription;
  if (!validSub(sub)) return json({ error: "invalid subscription" }, 400);
  const key = keyFor(sub.endpoint);
  if (req.method === "DELETE") { await store.delete(key); return json({ ok: true }); }
  if (req.method !== "POST") return json({ error: "method" }, 405);
  await store.setJSON(key, { endpoint: sub.endpoint, keys: { p256dh: sub.keys.p256dh, auth: sub.keys.auth }, at: Date.now() });
  return json({ ok: true });
}

function safeEqual(a, b) {
  const x = Buffer.from(String(a || "")), y = Buffer.from(String(b || ""));
  return x.length === y.length && x.length > 0 && crypto.timingSafeEqual(x, y);
}

// كل محاولة فاشلة تنسجل في سجلات Netlify (بدون كلمة المرور)
function isAdmin(req, env) {
  if (env.ADMIN_KEY && safeEqual(req.headers.get("x-admin-key"), env.ADMIN_KEY)) return true;
  console.warn("ADMIN_DENIED " + new URL(req.url).pathname);
  return false;
}

// POST {title, body, url} مع ترويسة x-admin-key
export async function handleSend(req, store, env, send = sendPush) {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  if (!isAdmin(req, env)) return json({ error: "كلمة المرور غير صحيحة" }, 401);
  if (!env.VAPID_PUBLIC_KEY || !env.VAPID_PRIVATE_KEY) return json({ error: "مفاتيح VAPID غير مضبوطة في Netlify" }, 500);
  let b;
  try { b = await readJson(req); } catch { return json({ error: "bad json" }, 400); }
  const title = String(b.title || "").trim().slice(0, 120);
  const text = String(b.body || "").trim().slice(0, 300);
  const url = localPath(b.url);
  if (!title) return json({ error: "اكتب عنوان الإشعار" }, 400);

  const r = await broadcast({ title, body: text, url, tag: "nufais-" + Date.now() }, store, env, send);
  return json({ ok: true, ...r });
}

function vapidFrom(env) {
  return { publicKey: env.VAPID_PUBLIC_KEY, privateKey: env.VAPID_PRIVATE_KEY, subject: env.VAPID_SUBJECT || "https://alnufaisqrn.com" };
}

// إرسال لكل المشتركين وحذف المنتهية
export async function broadcast(payload, store, env, send = sendPush) {
  const vapid = vapidFrom(env);
  const { blobs } = await store.list();
  let sent = 0, failed = 0, removed = 0;
  const errors = {};
  for (let i = 0; i < blobs.length; i += 50) {
    await Promise.all(blobs.slice(i, i + 50).map(async ({ key }) => {
      const sub = await store.get(key, { type: "json" });
      if (!sub) return;
      try {
        const status = await send(sub, payload, vapid);
        if (status >= 200 && status < 300) sent++;
        else if (status === 404 || status === 410) { await store.delete(key); removed++; }
        else { failed++; errors[status] = (errors[status] || 0) + 1; }
      } catch (e) { failed++; errors.network = (errors.network || 0) + 1; }
    }));
  }
  return { total: blobs.length, sent, failed, removed, errors };
}

// الإشعارات المجدولة: ترسل كل عنصر حان وقته مرة وحدة فقط
export async function runQueue(queue, store, meta, env, now = Date.now(), send = sendPush) {
  const log = [];
  if (!env.VAPID_PUBLIC_KEY || !env.VAPID_PRIVATE_KEY) return [{ error: "VAPID keys missing" }];
  for (const item of queue || []) {
    const t = Date.parse(item.at);
    if (!item.id || !item.title || isNaN(t)) { log.push({ id: item.id, skip: "invalid" }); continue; }
    if (t > now) continue;                                   // لسا ما حان وقته
    if (now - t > 6 * 3600 * 1000) continue;                 // فات وقته بأكثر من ٦ ساعات
    const mark = "sent:" + item.id;
    if (await meta.get(mark)) continue;                      // انرسل قبل
    await meta.set(mark, new Date(now).toISOString());       // نسجّل قبل الإرسال لمنع التكرار
    const url = localPath(item.url);
    const r = await broadcast({ title: String(item.title).slice(0, 120), body: String(item.body || "").slice(0, 300), url, tag: "nufais-" + item.id }, store, env, send);
    log.push({ id: item.id, ...r });
  }
  return log;
}

// عدد المشتركين (للوحة الإدارة)
export async function handleCount(req, store, env) {
  if (!isAdmin(req, env)) return json({ error: "كلمة المرور غير صحيحة" }, 401);
  const { blobs } = await store.list();
  return json({ count: blobs.length });
}

// تسجيل عدد المشتركين في السجل: عند كل تغيّر، ومرة كل ٢٤ ساعة على الأقل
export async function reportCount(store, meta, now = Date.now()) {
  const { blobs } = await store.list();
  const n = blobs.length;
  const prev = await meta.get("count", { type: "json" });
  if (!prev || prev.n !== n || now - prev.t > 24 * 3600 * 1000) {
    await meta.setJSON("count", { n, t: now });
    return { subscribers: n, previous: prev ? prev.n : null };
  }
  return null;
}
