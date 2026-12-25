// Black-box tests for POST /v1/meetings/:id/join: LiveKit token minting, authz, and env checks.
const assert = require("node:assert/strict");
const test = require("node:test");
const { TokenVerifier } = require("livekit-server-sdk");
const { startApi } = require("./helpers/api-server");

const LIVEKIT_API_KEY = "devkey";
const LIVEKIT_API_SECRET = "devsecretdevsecretdevsecret";
const LIVEKIT_URL = "ws://127.0.0.1:7880";
const HOST_NAME = "Join Host";

const livekitEnv = {
  LIVEKIT_API_KEY,
  LIVEKIT_API_SECRET,
  LIVEKIT_URL
};

async function signIn(api, identityToken, fullName) {
  const signedIn = await api.request("/v1/auth/apple", {
    method: "POST",
    body: { identityToken, fullName }
  });
  assert.equal(signedIn.status, 200, `sign-in failed for ${identityToken}`);
  return signedIn.body;
}

async function createMeeting(api, token) {
  const created = await api.request("/v1/meetings", {
    method: "POST",
    token,
    body: {
      kind: "community",
      title: "LiveKit join test",
      scheduledAt: new Date(Date.now() + 60 * 60 * 1000).toISOString()
    }
  });
  assert.equal(created.status, 201);
  return created.body.meeting;
}

test("POST /v1/meetings/:id/join returns a signed JWT with room grant, identity, name, and roomName", async (t) => {
  const api = await startApi(livekitEnv);
  t.after(() => api.stop());

  const host = await signIn(api, "livekit-join-host", HOST_NAME);
  const meeting = await createMeeting(api, host.sessionToken);
  const join = await api.request(`/v1/meetings/${encodeURIComponent(meeting.id)}/join`, {
    method: "POST",
    token: host.sessionToken
  });

  assert.equal(join.status, 200);
  assert.equal(typeof join.body.token, "string");
  assert.ok(join.body.token.length > 0);
  assert.equal(join.body.url, LIVEKIT_URL);
  assert.equal(join.body.roomName, meeting.id);
  assert.equal(join.body.identity, host.user.id);

  const claims = await new TokenVerifier(LIVEKIT_API_KEY, LIVEKIT_API_SECRET).verify(join.body.token);
  assert.equal(claims.sub, host.user.id);
  assert.equal(claims.name, HOST_NAME);
  assert.equal(claims.video?.roomJoin, true);
  assert.equal(claims.video?.room, meeting.id);
  assert.equal(claims.video?.canPublish, true);
  assert.equal(claims.video?.canSubscribe, true);
});

test("POST /v1/meetings/:id/join returns 401 when unauthenticated", async (t) => {
  const api = await startApi(livekitEnv);
  t.after(() => api.stop());

  const host = await signIn(api, "livekit-join-unauth-host", HOST_NAME);
  const meeting = await createMeeting(api, host.sessionToken);
  const join = await api.request(`/v1/meetings/${encodeURIComponent(meeting.id)}/join`, {
    method: "POST"
  });

  assert.equal(join.status, 401);
  assert.equal(join.body.error, "unauthorized");
});

test("POST /v1/meetings/:id/join returns 403 for a non-participant", async (t) => {
  const api = await startApi(livekitEnv);
  t.after(() => api.stop());

  const host = await signIn(api, "livekit-join-owner", HOST_NAME);
  const outsider = await signIn(api, "livekit-join-outsider", "Join Outsider");
  const meeting = await createMeeting(api, host.sessionToken);
  const join = await api.request(`/v1/meetings/${encodeURIComponent(meeting.id)}/join`, {
    method: "POST",
    token: outsider.sessionToken
  });

  assert.equal(join.status, 403);
  assert.equal(join.body.error, "meeting_forbidden");
});

test("POST /v1/meetings/:id/join returns 404 for an unknown meeting", async (t) => {
  const api = await startApi(livekitEnv);
  t.after(() => api.stop());

  const host = await signIn(api, "livekit-join-missing", HOST_NAME);
  const join = await api.request("/v1/meetings/meeting-does-not-exist/join", {
    method: "POST",
    token: host.sessionToken
  });

  assert.equal(join.status, 404);
  assert.equal(join.body.error, "meeting_not_found");
});

test("POST /v1/meetings/:id/join returns 503 when LiveKit env is missing", async (t) => {
  const api = await startApi();
  t.after(() => api.stop());

  const host = await signIn(api, "livekit-join-no-env", HOST_NAME);
  const meeting = await createMeeting(api, host.sessionToken);
  const join = await api.request(`/v1/meetings/${encodeURIComponent(meeting.id)}/join`, {
    method: "POST",
    token: host.sessionToken
  });

  assert.equal(join.status, 503);
  assert.equal(join.body.error, "livekit_env_missing");
});

test("POST /v1/meetings/:id/join returns 503 when LIVEKIT_URL is malformed", async (t) => {
  const api = await startApi({
    LIVEKIT_API_KEY,
    LIVEKIT_API_SECRET,
    LIVEKIT_URL: "https://livekit.example.invalid"
  });
  t.after(() => api.stop());

  const host = await signIn(api, "livekit-join-bad-url", HOST_NAME);
  const meeting = await createMeeting(api, host.sessionToken);
  const join = await api.request(`/v1/meetings/${encodeURIComponent(meeting.id)}/join`, {
    method: "POST",
    token: host.sessionToken
  });

  assert.equal(join.status, 503);
  assert.equal(join.body.error, "livekit_url_invalid");
});
