#!/usr/bin/env node
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const root = path.resolve(__dirname, "..");

function read(relativePath) {
  return fs.readFileSync(path.join(root, relativePath), "utf8");
}

function assertIncludes(file, content, expected) {
  assert.ok(content.includes(expected), `${file} must include ${expected}`);
}

function assertNotIncludes(file, content, rejected) {
  assert.ok(!content.includes(rejected), `${file} must not include ${rejected}`);
}

const project = read("apps/ios-macos/project.yml");
assertIncludes("apps/ios-macos/project.yml", project, "PRODUCT_BUNDLE_IDENTIFIER: com.gurusharan.likeminded");
assertIncludes("apps/ios-macos/project.yml", project, "DEVELOPMENT_TEAM: 9UPQL479Z5");
assertIncludes("apps/ios-macos/project.yml", project, "CODE_SIGN_ENTITLEMENTS: Entitlements/Likeminded.entitlements");
assertIncludes("apps/ios-macos/project.yml", project, "INFOPLIST_KEY_NSMicrophoneUsageDescription");
assertIncludes("apps/ios-macos/project.yml", project, "INFOPLIST_KEY_NSCameraUsageDescription");
assertIncludes("apps/ios-macos/project.yml", project, '"UISupportedInterfaceOrientations~ipad"');
assertIncludes("apps/ios-macos/project.yml", project, "INFOPLIST_KEY_LIKEMINDED_API_BASE_URL");
assertIncludes("apps/ios-macos/project.yml", project, "INFOPLIST_KEY_ITSAppUsesNonExemptEncryption: NO");
assertIncludes("apps/ios-macos/project.yml", project, "Resources/PrivacyInfo.xcprivacy");
assertNotIncludes("apps/ios-macos/project.yml", project, "com.likeminded.prototype");

const entitlements = read("apps/ios-macos/Entitlements/Likeminded.entitlements");
assertIncludes("apps/ios-macos/Entitlements/Likeminded.entitlements", entitlements, "com.apple.developer.applesignin");
assertIncludes("apps/ios-macos/Entitlements/Likeminded.entitlements", entitlements, "<string>Default</string>");

const macEntitlements = read("apps/ios-macos/Entitlements/LikemindedMac.entitlements");
assertIncludes("apps/ios-macos/Entitlements/LikemindedMac.entitlements", macEntitlements, "com.apple.developer.applesignin");
assertIncludes("apps/ios-macos/Entitlements/LikemindedMac.entitlements", macEntitlements, "com.apple.security.app-sandbox");
assertIncludes("apps/ios-macos/Entitlements/LikemindedMac.entitlements", macEntitlements, "com.apple.security.network.client");
assertIncludes("apps/ios-macos/Entitlements/LikemindedMac.entitlements", macEntitlements, "com.apple.security.device.camera");
assertIncludes("apps/ios-macos/Entitlements/LikemindedMac.entitlements", macEntitlements, "com.apple.security.device.audio-input");
assertIncludes("apps/ios-macos/project.yml", project, "CODE_SIGN_ENTITLEMENTS: Entitlements/LikemindedMac.entitlements");
assertIncludes("apps/ios-macos/project.yml", project, "CODE_SIGN_ENTITLEMENTS: Entitlements/LikemindedMac.Debug.entitlements");
assertIncludes("apps/ios-macos/project.yml", project, "ENABLE_HARDENED_RUNTIME: YES");
assertIncludes("apps/ios-macos/project.yml", project, "LSApplicationCategoryType: public.app-category.social-networking");

const macDebugEntitlements = read("apps/ios-macos/Entitlements/LikemindedMac.Debug.entitlements");
assertIncludes("apps/ios-macos/Entitlements/LikemindedMac.Debug.entitlements", macDebugEntitlements, "com.apple.developer.applesignin");

const privacyManifest = read("apps/ios-macos/Resources/PrivacyInfo.xcprivacy");
assertIncludes("PrivacyInfo.xcprivacy", privacyManifest, "NSPrivacyAccessedAPICategoryUserDefaults");
assertIncludes("PrivacyInfo.xcprivacy", privacyManifest, "CA92.1");
assertIncludes("PrivacyInfo.xcprivacy", privacyManifest, "NSPrivacyTracking");

