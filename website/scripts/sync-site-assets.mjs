import {watch} from "node:fs";
import {copyFile, mkdir} from "node:fs/promises";
import path from "node:path";
import process from "node:process";
import {fileURLToPath} from "node:url";

const scriptPath = fileURLToPath(import.meta.url);
const scriptDir = path.dirname(scriptPath);
const sourcePath = path.resolve(scriptDir, "../../metadata/svt-system-cover.svg");
const sourceDir = path.dirname(sourcePath);
const sourceFile = path.basename(sourcePath);
const targetDir = path.resolve(scriptDir, "../static/img");
const targetPath = path.join(targetDir, "svt-system-cover.svg");

export async function syncCoverAsset() {
  await mkdir(targetDir, {recursive: true});
  await copyFile(sourcePath, targetPath);
  console.log(`Synced cover image: ${sourcePath} -> ${targetPath}`);
}

export function watchCoverAsset() {
  const watcher = watch(sourceDir, async (eventType, filename) => {
    if (eventType !== "change" && eventType !== "rename") {
      return;
    }
    if (filename && filename.toString() !== sourceFile) {
      return;
    }

    try {
      await syncCoverAsset();
    } catch (error) {
      console.error("Failed to sync cover image:", error);
    }
  });

  console.log(`Watching cover image source: ${sourcePath}`);
  return () => watcher.close();
}

async function main() {
  const watchMode = process.argv.includes("--watch");
  await syncCoverAsset();

  if (!watchMode) {
    return;
  }

  const stopWatching = watchCoverAsset();
  const shutdown = () => {
    stopWatching();
    process.exit(0);
  };

  process.on("SIGINT", shutdown);
  process.on("SIGTERM", shutdown);
}

if (process.argv[1] === scriptPath) {
  await main();
}
