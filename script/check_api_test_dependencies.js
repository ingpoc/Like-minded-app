// Fail once before child servers turn missing dependencies into per-test errors.
const { dependencies } = require("../package.json");
const { createEventLog } = require("../services/api/src/lib/events");

const events = createEventLog("likeminded-tests");
const step = "api_test_dependencies";

for (const name of Object.keys(dependencies)) {
  try {
    require.resolve(name);
  } catch (error) {
    if (error.code !== "MODULE_NOT_FOUND") throw error;
    // Use the declared package name only. Do not forward exception text or paths.
    const message = `Missing Node dependency: ${name}`;
    events.emit("dependency_check", { step, status: "failed", error_type: "node_dependency_missing", message });
    console.error(`${message}. Run npm ci, then npm run test:api.`);
    process.exit(1);
  }
}
events.emit("dependency_check", { step, status: "ok" });
