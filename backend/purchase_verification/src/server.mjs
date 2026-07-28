import { createServer } from "node:http";
import { VerificationError } from "./entitlement.mjs";
import { createPlayVerifier } from "./play.mjs";

const port = Number.parseInt(process.env.PORT ?? "8080", 10);
const verifyPurchase = createPlayVerifier();

createServer(async (request, response) => {
  response.setHeader("Cache-Control", "no-store");
  response.setHeader("Content-Type", "application/json; charset=utf-8");
  if (request.method === "GET" && request.url === "/health") {
    response.writeHead(200);
    response.end('{"status":"ok"}');
    return;
  }
  if (
    request.method !== "POST" ||
    request.url !== "/v1/google-play/subscriptions/verify"
  ) {
    response.writeHead(404);
    response.end('{"code":"not_found"}');
    return;
  }
  try {
    const body = await readJson(request);
    const result = await verifyPurchase(body);
    response.writeHead(200);
    response.end(JSON.stringify(result));
  } catch (error) {
    const status =
      error instanceof VerificationError ? error.statusCode : 500;
    const code =
      error instanceof VerificationError
        ? error.code
        : "verification_internal_error";
    response.writeHead(status);
    response.end(JSON.stringify({ code }));
  }
}).listen(port);

async function readJson(request) {
  const chunks = [];
  let length = 0;
  for await (const chunk of request) {
    length += chunk.length;
    if (length > 16384) {
      throw new VerificationError(413, "request_too_large");
    }
    chunks.push(chunk);
  }
  try {
    return JSON.parse(Buffer.concat(chunks).toString("utf8"));
  } catch {
    throw new VerificationError(400, "request_json_invalid");
  }
}
