import { stat, readFile } from "node:fs/promises";
import path from "node:path";
import { connection } from "next/server";

function formatSize(bytes: number): string {
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

export async function AndroidDownloadSection() {
  await connection();

  const apkPath = path.join(
    process.cwd(),
    "public",
    "downloads",
    "amir-chat.apk",
  );
  const pubspecPath = path.resolve(process.cwd(), "..", "mobile", "pubspec.yaml");
  const pubspec = await readFile(pubspecPath, "utf8");
  const versionMatch = /^version:\s*([^\s#]+)/m.exec(pubspec);
  if (!versionMatch) {
    throw new Error("Could not read the mobile app version from pubspec.yaml");
  }
  const version = versionMatch[1]?.split("+")[0];
  if (!version) {
    throw new Error("Could not parse the mobile app version from pubspec.yaml");
  }

  let apkSize: number | null;
  try {
    apkSize = (await stat(apkPath)).size;
  } catch (error) {
    if (
      error instanceof Error &&
      "code" in error &&
      error.code === "ENOENT"
    ) {
      apkSize = null;
    } else {
      throw error;
    }
  }

  return (
    <section className="border-b border-neutral-800 bg-amber-400 px-5 py-5 text-neutral-950">
      <div className="mx-auto flex max-w-6xl flex-col items-start justify-between gap-4 sm:flex-row sm:items-center">
        <div>
          <p className="text-xs font-bold uppercase tracking-[0.2em]">
            Android app · Version {version}
          </p>
          <p className="mt-1 text-sm">
            {apkSize === null
              ? "The Android package is not available yet."
              : `APK download · ${formatSize(apkSize)}`}
          </p>
        </div>
        {apkSize !== null && (
          <a
            className="rounded-lg bg-neutral-950 px-5 py-3 text-center font-semibold text-white hover:bg-neutral-800"
            download
            href="/downloads/amir-chat.apk"
          >
            تحميل تطبيق الأندرويد (Download Android APK)
          </a>
        )}
      </div>
    </section>
  );
}
