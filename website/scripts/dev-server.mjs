import {spawn} from "node:child_process";
import path from "node:path";
import process from "node:process";
import {fileURLToPath} from "node:url";
import {syncCoverAsset, watchCoverAsset} from "./sync-site-assets.mjs";

const scriptDir = path.dirname(fileURLToPath(import.meta.url));
const siteDir = path.resolve(scriptDir, "..");
const npmCommand = process.platform === "win32" ? "npm.cmd" : "npm";

let stopWatching = null;
const childProcesses = new Set();

function spawnCommand(command, args) {
  const child = spawn(command, args, {
    cwd: siteDir,
    stdio: "inherit"
  });

  childProcesses.add(child);
  child.on("exit", () => childProcesses.delete(child));
  return child;
}

function waitForExit(child) {
  return new Promise((resolve, reject) => {
    child.once("error", reject);
    child.once("exit", (code, signal) => resolve({code, signal}));
  });
}

async function shutdown(exitCode = 0) {
  if (stopWatching) {
    stopWatching();
    stopWatching = null;
  }

  for (const child of childProcesses) {
    if (!child.killed) {
      child.kill("SIGTERM");
    }
  }

  setTimeout(() => {
    for (const child of childProcesses) {
      if (!child.killed) {
        child.kill("SIGKILL");
      }
    }
    process.exit(exitCode);
  }, 250).unref();

  process.exit(exitCode);
}

process.on("SIGINT", () => {
  void shutdown(130);
});

process.on("SIGTERM", () => {
  void shutdown(143);
});

await syncCoverAsset();
stopWatching = watchCoverAsset();

const docsProcess = spawnCommand(npmCommand, ["run", "docs:generate"]);
const docsResult = await waitForExit(docsProcess);
if (docsResult.code !== 0) {
  await shutdown(docsResult.code ?? 1);
}

const startProcess = spawnCommand(npmCommand, ["exec", "docusaurus", "--", "start", "--host", "0.0.0.0"]);
const startResult = await waitForExit(startProcess);
await shutdown(startResult.code ?? 1);
