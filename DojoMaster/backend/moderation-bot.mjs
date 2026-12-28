import { GoogleAuth } from "google-auth-library";
import nodemailer from "nodemailer";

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
const smtpHost = process.env.SMTP_HOST;
const smtpUser = process.env.SMTP_USER;
const smtpPass = process.env.SMTP_PASS;
const smtpPort = Number(process.env.SMTP_PORT || 587);
const ownerEmail = process.env.OWNER_REVIEW_EMAIL || "luqmaan1007@hotmail.com";
const mailer = smtpHost && smtpUser && smtpPass
  ? nodemailer.createTransport({ host: smtpHost, port: smtpPort, secure: smtpPort === 465, auth: { user: smtpUser, pass: smtpPass } })
  : null;

function field(value) {
  if (typeof value === "string") return { stringValue: value };
  if (typeof value === "boolean") return { booleanValue: value };
  if (typeof value === "number") return { integerValue: String(value) };
  return { nullValue: null };
}
function readString(fields, key) { return fields?.[key]?.stringValue || ""; }
function classify(text) {
  const value = text.toLowerCase();
  const urgent = /\\b(threat|kill|hurt|violence|harass|hate|slur|doxx|stalk)\\b/;
  const spam = /\\b(spam|scam|crypto giveaway|free money|impersonat|phishing)\\b/;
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
let waitingForEmail = 0;
for (const row of rows) {
  const doc = row.document;
  if (!doc?.name) continue;
  const f = doc.fields || {};
  const targetName = readString(f, "targetName");
  const targetId = readString(f, "targetId");
  const reporterId = readString(f, "reporterId");
  const reason = readString(f, "reason");
  const result = classify(`${reason} ${targetName}`);
  if (!mailer) {
    waitingForEmail++;
    console.warn("SMTP_HOST, SMTP_USER and SMTP_PASS are required; leaving this report pending for human review.");
    continue;
  }
  await mailer.sendMail({
    from: process.env.SMTP_FROM || smtpUser,
    to: ownerEmail,
    subject: `Learny report requires human review: ${result.priority}`,
    text: [
      "A Learny user report requires human review.",
      `Priority: ${result.priority}`,
      `Category: ${reason}`,
      `Reported profile: ${targetName}`,
      `Target user ID: ${targetId}`,
      `Reporter user ID: ${reporterId}`,
      `Report document: ${doc.name}`,
      "The automated bots only triage reports. No account action has been taken."
    ].join("\\n")
  });
  const patch = {
    fields: {
      status: field("triaged"),
      triageBot: field(result.bot),
      botPriority: field(result.priority),
      botDecision: field(result.decision),
      humanReviewEmail: field(ownerEmail),
      humanReviewEmailSent: field(true),
      botReviewedAt: { timestampValue: new Date().toISOString() }
    }
  };
  const url = new URL(doc.name, "https://firestore.googleapis.com/");
  for (const name of ["status", "triageBot", "botPriority", "botDecision", "humanReviewEmail", "humanReviewEmailSent", "botReviewedAt"]) {
    url.searchParams.append("updateMask.fieldPaths", name);
  }
  const update = await fetch(url, { method: "PATCH", headers, body: JSON.stringify(patch) });
  if (!update.ok) throw new Error(`Failed to triage report: ${update.status} ${await update.text()}`);
  processed++;
}
console.log(`Moderator bots emailed the owner about and triaged ${processed} report(s); ${waitingForEmail} report(s) remain pending until SMTP is configured.`);
