import assert from "node:assert/strict";
import { generateKeyPairSync, verify } from "node:crypto";
import test from "node:test";
import {
  PACKAGE_NAME,
  PRODUCT_ID,
  buildReceiptPayload,
  mapSubscriptionState,
  signReceipt,
} from "../src/entitlement.mjs";

test("maps access-bearing and restricted lifecycle states", () => {
  assert.equal(mapSubscriptionState("SUBSCRIPTION_STATE_ACTIVE"), "active");
  assert.equal(
    mapSubscriptionState("SUBSCRIPTION_STATE_IN_GRACE_PERIOD"),
    "inGracePeriod",
  );
  assert.equal(mapSubscriptionState("SUBSCRIPTION_STATE_ON_HOLD"), "onHold");
  assert.equal(mapSubscriptionState("SUBSCRIPTION_STATE_EXPIRED"), "expired");
});

test("builds a purchase-token-bound receipt without exposing the token", () => {
  const now = new Date("2026-07-27T10:00:00.000Z");
  const payload = buildReceiptPayload({
    subscription: {
      subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
      lineItems: [
        {
          productId: PRODUCT_ID,
          expiryTime: "2026-08-27T10:00:00.000Z",
        },
      ],
    },
    purchaseToken: "private-purchase-token",
    now,
    receiptTtlSeconds: 3600,
  });
  assert.equal(payload.packageName, PACKAGE_NAME);
  assert.equal(payload.state, "active");
  assert.equal(payload.receiptValidUntil, "2026-07-27T11:00:00.000Z");
  assert.equal(JSON.stringify(payload).includes("private-purchase-token"), false);
});

test("signs receipts with an Ed25519 production boundary", () => {
  const { privateKey, publicKey } = generateKeyPairSync("ed25519");
  const signed = signReceipt(
    {
      version: 1,
      packageName: PACKAGE_NAME,
      productId: PRODUCT_ID,
    },
    privateKey.export({ type: "pkcs8", format: "pem" }),
  );
  const [payload, signature] = signed.split(".");
  assert.equal(
    verify(
      null,
      Buffer.from(payload, "base64url"),
      publicKey,
      Buffer.from(signature, "base64url"),
    ),
    true,
  );
});
