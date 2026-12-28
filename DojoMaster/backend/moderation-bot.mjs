import { GoogleAuth } from "google-auth-library";

const projectId = process.env.FIREBASE_PROJECT_ID || "studio-1878630589-818dd";
const rawCredentials = process.env.FIREBASE_SERVICE_ACCOUNT;
if (!rawCredentials) throw new Error("FIREBASE_SERVICE_ACCOUNT is required");
const credentials = JSON.parse(rawCredentials);
const auth = new GoogleAuth({ credentials, scopes: ["https://www.googleapis.com/auth/datastore"] });
const client = await auth.getClient();
const tokenResult = await client.getAccessToken();
const token = typeof tokenResult === "string" ? tokenResult : tokenResult.token;
if (!token) throw new Error("Could not obtain Google access token");
const base = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents`;
const headers = { Authorization: `Bearer ${token}`, "Content-Type": "application/json" };

function field(value) {
  if (typeof value === "string") return { stringValue: value };
  if (typeof value === "boolean") return { booleanValue: value };
  if (typeof value === "number") return { integerValue: String(value) };
  return { nullValue: null };
}
function readString(fields, key) { return fields?.[key]?.stringValue || ""; }
function classify(text) {
  const value = text.toLowerCase();
  const urgent = /\b(threat|kill|hurt|violence|harass|hate|slur|doxx|stalk)\b/;
  const spam = /\b(spam|scam|crypto giveaway|free money|impersonat|phishing)\b/;
  if (urgent.test(value)) return { bot: "SafetyBot", priority: "high", decision: "urgent_human_review" };
  if (spam.test(value)) return { bot: "SpamBot", priority: "medium", decision: "human_review" };
  return { bot: "SafetyBot+SpamBot", priority: "normal", decision: "human_review" };
}
const query = {
  structuredQuery: {
    from: [{ collectionId: "moderationQueue" }],
    where: { fieldFilter: { field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "pending" } } },
    orderBy: [{ field: { fieldPath: "createdAt" }, direction: "ASCENDING" }],
    limit: 50
  }
};
const response = await fetch(`${base}:runQuery`, { method: "POST", headers, body: JSON.stringify(query) });
if (!response.ok) throw new Error(`Firestore query failed: ${response.status} ${await response.text()}`);
const rows = await response.json();
let processed = 0;
for (const row of rows) {
  const doc = row.document;
  if (!doc?.name) continue;
  const f = doc.fields || {};
  const targetName = readString(f, "targetName");
  const reason = readString(f, "reason");
  const result = classify(`${reason} ${targetName}`);
  const patch = {
    fields: {
      status: field("triaged"),
      triageBot: field(result.bot),
      botPriority: field(result.priority),
      botDecision: field(result.decision),
      botReviewedAt: { timestampValue: new Date().toISOString() }
    }
  };
  const url = new URL(doc.name, "https://firestore.googleapis.com/");
  url.searchParams.set("updateMask.fieldPaths", "status");
  url.searchParams.append("updateMask.fieldPaths", "triageBot");
  url.searchParams.append("updateMask.fieldPaths", "botPriority");
  url.searchParams.append("updateMask.fieldPaths", "botDecision");
  url.searchParams.append("updateMask.fieldPaths", "botReviewedAt");
  const update = await fetch(url, { method: "PATCH", headers, body: JSON.stringify(patch) });
  if (!update.ok) throw new Error(`Failed to triage report: ${update.status} ${await update.text()}`);
  processed++;
}
console.log(`Moderator bots triaged ${processed} report(s).`);
