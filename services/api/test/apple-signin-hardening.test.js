const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const test = require("node:test");
const { startApi } = require("./helpers/api-server");
const { appleServerConfig } = require("../src/lib/apple-token");
const { appleOAuthConfig } = require("../src/lib/apple-oauth");
const { verifyAppleIdentityToken } = require("../src/lib/auth");

const APPLE_AUD = "com.gurusharan.likeminded";
const APPLE_ISS = "https://appleid.apple.com";
const originalEnv = { ...process.env };
const originalFetch = global.fetch;

test.afterEach(() => {
  process.env = { ...originalEnv };
  global.fetch = originalFetch;
});

function rsaFixture() {
  const { publicKey, privateKey } = crypto.generateKeyPairSync("rsa", { modulusLength: 2048 });
  const kid = `hardening-${crypto.randomBytes(6).toString("hex")}`;
  const jwk = publicKey.export({ format: "jwk" });
  jwk.kid = kid;
  jwk.use = "sig";
  jwk.alg = "RS256";
  return { privateKey, jwk, kid };
}

function signJwt(privateKey, payload, header) {
  const encodedHeader = Buffer.from(JSON.stringify(header)).toString("base64url");
  const encodedPayload = Buffer.from(JSON.stringify(payload)).toString("base64url");
  const signature = crypto.sign("RSA-SHA256", Buffer.from(`${encodedHeader}.${encodedPayload}`), privateKey);
  return `${encodedHeader}.${encodedPayload}.${signature.toString("base64url")}`;
}

function validPayload(overrides = {}) {
  const now = Math.floor(Date.now() / 1000);
  return {
    iss: APPLE_ISS,
    aud: APPLE_AUD,
    sub: "apple-hardening-sub",
    iat: now,
    exp: now + 600,
    email: "hardening@example.invalid",
    email_verified: true,
    ...overrides
  };
}

function mockAppleKeys(jwk) {
  process.env.APPLE_AUTH_BYPASS = "0";
  process.env.APPLE_CLIENT_ID = APPLE_AUD;
  process.env.APPLE_CLIENT_IDS = APPLE_AUD;
  global.fetch = async (input) => {
    const url = String(input);
    if (url === "https://appleid.apple.com/auth/keys") {
      return { ok: true, json: async () => ({ keys: [jwk] }) };
    }
    throw new Error(`unexpected fetch ${url}`);
  };
}

function writeAppleFetchStub({ jwk, tokenResponse = null, jwksMode = "ok" } = {}) {
  const stubPath = path.join(os.tmpdir(), `apple-signin-stub-${crypto.randomBytes(8).toString("hex")}.cjs`);
  fs.writeFileSync(stubPath, `
const originalFetch = globalThis.fetch.bind(globalThis);
const jwk = ${JSON.stringify(jwk || null)};
const tokenResponse = ${JSON.stringify(tokenResponse)};
const jwksMode = ${JSON.stringify(jwksMode)};
globalThis.fetch = async (input, init = {}) => {
  const url = String(input);
  if (url === "https://appleid.apple.com/auth/keys") {
    if (jwksMode === "down") throw new Error("network unavailable");
    return { ok: true, json: async () => ({ keys: jwk ? [jwk] : [] }) };
  }
  if (url === "https://appleid.apple.com/auth/token") {
    if (!tokenResponse) return { ok: false, status: 400, json: async () => ({ error: "invalid_grant" }) };
    return { ok: true, json: async () => tokenResponse };
  }
  if (url === "https://appleid.apple.com/auth/revoke") {
    return { ok: true, status: 200, json: async () => ({}) };
  }
  return originalFetch(input, init);
};
`);
  return stubPath;
}

function appleEcPrivateKeyPem() {
  const { privateKey } = crypto.generateKeyPairSync("ec", { namedCurve: "prime256v1" });
  return privateKey.export({ type: "pkcs8", format: "pem" }).toString();
}

test("verifyAppleIdentityToken rejects a missing exp claim", async () => {
  const { privateKey, jwk, kid } = rsaFixture();
  mockAppleKeys(jwk);
  const payload = validPayload();
  delete payload.exp;
  await assert.rejects(
    () => verifyAppleIdentityToken(signJwt(privateKey, payload, { alg: "RS256", kid })),
    /apple_token_expired|apple_exp_invalid|invalid_apple/
  );
});

test("verifyAppleIdentityToken rejects a non-RS256 alg header", async () => {
  const { privateKey, jwk, kid } = rsaFixture();
  mockAppleKeys(jwk);
  const token = signJwt(privateKey, validPayload(), { alg: "HS256", kid });
  await assert.rejects(
    () => verifyAppleIdentityToken(token),
    /apple_alg|invalid_apple_alg|RS256/
  );
});

test("verifyAppleIdentityToken treats string email_verified false as unverified", async () => {
  const { privateKey, jwk, kid } = rsaFixture();
  mockAppleKeys(jwk);
  const token = signJwt(privateKey, validPayload({ email_verified: "false" }), { alg: "RS256", kid });
  await assert.rejects(
    () => verifyAppleIdentityToken(token),
    /apple_email_unverified/
  );
});

test("verifyAppleIdentityToken rejects insane iat and nbf claims", async () => {
  const { privateKey, jwk, kid } = rsaFixture();
  mockAppleKeys(jwk);
  const now = Math.floor(Date.now() / 1000);
  const header = { alg: "RS256", kid };
  await assert.rejects(
    () => verifyAppleIdentityToken(signJwt(privateKey, validPayload({ iat: "soon" }), header)),
    /apple_iat_invalid/
  );
  await assert.rejects(
    () => verifyAppleIdentityToken(signJwt(privateKey, validPayload({ iat: now + 3600 }), header)),
    /apple_iat_invalid/
  );
  await assert.rejects(
    () => verifyAppleIdentityToken(signJwt(privateKey, validPayload({ nbf: now + 3600 }), header)),
    /apple_nbf_invalid|apple_token_not_yet_valid/
  );
});

