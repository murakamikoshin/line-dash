// Fills in App Store Connect for なぞってラン through the App Store Connect API (run in GitHub Actions; the key comes from secrets).
// What it does (each step can be skipped with --skip=name):
//   version  : version string 1.0.0, copyright
//   info     : app name / subtitle / privacy URL per locale, categories (Games > Action, Casual)
//   text     : description / keywords / promotional text / support URL per locale
//   shots    : screenshots per locale (iPhone 6.9" 1290x2796 -> APP_IPHONE_67, iPad 13" 2048x2732 -> APP_IPAD_PRO_3GEN_129)
//   iap      : the three non-consumables (name, description, price, availability)
//   review   : App Review contact copied from another app of the same account (never printed: the repo is public)
// Usage: ASC_KEY_ID=… ASC_ISSUER_ID=… ASC_KEY_PATH=… node tools/asc/setup.mjs [--only=text,shots] [--locales=ja,en]
// Never log personal data (contact names, phone, email): GitHub Actions logs of this public repo are public.
import { createSign, createHash } from "node:crypto";
import { readFileSync, existsSync, statSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, "../..");
const BUNDLE = "com.koshin.nazotterun";
const VERSION = "1.0.3";
const SITE = "https://koshinstudio.com/nazotterun";
const args = Object.fromEntries(process.argv.slice(2).map(a => a.replace(/^--/, "").split("=")));
const ONLY = args.only ? new Set(args.only.split(",")) : null;
const step = n => !ONLY || ONLY.has(n);

// our language files -> App Store Connect locales
const LOCALES = {
  ja: "ja", en: "en-US", "en-GB": "en-GB", "en-AU": "en-AU", de: "de-DE", fr: "fr-FR", "fr-CA": "fr-CA", it: "it",
  es: "es-ES", "es-419": "es-MX", "pt-BR": "pt-BR", "pt-PT": "pt-PT", nl: "nl-NL", ru: "ru", uk: "uk", pl: "pl", cs: "cs",
  sk: "sk", sl: "sl-SI", hr: "hr", hu: "hu", ro: "ro", sv: "sv", nb: "no", da: "da", fi: "fi", el: "el", tr: "tr", ca: "ca",
  he: "he", ar: "ar-SA", "zh-Hans": "zh-Hans", "zh-Hant": "zh-Hant", ko: "ko", th: "th", vi: "vi", id: "id", ms: "ms",
  hi: "hi", bn: "bn-BD", gu: "gu-IN", kn: "kn-IN", ml: "ml-IN", mr: "mr-IN", or: "or-IN", pa: "pa-IN", ta: "ta-IN", te: "te-IN", ur: "ur-PK",
};
const ONLY_LOCALES = args.locales ? new Set(args.locales.split(",")) : null;