const iosInfo = read("apps/ios-macos/Info/Likeminded-Info.plist");
assertIncludes("apps/ios-macos/Info/Likeminded-Info.plist", iosInfo, "GIDClientID");
assertIncludes("apps/ios-macos/Info/Likeminded-Info.plist", iosInfo, "$(GOOGLE_CLIENT_ID_IOS)");
assertIncludes("apps/ios-macos/Info/Likeminded-Info.plist", iosInfo, "$(GOOGLE_REVERSED_CLIENT_ID_IOS)");
assertIncludes("apps/ios-macos/Info/Likeminded-Info.plist", iosInfo, "$(PRODUCT_BUNDLE_IDENTIFIER)");

const macInfo = read("apps/ios-macos/Info/LikemindedMac-Info.plist");
assertIncludes("apps/ios-macos/Info/LikemindedMac-Info.plist", macInfo, "GIDClientID");
assertIncludes("apps/ios-macos/Info/LikemindedMac-Info.plist", macInfo, "$(GOOGLE_CLIENT_ID_MAC)");
assertIncludes("apps/ios-macos/Info/LikemindedMac-Info.plist", macInfo, "$(GOOGLE_REVERSED_CLIENT_ID_MAC)");
assertIncludes("apps/ios-macos/Info/LikemindedMac-Info.plist", macInfo, "$(PRODUCT_BUNDLE_IDENTIFIER)");
const macAppState = read("apps/ios-macos/Sources/LikemindedMac/MacAppState.swift");
// Apple credentials are revoked server-side using the stored refresh token.
// Keep the native contract about cleanup order, not the retired Apple-sheet signature.
const macDelete = macAppState.match(/func deleteAccount\(\) async -> Bool \{([\s\S]*?)\n    \}\n/)?.[1];
assert.ok(macDelete, "MacAppState.deleteAccount must expose the single-confirmation flow");
const macDeleteOrder = [
  "guard isSignedIn",
  "let userId = authSession?.userId",
  "try await client.deleteAccount()",
  'UserDefaults.standard.removeObject(forKey: "likeminded.profile-interview.\\(userId)")',
  "signOut()",
  "return true",
  "} catch {",
  "statusCode == 409",
  "return false",
];
let previousMacDeleteStep = -1;
for (const step of macDeleteOrder) {
  const at = macDelete.indexOf(step, previousMacDeleteStep + 1);
  assert.ok(at > previousMacDeleteStep, `Mac account deletion: missing or out-of-order step: ${step}`);
  previousMacDeleteStep = at;
}
const macRemoteDeleteAt = macDelete.indexOf("try await client.deleteAccount()");
const macDeleteFailureAt = macDelete.indexOf("} catch {");
for (const cleanup of [/\bsignOut\s*\(/g, /\bremoveObject\s*\(/g]) {
  const hits = [...macDelete.matchAll(cleanup)];
  assert.ok(hits.length === 1 && hits[0].index > macRemoteDeleteAt && hits[0].index < macDeleteFailureAt,
    "Mac account deletion must perform each local cleanup exactly once, only after remote success");
}
assert.doesNotMatch(macDelete, /(?:\b(?:self\.)?authSession\s*=(?!=)|SecItemDelete\s*\()/,
  "Mac account deletion must clear credentials only through the guarded signOut path");

const macAPIClient = read("apps/ios-macos/Sources/LikemindedMac/LikemindedAPIClient.swift");
assertNotIncludes("LikemindedAPIClient.swift", macAPIClient, "likeminded.profile-interview");

assertIncludes("apps/ios-macos/Info/Likeminded-Info.plist", read("apps/ios-macos/Info/Likeminded-Info.plist"), "GIDClientID");
assertIncludes("apps/ios-macos/Info/Likeminded-Info.plist", read("apps/ios-macos/Info/Likeminded-Info.plist"), "LIKEMINDED_API_BASE_URL");
assertIncludes("apps/ios-macos/Info/Likeminded-Info.plist", read("apps/ios-macos/Info/Likeminded-Info.plist"), "$(GOOGLE_REVERSED_CLIENT_ID_IOS)");
assertIncludes("apps/ios-macos/Info/LikemindedMac-Info.plist", read("apps/ios-macos/Info/LikemindedMac-Info.plist"), "$(GOOGLE_CLIENT_ID_MAC)");
assertIncludes("apps/ios-macos/Info/LikemindedMac-Info.plist", read("apps/ios-macos/Info/LikemindedMac-Info.plist"), "LIKEMINDED_API_BASE_URL");
assertIncludes("apps/ios-macos/Info/LikemindedMac-Info.plist", read("apps/ios-macos/Info/LikemindedMac-Info.plist"), "$(GOOGLE_REVERSED_CLIENT_ID_MAC)");
// One privacy manifest per app bundle: Sources/Shared is compiled into both targets, so a second
// PrivacyInfo.xcprivacy there makes "Multiple commands produce .../PrivacyInfo.xcprivacy" (BUILD-01).
if (fs.existsSync(path.join(root, "apps/ios-macos/Sources/Shared/PrivacyInfo.xcprivacy"))) {
  throw new Error("apps/ios-macos/Sources/Shared/PrivacyInfo.xcprivacy duplicates Resources/PrivacyInfo.xcprivacy in both app bundles");
}
assertIncludes("PrivacyInfo.xcprivacy", privacyManifest, "NSPrivacyCollectedDataTypes");
assertIncludes("PrivacyInfo.xcprivacy", privacyManifest, "NSPrivacyCollectedDataTypeProductInteraction");

const apiClient = read("apps/ios-macos/Sources/LikemindedApp/Data/LikemindedAPIClient.swift");
assertIncludes("LikemindedAPIClient.swift", apiClient, "https://likeminded-api.onrender.com");
assertIncludes("LikemindedAPIClient.swift", apiClient, "Authorization");
assertIncludes("LikemindedAPIClient.swift", apiClient, "Bearer");

const voiceClient = read("apps/ios-macos/Sources/LikemindedApp/Data/RealtimeVoiceClient.swift");
assertIncludes("RealtimeVoiceClient.swift", voiceClient, "authToken");
assertIncludes("RealtimeVoiceClient.swift", voiceClient, "Authorization");
assertNotIncludes("RealtimeVoiceClient.swift", voiceClient, "http://127.0.0.1:8787/v1/realtime/calls");
assertNotIncludes("RealtimeVoiceClient.swift", voiceClient, "http://127.0.0.1:8798/v1/realtime/calls");

const render = read("render.yaml");
for (const key of [
  "DATABASE_URL",
  "SESSION_SECRET",
  "OPENAI_API_KEY",
  "LIVEKIT_API_KEY",
  "LIVEKIT_API_SECRET",
  "LIVEKIT_URL",
  "APPLE_BUNDLE_ID",
  "APPLE_CLIENT_ID",
  "APPLE_TEAM_ID",
  "APPLE_KEY_ID",
  "APPLE_PRIVATE_KEY",
  "APPLE_MAC_BUNDLE_ID",
  "APPLE_CLIENT_IDS",
  "APPLE_TEAM_ID",
  "APPLE_KEY_ID",
  "APPLE_PRIVATE_KEY",
  "APPLE_REQUIRE_NONCE",
  "APPLE_AUTH_BYPASS"
]) {
  assertIncludes("render.yaml", render, `key: ${key}`);
}
assertIncludes("render.yaml", render, 'value: "0"');
assertIncludes("render.yaml", render, "healthCheckPath: /health");

const envExample = read(".env.example");
for (const key of [
  "DATABASE_URL=",
  "SESSION_SECRET=",
  "LIVEKIT_API_KEY=",
  "LIVEKIT_API_SECRET=",
  "LIVEKIT_URL=",
  "APPLE_BUNDLE_ID=com.gurusharan.likeminded",
  "APPLE_CLIENT_ID=com.gurusharan.likeminded",
  "APPLE_TEAM_ID=9UPQL479Z5",
  "APPLE_KEY_ID=",
  "APPLE_PRIVATE_KEY=",
  "APPLE_MAC_BUNDLE_ID=com.gurusharan.likeminded",
  "APPLE_CLIENT_IDS=com.gurusharan.likeminded",
  "APPLE_TEAM_ID=9UPQL479Z5",
  "APPLE_KEY_ID=",
  "APPLE_PRIVATE_KEY=",
  "APPLE_REQUIRE_NONCE=1",
  "APPLE_AUTH_BYPASS=0",
  "GOOGLE_CLIENT_ID_IOS=",
  "GOOGLE_CLIENT_ID_MAC=",
  "GOOGLE_REVERSED_CLIENT_ID_IOS=",
  "GOOGLE_REVERSED_CLIENT_ID_MAC=",
  "GOOGLE_CLIENT_IDS=",
  "WALLETCONNECT_PROJECT_ID="
]) {
  assertIncludes(".env.example", envExample, key);
}

const privacy = read("docs/references/privacy-policy-testflight.md");
for (const phrase of ["voice interview transcripts", "Voice interview transcript", "AI And Media Processing", "LiveKit", "Account Deletion", "Retention And Deletion"]) {
  assertIncludes("privacy-policy-testflight.md", privacy, phrase);
}

const buildScript = read("script/build_and_run.sh");
assertIncludes("script/build_and_run.sh", buildScript, "com.gurusharan.likeminded");
assertNotIncludes("script/build_and_run.sh", buildScript, "com.likeminded.prototype");

const packageJson = read("package.json");
assertIncludes("package.json", packageJson, "verify:simulator-local");
assertIncludes("package.json", packageJson, "verify:external-preflight");
assertIncludes("package.json", packageJson, "verify:ios-release-candidate");
assertIncludes("package.json", packageJson, "verify:release-candidate");

const iosReleaseVerifier = read("script/verify_ios_release_candidate.sh");
for (const phrase of ["GIDClientID", "PrivacyInfo.xcprivacy", "get-task-allow", "LIKEMINDED_DEV_AUTH_BYPASS"]) {
  assertIncludes("script/verify_ios_release_candidate.sh", iosReleaseVerifier, phrase);
}

const appleOAuth = read("services/api/src/lib/apple-oauth.js");
for (const phrase of ["APPLE_TEAM_ID", "APPLE_KEY_ID", "APPLE_PRIVATE_KEY", "/auth/token", "/auth/revoke"]) {
  assertIncludes("services/api/src/lib/apple-oauth.js", appleOAuth, phrase);
}

const server = read("services/api/src/server.js");
assertIncludes("services/api/src/server.js", server, 'url.pathname === "/privacy"');
assertIncludes("services/api/src/server.js", server, "appleAuthorization");

const setupDoc = read("docs/workflows/setup.md");
assertIncludes("docs/workflows/setup.md", setupDoc, "LiveKitMeetSession");
assertIncludes("docs/workflows/setup.md", setupDoc, "GOOGLE_REVERSED_CLIENT_ID_IOS");
assertIncludes("docs/workflows/setup.md", setupDoc, "GOOGLE_REVERSED_CLIENT_ID_MAC");

const validation = read("docs/workflows/validation.md");
assertIncludes("docs/workflows/validation.md", validation, "npm run verify:simulator-local");
assertIncludes("docs/workflows/validation.md", validation, "npm run verify:external-preflight");

const externalEvidenceTemplate = read("release/testflight-evidence.template.json");
for (const phrase of ["service_url", "database_configured", "sign_in_with_apple_enabled", "spoken_audio_to_profile_verified", "ios_build_number", "beta_review_status", "Likeminded Early Access"]) {
  assertIncludes("release/testflight-evidence.template.json", externalEvidenceTemplate, phrase);
}

console.log("Release config verified");
