// ينسخ الموقع الحالي داخل التطبيق كنسخة احتياطية تفتح بدون إنترنت
import { cpSync, mkdirSync, rmSync } from "node:fs";
import { fileURLToPath } from "node:url";
const app = fileURLToPath(new URL("..", import.meta.url));
rmSync(app + "www", { recursive: true, force: true });
mkdirSync(app + "www", { recursive: true });
for (const f of ["index.html", "sheikh.jpg", "sheikh-cut.webp", "og-image.jpg", "icon-192.png", "icon-512.png", "manifest.webmanifest"])
  cpSync(app + "../" + f, app + "www/" + f);
cpSync(app + "native/native-app.js", app + "www/native-app.js");
