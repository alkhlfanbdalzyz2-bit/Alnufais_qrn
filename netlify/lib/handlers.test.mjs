// node --test netlify/lib/
import test from "node:test";
import assert from "node:assert/strict";
import crypto from "node:crypto";
import { handleSubscribe, handleSend, handleCount } from "./handlers.mjs";

console.warn = () => {};
const store = () => { const m = new Map(); return { m, setJSON: async (k, v) => m.set(k, v), get: async (k) => m.get(k), delete: async (k) => m.delete(k), list: async () => ({ blobs: [...m.keys()].map((key) => ({ key })) }) }; };
const ecdh = crypto.createECDH("prime256v1"); ecdh.generateKeys();
const keys = { p256dh: ecdh.getPublicKey("base64url"), auth: crypto.randomBytes(16).toString("base64url") };
const req = (path, body, headers = {}) => new Request("https://x.test" + path, { method: "POST", headers, body: typeof body === "string" ? body : JSON.stringify(body) });
const sub = (endpoint, k = keys) => req("/api/push/subscribe", { subscription: { endpoint, keys: k } });
const env = { ADMIN_KEY: "k".repeat(20), VAPID_PUBLIC_KEY: "a", VAPID_PRIVATE_KEY: "b" };

test("يقبل اشتراكات المتصفحات الحقيقية", async () => {
  for (const e of ["https://fcm.googleapis.com/fcm/send/abc:def", "https://web.push.apple.com/QABC", "https://updates.push.services.mozilla.com/wpush/v2/x", "https://wns2-by3p.notify.windows.com/w/?token=x"]) {
    const s = store(); assert.equal((await handleSubscribe(sub(e), s)).status, 200, e); assert.equal(s.m.size, 1);
  }
});
test("يرفض أي عنوان ثاني", async () => {
  for (const e of ["https://evil.test/x", "http://fcm.googleapis.com/x", "https://fcm.googleapis.com.evil.test/x", "https://fcm.googleapis.com@evil.test/", "https://127.0.0.1/x", "https://evilpush.apple.com/x", "https://fcm.googleapis.com:8443/x", "bad"]) {
    const s = store(); assert.equal((await handleSubscribe(sub(e), s)).status, 400, e); assert.equal(s.m.size, 0);
  }
});
test("يرفض المفاتيح الخربانة والطلبات الكبيرة", async () => {
  const ok = "https://web.push.apple.com/x";
  assert.equal((await handleSubscribe(sub(ok, { p256dh: "AA", auth: "AA" }), store())).status, 400);
  assert.equal((await handleSubscribe(req("/s", "x".repeat(9000)), store())).status, 400);
});
test("الإدارة بكلمة المرور فقط، والرابط داخل الموقع", async () => {
  const s = store(); await handleSubscribe(sub("https://web.push.apple.com/x"), s);
  const out = [], send = async (_, p) => { out.push(p.url); return 201; };
  for (const h of [{}, { "x-admin-key": "" }, { "x-admin-key": "k".repeat(19) }]) {
    assert.equal((await handleSend(req("/api/push/send", { title: "t" }, h), s, env, send)).status, 401);
    assert.equal((await handleCount(req("/api/push/count", "", h), s, env)).status, 401);
  }
  assert.equal((await handleSend(req("/x", { title: "t" }, { "x-admin-key": "" }), s, { ...env, ADMIN_KEY: "" }, send)).status, 401);
  assert.equal(out.length, 0);
  for (const url of ["/#isha", "//evil.test", "/\\evil.test", "https://evil.test"]) await handleSend(req("/api/push/send", { title: "t", url }, { "x-admin-key": env.ADMIN_KEY }), s, env, send);
  assert.deepEqual(out, ["/#isha", "/", "/", "/"]);
});
