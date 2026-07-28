import { createHash, sign } from "node:crypto";

export const PACKAGE_NAME = "in.patram.app";
export const PRODUCT_ID = "patram_premium_monthly";

const ENTITLED_STATES = new Set([
  "SUBSCRIPTION_STATE_ACTIVE",
  "SUBSCRIPTION_STATE_IN_GRACE_PERIOD",
  "SUBSCRIPTION_STATE_CANCELED",
]);

export function mapSubscriptionState(state) {
  switch (state) {
    case "SUBSCRIPTION_STATE_ACTIVE":
      return "active";
    case "SUBSCRIPTION_STATE_IN_GRACE_PERIOD":
      return "inGracePeriod";
    case "SUBSCRIPTION_STATE_CANCELED":
      return "cancelled";
    case "SUBSCRIPTION_STATE_PENDING":
      return "pending";
    case "SUBSCRIPTION_STATE_PAUSED":
      return "paused";
    case "SUBSCRIPTION_STATE_ON_HOLD":
      return "onHold";
    case "SUBSCRIPTION_STATE_EXPIRED":
      return "expired";
    default:
      return "unknown";
  }
}

export function buildReceiptPayload({
  subscription,
  purchaseToken,
  now = new Date(),
  receiptTtlSeconds = 86400,
}) {
  const matchingItems = Array.isArray(subscription.lineItems)
    ? subscription.lineItems.filter((item) => item.productId === PRODUCT_ID)
    : [];
  if (matchingItems.length === 0) {
    throw new VerificationError(403, "purchase_product_mismatch");
  }
  const expiryTimes = matchingItems
    .map((item) => Date.parse(item.expiryTime))
    .filter(Number.isFinite);
  if (expiryTimes.length === 0) {
    throw new VerificationError(502, "play_expiry_missing");
  }
  const entitlementExpiresAt = new Date(Math.max(...expiryTimes));
  const state = mapSubscriptionState(subscription.subscriptionState);
  const entitled =
    ENTITLED_STATES.has(subscription.subscriptionState) &&
    entitlementExpiresAt > now;
  const effectiveState =
    state === "unknown" && !entitled ? "revoked" : state;
  const ttl = Math.min(Math.max(receiptTtlSeconds, 300), 259200);
  return {
    version: 1,
    packageName: PACKAGE_NAME,
    productId: PRODUCT_ID,
    purchaseTokenHash: createHash("sha256")
      .update(purchaseToken, "utf8")
      .digest("hex"),
    state: effectiveState,
    issuedAt: now.toISOString(),
    entitlementExpiresAt: entitlementExpiresAt.toISOString(),
    receiptValidUntil: new Date(now.getTime() + ttl * 1000).toISOString(),
  };
}

export function signReceipt(payload, privateKeyPem) {
  if (typeof privateKeyPem !== "string" || privateKeyPem.trim().length === 0) {
    throw new VerificationError(500, "signing_key_unconfigured");
  }
  const payloadBytes = Buffer.from(JSON.stringify(payload), "utf8");
  const signature = sign(null, payloadBytes, privateKeyPem);
  return `${payloadBytes.toString("base64url")}.${signature.toString("base64url")}`;
}

export class VerificationError extends Error {
  constructor(statusCode, code) {
    super(code);
    this.statusCode = statusCode;
    this.code = code;
  }
}