test("apple OAuth client config falls back from APPLE_CLIENT_ID to APPLE_BUNDLE_ID", () => {
  const privateKey = appleEcPrivateKeyPem();
  const env = {
    APPLE_TEAM_ID: "TESTTEAM123",
    APPLE_KEY_ID: "TESTKEY1234",
    APPLE_BUNDLE_ID: APPLE_AUD,
    APPLE_PRIVATE_KEY: privateKey
  };
  assert.equal(appleServerConfig(env).clientId, APPLE_AUD);
  assert.equal(appleOAuthConfig(env).clientId, APPLE_AUD);
});

test("GET /health exposes non-secret appleAuth flags", async () => {
  const api = await startApi({
    APPLE_AUTH_BYPASS: "0",
    APPLE_CLIENT_ID: APPLE_AUD,
    APPLE_CLIENT_IDS: APPLE_AUD,
    APPLE_TEAM_ID: "TESTTEAM123",
    APPLE_KEY_ID: "TESTKEY1234",
    APPLE_PRIVATE_KEY: appleEcPrivateKeyPem(),
    APPLE_REQUIRE_NONCE: "1"
  });
  try {
    const health = await api.request("/health");
    assert.equal(health.status, 200);
    assert.equal(typeof health.body.appleAuth, "object");
    assert.equal(health.body.appleAuth.configured, true);
    assert.equal(health.body.appleAuth.requireNonce, true);
    assert.equal(JSON.stringify(health.body).includes("PRIVATE"), false);
  } finally {
    await api.stop();
  }
});

test("POST /v1/auth/apple returns 503 when Apple identity keys are unavailable", async () => {
  const stub = writeAppleFetchStub({ jwksMode: "down" });
  const api = await startApi({
    APPLE_AUTH_BYPASS: "0",
    APPLE_CLIENT_ID: APPLE_AUD,
    APPLE_CLIENT_IDS: APPLE_AUD,
    NODE_OPTIONS: `--require=${stub}`
  });
  try {
    const header = Buffer.from(JSON.stringify({ alg: "RS256", kid: "hardening-kid" })).toString("base64url");
    const payload = Buffer.from(JSON.stringify(validPayload())).toString("base64url");
    const result = await api.request("/v1/auth/apple", {
      method: "POST",
      body: { identityToken: `${header}.${payload}.c2ln`, authorizationCode: "code" }
    });
    assert.equal(result.status, 503);
    assert.equal(result.body.error, "apple_identity_service_unavailable");
  } finally {
    await api.stop();
    fs.rmSync(stub, { force: true });
  }
});

test("POST /v1/auth/apple returns 502 when Apple OAuth exchange is not configured", async () => {
  const { privateKey, jwk, kid } = rsaFixture();
  const stub = writeAppleFetchStub({ jwk });
  const api = await startApi({
    APPLE_AUTH_BYPASS: "0",
    APPLE_CLIENT_ID: APPLE_AUD,
    APPLE_CLIENT_IDS: APPLE_AUD,
    APPLE_TEAM_ID: "",
    APPLE_KEY_ID: "",
    APPLE_PRIVATE_KEY: "",
    NODE_OPTIONS: `--require=${stub}`
  });
  try {
    const result = await api.request("/v1/auth/apple", {
      method: "POST",
      body: {
        identityToken: signJwt(privateKey, validPayload(), { alg: "RS256", kid }),
        authorizationCode: "one-time-code"
      }
    });
    assert.equal(result.status, 502);
  } finally {
    await api.stop();
    fs.rmSync(stub, { force: true });
  }
});

test("POST /v1/auth/apple accepts an exchanged identity token that omits nonce", async () => {
  const { privateKey, jwk, kid } = rsaFixture();
  const rawNonce = "client-raw-nonce";
  const hashedNonce = crypto.createHash("sha256").update(rawNonce).digest("hex");
  const header = { alg: "RS256", kid };
  const clientToken = signJwt(privateKey, validPayload({ nonce: hashedNonce }), header);
  const exchangedToken = signJwt(privateKey, validPayload(), header);
  const stub = writeAppleFetchStub({
    jwk,
    tokenResponse: { refresh_token: "refresh-token", id_token: exchangedToken }
  });
  const api = await startApi({
    APPLE_AUTH_BYPASS: "0",
    APPLE_REQUIRE_NONCE: "1",
    APPLE_CLIENT_ID: APPLE_AUD,
    APPLE_CLIENT_IDS: APPLE_AUD,
    APPLE_TEAM_ID: "TESTTEAM123",
    APPLE_KEY_ID: "TESTKEY1234",
    APPLE_PRIVATE_KEY: appleEcPrivateKeyPem(),
    NODE_OPTIONS: `--require=${stub}`
  });
  try {
    const missingNonce = await api.request("/v1/auth/apple", {
      method: "POST",
      body: { identityToken: clientToken, authorizationCode: "one-time-code" }
    });
    assert.equal(missingNonce.status, 401);

    const signedIn = await api.request("/v1/auth/apple", {
      method: "POST",
      body: {
        identityToken: clientToken,
        authorizationCode: "one-time-code",
        nonce: rawNonce
      }
    });
    assert.equal(signedIn.status, 200);
    assert.ok(signedIn.body.sessionToken);
  } finally {
    await api.stop();
    fs.rmSync(stub, { force: true });
  }
});
