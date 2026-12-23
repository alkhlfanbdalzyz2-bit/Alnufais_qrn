import { getStore } from "@netlify/blobs";
import { handleSubscribe } from "../lib/handlers.mjs";
export default (req) => handleSubscribe(req, getStore("push-subscriptions"));
export const config = { path: "/api/push/subscribe", rateLimit: { windowLimit: 20, windowSize: 60, aggregateBy: ["ip", "domain"] } };
