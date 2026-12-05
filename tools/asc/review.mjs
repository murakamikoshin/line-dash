// App Store の審査まわり: 状態を見る(--mode=status) / 1.0.1 にビルドを付けて審査に出す(--mode=submit --build=9)
import { createSign } from "node:crypto";
import { readFileSync } from "node:fs";
const BUNDLE = "com.koshin.nazotterun", VERSION = "1.0.1";
const args = Object.fromEntries(process.argv.slice(2).map(a => a.replace(/^--/, "").split("=")));
const MODE = args.mode || "status";
const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss, ASC_KEY_PATH: keyPath } = process.env;
function token() {
  const b64 = o => Buffer.from(typeof o === "string" ? o : JSON.stringify(o)).toString("base64url");
  const now = Math.floor(Date.now() / 1000);
  const h = b64({ alg: "ES256", kid, typ: "JWT" }), b = b64({ iss, iat: now, exp: now + 1100, aud: "appstoreconnect-v1" });
  const sig = createSign("SHA256").update(`${h}.${b}`).sign({ key: readFileSync(keyPath, "utf8"), dsaEncoding: "ieee-p1363" }).toString("base64url");
  return `${h}.${b}.${sig}`;
}
const tok = token();
async function api(method, p, body) {
  const r = await fetch(`https://api.appstoreconnect.apple.com${p}`, { method, headers: { Authorization: `Bearer ${tok}`, "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
  const t = await r.text(); const j = t ? JSON.parse(t) : {};
  if (!r.ok) throw new Error(`${method} ${p} -> ${r.status}: ${(j.errors || []).map(x => `${x.title}: ${x.detail}`).join(" / ")}`);
  return j;
}
const app = (await api("GET", `/v1/apps?filter[bundleId]=${BUNDLE}`)).data[0];
console.log("app", app.id, app.attributes.name);
const versions = (await api("GET", `/v1/apps/${app.id}/appStoreVersions?filter[platform]=IOS&limit=10&include=build`));
const buildsById = Object.fromEntries((versions.included || []).map(b => [b.id, b]));
for (const v of versions.data) {
  const bid = v.relationships?.build?.data?.id;
  console.log(`version ${v.attributes.versionString} state=${v.attributes.appStoreState} build=${bid ? buildsById[bid]?.attributes.version : "-"}`);
}
const builds = (await api("GET", `/v1/builds?filter[app]=${app.id}&limit=20&sort=-uploadedDate&include=preReleaseVersion`));
const pre = Object.fromEntries((builds.included || []).map(p => [p.id, p.attributes.version]));
for (const b of builds.data) console.log(`build ${pre[b.relationships.preReleaseVersion.data.id]} (${b.attributes.version}) state=${b.attributes.processingState} expired=${b.attributes.expired} uploaded=${b.attributes.uploadedDate}`);
const subs = await api("GET", `/v1/reviewSubmissions?filter[app]=${app.id}&limit=5`);
for (const s of subs.data) console.log(`reviewSubmission ${s.id} state=${s.attributes.state} submitted=${s.attributes.submittedDate}`);

if (MODE === "submit") {
  const want = String(args.build || "9");
  const v = versions.data.find(x => x.attributes.versionString === VERSION);
  if (!v) throw new Error(`version ${VERSION} not found`);
  if (!["PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"].includes(v.attributes.appStoreState)) throw new Error(`${VERSION} is ${v.attributes.appStoreState}: not submitting`);
  const b = builds.data.find(x => x.attributes.version === want && pre[x.relationships.preReleaseVersion.data.id] === VERSION);
  if (!b || b.attributes.processingState !== "VALID") throw new Error(`build ${VERSION} (${want}) not usable`);
  await api("PATCH", `/v1/appStoreVersions/${v.id}/relationships/build`, { data: { type: "builds", id: b.id } });
  console.log("attached build", want);
  let sub = subs.data.find(s => s.attributes.state === "READY_FOR_REVIEW");
  if (!sub) sub = (await api("POST", `/v1/reviewSubmissions`, { data: { type: "reviewSubmissions", attributes: { platform: "IOS" }, relationships: { app: { data: { type: "apps", id: app.id } } } } })).data;
  await api("POST", `/v1/reviewSubmissionItems`, { data: { type: "reviewSubmissionItems", relationships: { reviewSubmission: { data: { type: "reviewSubmissions", id: sub.id } }, appStoreVersion: { data: { type: "appStoreVersions", id: v.id } } } } }).catch(e => console.log("item:", e.message));
  await api("PATCH", `/v1/reviewSubmissions/${sub.id}`, { data: { type: "reviewSubmissions", id: sub.id, attributes: { submitted: true } } });
  console.log("SUBMITTED for review:", VERSION, "build", want);
}
