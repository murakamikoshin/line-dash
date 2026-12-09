// 審査まわり(Mac なしで提出まで)。ci/asc_submit_request.json を submit-review ブランチに push すると GitHub Actions「Review」が動く。
//   {"version": "1.0.2", "build": 10, "submit": true}
//   "replace": true を足すと、そのバージョンが審査待ち・審査中なら取り下げてから新しいビルドで出し直す
// 1. バージョンが無ければ作る(リリースの仕方は配信中のものと同じ)  2. 新機能の文を store/whats_new/<version>.json から全言語に入れる
// 3. ビルドの処理が終わるのを待って(最大60分)そのバージョンに選ぶ  4. submit が true なら審査に出す
// version を空にすると状態の表示だけ。説明文・スクショ・課金商品はここでは触らない(Store ワークフロー)。
import { createSign } from "node:crypto";
import { readFileSync, existsSync } from "node:fs";
const BUNDLE = "com.koshin.nazotterun";
const req = JSON.parse(readFileSync("ci/asc_submit_request.json", "utf8"));
const LOCALES = {
  ja: "ja", en: "en-US", "en-GB": "en-GB", "en-AU": "en-AU", de: "de-DE", fr: "fr-FR", "fr-CA": "fr-CA", it: "it",
  es: "es-ES", "es-419": "es-MX", "pt-BR": "pt-BR", "pt-PT": "pt-PT", nl: "nl-NL", ru: "ru", uk: "uk", pl: "pl", cs: "cs",
  sk: "sk", sl: "sl-SI", hr: "hr", hu: "hu", ro: "ro", sv: "sv", nb: "no", da: "da", fi: "fi", el: "el", tr: "tr", ca: "ca",
  he: "he", ar: "ar-SA", "zh-Hans": "zh-Hans", "zh-Hant": "zh-Hant", ko: "ko", th: "th", vi: "vi", id: "id", ms: "ms",
  hi: "hi", bn: "bn-BD", gu: "gu-IN", kn: "kn-IN", ml: "ml-IN", mr: "mr-IN", or: "or-IN", pa: "pa-IN", ta: "ta-IN", te: "te-IN", ur: "ur-PK",
};
const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss, ASC_KEY_PATH: keyPath } = process.env;
function token() {
  const b64 = o => Buffer.from(typeof o === "string" ? o : JSON.stringify(o)).toString("base64url");
  const now = Math.floor(Date.now() / 1000);
  const h = b64({ alg: "ES256", kid, typ: "JWT" }), b = b64({ iss, iat: now, exp: now + 1100, aud: "appstoreconnect-v1" });
  const sig = createSign("SHA256").update(`${h}.${b}`).sign({ key: readFileSync(keyPath, "utf8"), dsaEncoding: "ieee-p1363" }).toString("base64url");
  return `${h}.${b}.${sig}`;
}
let tok = token(), tokAt = Date.now();
async function api(method, p, body) {
  if (Date.now() - tokAt > 15 * 60e3) { tok = token(); tokAt = Date.now(); }
  const r = await fetch(`https://api.appstoreconnect.apple.com${p}`, { method, headers: { Authorization: `Bearer ${tok}`, "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
  const t = await r.text(); const j = t ? JSON.parse(t) : {};
  if (!r.ok) throw new Error(`${method} ${p} -> ${r.status}: ${(j.errors || []).map(x => `${x.title}: ${x.detail}`).join(" / ")}`);
  return j;
}
const sleep = ms => new Promise(r => setTimeout(r, ms));
const EDITABLE = ["PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"];

const app = (await api("GET", `/v1/apps?filter[bundleId]=${BUNDLE}`)).data[0];
console.log("app", app.id, app.attributes.name);
async function listVersions() {
  const v = await api("GET", `/v1/apps/${app.id}/appStoreVersions?filter[platform]=IOS&limit=10&include=build`);
  const byId = Object.fromEntries((v.included || []).map(b => [b.id, b]));
  return v.data.map(x => ({ ...x, buildNo: byId[x.relationships?.build?.data?.id]?.attributes.version }));
}
async function listBuilds() {
  const b = await api("GET", `/v1/builds?filter[app]=${app.id}&limit=20&sort=-uploadedDate&include=preReleaseVersion`);
  const pre = Object.fromEntries((b.included || []).map(p => [p.id, p.attributes.version]));
  return b.data.map(x => ({ ...x, short: pre[x.relationships.preReleaseVersion.data.id] }));
}
let versions = await listVersions();
for (const v of versions) console.log(`version ${v.attributes.versionString} state=${v.attributes.appStoreState} build=${v.buildNo ?? "-"}`);
for (const b of (await listBuilds()).slice(0, 5)) console.log(`build ${b.short} (${b.attributes.version}) ${b.attributes.processingState}`);
if (!req.version) process.exit(0);

// 1. version
let v = versions.find(x => x.attributes.versionString === req.version);
// "replace": true — that version is already waiting for / in review: pull it back first, then go on with the new build
if (req.replace && v && ["WAITING_FOR_REVIEW", "IN_REVIEW"].includes(v.attributes.appStoreState)) {
  const open = (await api("GET", `/v1/reviewSubmissions?filter[app]=${app.id}&filter[platform]=IOS&limit=10`)).data
    .filter(s => ["WAITING_FOR_REVIEW", "IN_REVIEW", "UNRESOLVED_ISSUES"].includes(s.attributes.state));
  for (const s of open) {
    await api("PATCH", `/v1/reviewSubmissions/${s.id}`, { data: { type: "reviewSubmissions", id: s.id, attributes: { canceled: true } } });
    console.log("review canceled", s.id);
  }
  for (let i = 0; i < 30; i++) {
    v = (await listVersions()).find(x => x.attributes.versionString === req.version);
    if (EDITABLE.includes(v.attributes.appStoreState)) break;
    console.log(`waiting for ${req.version} to come back: ${v.attributes.appStoreState}`);
    await sleep(20e3);
  }
}
if (v && !EDITABLE.includes(v.attributes.appStoreState)) { console.log(`${req.version} is ${v.attributes.appStoreState}: nothing to do`); process.exit(0); }
if (!v) {
  v = versions.find(x => EDITABLE.includes(x.attributes.appStoreState));
  const live = versions.find(x => x.attributes.appStoreState === "READY_FOR_SALE");
  if (v) {
    await api("PATCH", `/v1/appStoreVersions/${v.id}`, { data: { type: "appStoreVersions", id: v.id, attributes: { versionString: req.version } } });
  } else {
    v = (await api("POST", "/v1/appStoreVersions", { data: { type: "appStoreVersions",
      attributes: { platform: "IOS", versionString: req.version, releaseType: live?.attributes.releaseType || "AFTER_APPROVAL" },
      relationships: { app: { data: { type: "apps", id: app.id } } } } })).data;
  }
  console.log("version ready", req.version, v.id);
}

// "release": "AFTER_APPROVAL" (or "MANUAL") sets how the approved version goes live
if (req.release) {
  await api("PATCH", `/v1/appStoreVersions/${v.id}`, { data: { type: "appStoreVersions", id: v.id, attributes: { releaseType: req.release } } });
  console.log("release type", req.release);
} else console.log("release type", v.attributes.releaseType);

// 2. what's new
const wnPath = `store/whats_new/${req.version}.json`;
if (!existsSync(wnPath)) throw new Error(`${wnPath} missing`);
const WN = JSON.parse(readFileSync(wnPath, "utf8"));
const toOurs = Object.fromEntries(Object.entries(LOCALES).map(([o, a]) => [a, o]));
const locs = (await api("GET", `/v1/appStoreVersions/${v.id}/appStoreVersionLocalizations?limit=200`)).data;
let wnCount = 0;
for (const loc of locs) {
  const text = WN[toOurs[loc.attributes.locale]];
  if (!text) { console.log("  no what's new for", loc.attributes.locale); continue; }
  await api("PATCH", `/v1/appStoreVersionLocalizations/${loc.id}`, { data: { type: "appStoreVersionLocalizations", id: loc.id, attributes: { whatsNew: text } } });
  wnCount++;
}
console.log(`what's new set for ${wnCount}/${locs.length} locales`);

// 3. build
const want = String(req.build);
let build;
for (let i = 0; i < 60; i++) {
  build = (await listBuilds()).find(b => b.short === req.version && b.attributes.version === want);
  if (build?.attributes.processingState === "VALID") break;
  if (build && ["FAILED", "INVALID"].includes(build.attributes.processingState)) throw new Error(`build ${want} is ${build.attributes.processingState}`);
  console.log(`waiting for build ${req.version} (${want}): ${build?.attributes.processingState || "not uploaded yet"}`);
  await sleep(60e3);
}
if (build?.attributes.processingState !== "VALID") throw new Error(`build ${want} not ready after 60 min`);
await api("PATCH", `/v1/appStoreVersions/${v.id}/relationships/build`, { data: { type: "builds", id: build.id } });
console.log("build attached", want);
if (!req.submit) { console.log("submit=false: stopping before review"); process.exit(0); }

// 4. submit
const subs = (await api("GET", `/v1/reviewSubmissions?filter[app]=${app.id}&filter[platform]=IOS&limit=10`)).data;
let sub = subs.find(s => s.attributes.state === "READY_FOR_REVIEW");
if (!sub) sub = (await api("POST", "/v1/reviewSubmissions", { data: { type: "reviewSubmissions", attributes: { platform: "IOS" }, relationships: { app: { data: { type: "apps", id: app.id } } } } })).data;
try {
  await api("POST", "/v1/reviewSubmissionItems", { data: { type: "reviewSubmissionItems", relationships: {
    reviewSubmission: { data: { type: "reviewSubmissions", id: sub.id } }, appStoreVersion: { data: { type: "appStoreVersions", id: v.id } } } } });
} catch (e) { console.log("item (may already be added):", e.message); }
await api("PATCH", `/v1/reviewSubmissions/${sub.id}`, { data: { type: "reviewSubmissions", id: sub.id, attributes: { submitted: true } } });
console.log("SUBMITTED for review:", req.version, "build", want);
