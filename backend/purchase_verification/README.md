# Patram purchase verification service

This service is Patram's trusted Google Play subscription boundary. It verifies
`patram_premium_monthly` with `purchases.subscriptionsv2.get`, maps the current
subscription lifecycle, and returns a short-lived Ed25519-signed entitlement
bound to the SHA-256 hash of the submitted purchase token.

Production configuration:

- Run on Node.js 22 or newer behind HTTPS.
- Configure Google Application Default Credentials for a service account that
  has only the required Google Play Console subscription-verification access.
- Set `PATRAM_ENTITLEMENT_SIGNING_KEY_PEM` from a secret manager. Never place
  the private key in source control or Flutter build configuration.
- Optionally set `PATRAM_RECEIPT_TTL_SECONDS` from 300 to 259200 seconds. The
  default is 86400 seconds, allowing one day of verified offline access.
- Configure rate limiting, request metrics without purchase tokens, alerting,
  and regional retention at the hosting layer.
- Deploy the app with `PATRAM_PURCHASE_VERIFICATION_URL` set to the HTTPS base
  URL and `PATRAM_ENTITLEMENT_PUBLIC_KEY` set to the raw 32-byte Ed25519 public
  key encoded as standard Base64.

The service never receives document content, OCR text, images, backup archives,
account passwords, or payment-card data. It must not log purchase tokens.
