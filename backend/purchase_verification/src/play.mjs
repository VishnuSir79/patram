import { GoogleAuth } from "google-auth-library";
import {
  PACKAGE_NAME,
  PRODUCT_ID,
  VerificationError,
  buildReceiptPayload,
  signReceipt,
} from "./entitlement.mjs";

const ANDROID_PUBLISHER_SCOPE =
  "https://www.googleapis.com/auth/androidpublisher";

export function createPlayVerifier({
  auth = new GoogleAuth({ scopes: [ANDROID_PUBLISHER_SCOPE] }),
  signingKeyPem = process.env.PATRAM_ENTITLEMENT_SIGNING_KEY_PEM,
  receiptTtlSeconds = Number.parseInt(
    process.env.PATRAM_RECEIPT_TTL_SECONDS ?? "86400",
    10,
  ),
} = {}) {
  return async function verifyPurchase(request) {
    validateRequest(request);
    let response;
    try {
      const client = await auth.getClient();
      const url =
        "https://androidpublisher.googleapis.com/androidpublisher/v3" +
        `/applications/${encodeURIComponent(PACKAGE_NAME)}` +
        `/purchases/subscriptionsv2/tokens/${encodeURIComponent(request.purchaseToken)}`;
      response = await client.request({ url, method: "GET" });
    } catch (error) {
      const status = error?.response?.status;
      if (status === 400 || status === 404) {
        throw new VerificationError(403, "purchase_not_owned");
      }
      throw new VerificationError(503, "play_verification_unavailable");
    }
    const payload = buildReceiptPayload({
      subscription: response.data,
      purchaseToken: request.purchaseToken,
      receiptTtlSeconds,
    });
    return { receipt: signReceipt(payload, signingKeyPem) };
  };
}

function validateRequest(request) {
  if (
    request === null ||
    typeof request !== "object" ||
    request.packageName !== PACKAGE_NAME ||
    request.productId !== PRODUCT_ID ||
    typeof request.purchaseToken !== "string" ||
    request.purchaseToken.length < 8 ||
    request.purchaseToken.length > 4096
  ) {
    throw new VerificationError(400, "purchase_request_invalid");
  }
}
