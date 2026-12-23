import { getStore } from "@netlify/blobs";
import { handleSend, handleCount } from "../lib/handlers.mjs";

// الإدارة في دالة وحدة حتى يشملها حد محاولات واحد (الباقة المجانية: قاعدتين لكل مشروع)
export default (req) => {
  const store = getStore("push-subscriptions");
  return new URL(req.url).pathname === "/api/push/count" ? handleCount(req, store, process.env) : handleSend(req, store, process.env);
};
export const config = { path: ["/api/push/send", "/api/push/count"], rateLimit: { windowLimit: 10, windowSize: 60, aggregateBy: ["ip", "domain"] } };