// ---- API ----
const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss, ASC_KEY_PATH: keyPath } = process.env;
if (!kid || !iss || !keyPath) { console.log("ASC key missing"); process.exit(1); }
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
  const url = p.startsWith("http") ? p : `https://api.appstoreconnect.apple.com${p}`;
  for (let attempt = 0; attempt < 4; attempt++) {
    const r = await fetch(url, { method, headers: { Authorization: `Bearer ${tok}`, "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
    if (r.status === 429 || r.status >= 500) { await new Promise(s => setTimeout(s, 2000 * (attempt + 1))); continue; }
    const text = await r.text();
    const json = text ? JSON.parse(text) : {};
    if (!r.ok) { const e = new Error(`${method} ${p} -> ${r.status}: ${(json.errors || []).map(x => x.detail || x.title).join(" / ")}`); e.status = r.status; throw e; }
    return json;
  }
  throw new Error(`${method} ${p}: retries exhausted`);
}
const get = p => api("GET", p), post = (p, b) => api("POST", p, b), patch = (p, b) => api("PATCH", p, b), del = p => api("DELETE", p);
let failures = 0;
async function attempt(label, fn) { try { return await fn(); } catch (e) { failures++; console.log(`  ! ${label}: ${e.message}`); return null; } }

// ---- data ----
function copy(lang) { return JSON.parse(readFileSync(path.join(root, "store/copy", lang + ".json"), "utf8")); }
const langs = Object.keys(LOCALES).filter(l => existsSync(path.join(root, "store/copy", l + ".json")) && (!ONLY_LOCALES || ONLY_LOCALES.has(l)));

const app = (await get(`/v1/apps?filter[bundleId]=${BUNDLE}`)).data[0];
if (!app) throw new Error("app not found");
console.log("app", app.id, app.attributes.name);
const versions = (await get(`/v1/apps/${app.id}/appStoreVersions?filter[platform]=IOS&limit=10`)).data;
let version = versions.find(v => ["PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"].includes(v.attributes.appStoreState || v.attributes.appVersionState));
if (!version && step("version")) version = (await post("/v1/appStoreVersions", { data: { type: "appStoreVersions",
  attributes: { platform: "IOS", versionString: VERSION, copyright: "2026 Koshin Studio", releaseType: "AFTER_APPROVAL" },
  relationships: { app: { data: { type: "apps", id: app.id } } } } })).data;
if (!version) { console.log("no editable version (run the version step first)"); process.exit(1); }
console.log("version", version.id, version.attributes.versionString, version.attributes.appStoreState);

if (step("version")) {
  console.log("== version");
  await attempt("version string", () => patch(`/v1/appStoreVersions/${version.id}`, { data: { type: "appStoreVersions", id: version.id,
    attributes: { versionString: VERSION, copyright: "2026 Koshin Studio" } } }));
}

if (step("info")) {
  console.log("== app info");
  const infos = (await get(`/v1/apps/${app.id}/appInfos`)).data;
  const info = infos.find(i => ["PREPARE_FOR_SUBMISSION", "WAITING_FOR_REVIEW", "DEVELOPER_REJECTED"].includes(i.attributes.appStoreState || i.attributes.state)) || infos[0];
  await attempt("categories", () => patch(`/v1/appInfos/${info.id}`, { data: { type: "appInfos", id: info.id, relationships: {
    primaryCategory: { data: { type: "appCategories", id: "GAMES" } },
    primarySubcategoryOne: { data: { type: "appCategories", id: "GAMES_ACTION" } },
    primarySubcategoryTwo: { data: { type: "appCategories", id: "GAMES_CASUAL" } } } } }));
  const existing = (await get(`/v1/appInfos/${info.id}/appInfoLocalizations?limit=200`)).data;
  for (const l of langs) {
    const m = copy(l).meta, locale = LOCALES[l];
    const attrs = { name: m.name, subtitle: m.subtitle, privacyPolicyUrl: `${SITE}/privacy/` };
    const ex = existing.find(e => e.attributes.locale === locale);
    await attempt(`info ${locale}`, () => ex
      ? patch(`/v1/appInfoLocalizations/${ex.id}`, { data: { type: "appInfoLocalizations", id: ex.id, attributes: attrs } })
      : post("/v1/appInfoLocalizations", { data: { type: "appInfoLocalizations", attributes: { locale, ...attrs },
          relationships: { appInfo: { data: { type: "appInfos", id: info.id } } } } }));
  }
}

async function versionLocalizations() { return (await get(`/v1/appStoreVersions/${version.id}/appStoreVersionLocalizations?limit=200`)).data; }

if (step("text")) {
  console.log("== description / keywords");
  const existing = await versionLocalizations();
  const WHATS_NEW = JSON.parse(readFileSync(path.join(root, `store/whats_new/${VERSION}.json`), "utf8"));
  for (const l of langs) {
    const m = copy(l).meta, locale = LOCALES[l];
    const attrs = { description: m.description, keywords: m.keywords, promotionalText: m.promo, supportUrl: `${SITE}/contact/`, marketingUrl: "https://koshinstudio.com/", whatsNew: WHATS_NEW[l] };
    const ex = existing.find(e => e.attributes.locale === locale);
    await attempt(`text ${locale}`, () => ex
      ? patch(`/v1/appStoreVersionLocalizations/${ex.id}`, { data: { type: "appStoreVersionLocalizations", id: ex.id, attributes: attrs } })
      : post("/v1/appStoreVersionLocalizations", { data: { type: "appStoreVersionLocalizations", attributes: { locale, ...attrs },
          relationships: { appStoreVersion: { data: { type: "appStoreVersions", id: version.id } } } } }));
  }
}

async function upload(setId, file) {
  const bytes = readFileSync(file);
  const res = await post("/v1/appScreenshots", { data: { type: "appScreenshots", attributes: { fileName: path.basename(file), fileSize: bytes.length },
    relationships: { appScreenshotSet: { data: { type: "appScreenshotSets", id: setId } } } } });
  const shot = res.data;
  for (const op of shot.attributes.uploadOperations) {
    const headers = Object.fromEntries((op.requestHeaders || []).map(h => [h.name, h.value]));
    const r = await fetch(op.url, { method: op.method, headers, body: bytes.subarray(op.offset, op.offset + op.length) });
    if (!r.ok) throw new Error(`upload part ${r.status}`);
  }
  const md5 = createHash("md5").update(bytes).digest("hex");
  await patch(`/v1/appScreenshots/${shot.id}`, { data: { type: "appScreenshots", id: shot.id, attributes: { uploaded: true, sourceFileChecksum: md5 } } });
}

if (step("shots")) {
  console.log("== screenshots");
  const locs = await versionLocalizations();
  const TYPES = [["iphone", "APP_IPHONE_67"], ["ipad", "APP_IPAD_PRO_3GEN_129"]];
  for (const l of langs) {
    const loc = locs.find(e => e.attributes.locale === LOCALES[l]);
    if (!loc) { console.log(`  ! no localization for ${LOCALES[l]} (run text first)`); failures++; continue; }
    const sets = (await get(`/v1/appStoreVersionLocalizations/${loc.id}/appScreenshotSets?limit=50`)).data;
    for (const [dev, type] of TYPES) {
      const files = [1, 2, 3, 4, 5, 6].map(n => path.join(root, "store/out", dev, l, `${n}.png`)).filter(f => existsSync(f));
      if (files.length !== 6) { console.log(`  ! ${l} ${dev}: ${files.length} files`); failures++; continue; }
      await attempt(`shots ${LOCALES[l]} ${dev}`, async () => {
        let set = sets.find(s => s.attributes.screenshotDisplayType === type);
        if (!set) set = (await post("/v1/appScreenshotSets", { data: { type: "appScreenshotSets", attributes: { screenshotDisplayType: type },
          relationships: { appStoreVersionLocalization: { data: { type: "appStoreVersionLocalizations", id: loc.id } } } } })).data;
        for (const old of (await get(`/v1/appScreenshotSets/${set.id}/appScreenshots?limit=20`)).data) await del(`/v1/appScreenshots/${old.id}`);
        for (const f of files) await upload(set.id, f);
      });
    }
    console.log(`  ${LOCALES[l]} done`);
  }
}

if (step("iap")) {
  console.log("== in-app purchases");
  const PRODUCTS = [
    { productId: "com.koshin.nazotterun.removeads", ref: "Remove Ads", yen: "300",
      ja: ["広告を消す", "全画面広告が出なくなり、復活も広告なしで使えます"], en: ["Remove Ads", "No interstitial ads; revive without watching ads"] },
    { productId: "com.koshin.nazotterun.expack", ref: "EX Pack", yen: "300",
      ja: ["EXパック", "EXステージ20（ライバルとのレースを含む）"], en: ["EX Pack", "20 EX stages, including rival races"] },
    { productId: "com.koshin.nazotterun.bundle", ref: "Remove Ads + EX Pack", yen: "500",
      ja: ["広告を消す＋EXパック", "広告を消すとEXパックの、お得なセットです"], en: ["Remove Ads + EX Pack", "Both items together at a lower price"] },
  ];
  const have = (await get(`/v1/apps/${app.id}/inAppPurchasesV2?limit=50`)).data;
  const territories = (await get("/v1/territories?limit=200")).data.map(t => ({ type: "territories", id: t.id }));
  for (const p of PRODUCTS) {
    let iap = have.find(h => h.attributes.productId === p.productId);
    if (iap && iap.attributes.state !== "MISSING_METADATA") { console.log("  already set up", p.productId, iap.attributes.state); continue; }
    if (!iap) iap = await attempt(`create ${p.productId}`, async () => (await post("/v2/inAppPurchases", { data: { type: "inAppPurchases",
      attributes: { name: p.ref, productId: p.productId, inAppPurchaseType: "NON_CONSUMABLE", familySharable: false,
        reviewNote: "Settings > Shop. The EX Pack can also be bought from the title screen's EX Stages button." },
      relationships: { app: { data: { type: "apps", id: app.id } } } } })).data);
    if (!iap) continue;
    console.log("  iap", p.productId, iap.id);
    const locs = (await get(`/v2/inAppPurchases/${iap.id}/inAppPurchaseLocalizations?limit=50`)).data;
    for (const [locale, [name, description]] of [["ja", p.ja], ["en-US", p.en]]) {
      const ex = locs.find(x => x.attributes.locale === locale);
      await attempt(`iap loc ${locale}`, () => ex
        ? patch(`/v1/inAppPurchaseLocalizations/${ex.id}`, { data: { type: "inAppPurchaseLocalizations", id: ex.id, attributes: { name, description } } })
        : post("/v1/inAppPurchaseLocalizations", { data: { type: "inAppPurchaseLocalizations", attributes: { locale, name, description },
            relationships: { inAppPurchaseV2: { data: { type: "inAppPurchases", id: iap.id } } } } }));
    }
    await attempt(`price ${p.productId}`, async () => {
      let next = `/v2/inAppPurchases/${iap.id}/pricePoints?filter[territory]=JPN&limit=200`, point = null;
      while (next && !point) { const r = await get(next); point = r.data.find(x => x.attributes.customerPrice === p.yen); next = r.links?.next; }
      if (!point) throw new Error("price point not found");
      await post("/v1/inAppPurchasePriceSchedules", { data: { type: "inAppPurchasePriceSchedules", relationships: {
        inAppPurchase: { data: { type: "inAppPurchases", id: iap.id } },
        baseTerritory: { data: { type: "territories", id: "JPN" } },
        manualPrices: { data: [{ type: "inAppPurchasePrices", id: "${p0}" }] } } },
        included: [{ type: "inAppPurchasePrices", id: "${p0}", attributes: { startDate: null },
          relationships: { inAppPurchasePricePoint: { data: { type: "inAppPurchasePricePoints", id: point.id } } } }] });
    });
    await attempt(`availability ${p.productId}`, () => post("/v1/inAppPurchaseAvailabilities", { data: { type: "inAppPurchaseAvailabilities",
      attributes: { availableInNewTerritories: true }, relationships: { inAppPurchase: { data: { type: "inAppPurchases", id: iap.id } },
        availableTerritories: { data: territories } } } }));
    const file = path.join(root, "store/iap", p.productId.split(".").pop() + ".png");
    if (existsSync(file)) await attempt(`review screenshot ${p.productId}`, async () => {
      const bytes = readFileSync(file);
      const shot = (await post("/v1/inAppPurchaseAppStoreReviewScreenshots", { data: { type: "inAppPurchaseAppStoreReviewScreenshots",
        attributes: { fileName: path.basename(file), fileSize: bytes.length }, relationships: { inAppPurchaseV2: { data: { type: "inAppPurchases", id: iap.id } } } } })).data;
      for (const op of shot.attributes.uploadOperations) {
        const r = await fetch(op.url, { method: op.method, headers: Object.fromEntries((op.requestHeaders || []).map(h => [h.name, h.value])), body: bytes.subarray(op.offset, op.offset + op.length) });
        if (!r.ok) throw new Error(`upload part ${r.status}`);
      }
      await patch(`/v1/inAppPurchaseAppStoreReviewScreenshots/${shot.id}`, { data: { type: "inAppPurchaseAppStoreReviewScreenshots", id: shot.id,
        attributes: { uploaded: true, sourceFileChecksum: createHash("md5").update(bytes).digest("hex") } } });
    });
  }
}

if (step("review")) {
  console.log("== app review contact");
  await attempt("review detail", async () => {
    const src = (await get("/v1/apps?filter[bundleId]=com.koshin.danmakumaker")).data[0];
    const srcVersions = (await get(`/v1/apps/${src.id}/appStoreVersions?filter[platform]=IOS&limit=5`)).data;
    let contact = null;
    for (const v of srcVersions) {
      const d = await get(`/v1/appStoreVersions/${v.id}/appStoreReviewDetail`).catch(() => null);
      if (d?.data?.attributes?.contactEmail) { contact = d.data.attributes; break; }
    }
    if (!contact) throw new Error("no contact to copy");
    const attrs = { contactFirstName: contact.contactFirstName, contactLastName: contact.contactLastName, contactPhone: contact.contactPhone,
      contactEmail: contact.contactEmail, demoAccountRequired: false,
      notes: readFileSync(path.join(root, "store/app_review_notes_en.txt"), "utf8") };
    const cur = await get(`/v1/appStoreVersions/${version.id}/appStoreReviewDetail`).catch(() => null);
    if (cur?.data?.id) await patch(`/v1/appStoreReviewDetails/${cur.data.id}`, { data: { type: "appStoreReviewDetails", id: cur.data.id, attributes: attrs } });
    else await post("/v1/appStoreReviewDetails", { data: { type: "appStoreReviewDetails", attributes: attrs,
      relationships: { appStoreVersion: { data: { type: "appStoreVersions", id: version.id } } } } });
    console.log("  contact copied (not printed)");
  });
}

console.log(failures ? `finished with ${failures} problem(s)` : "finished OK");
process.exit(failures ? 1 : 0);
