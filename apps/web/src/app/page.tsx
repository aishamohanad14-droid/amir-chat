import { Suspense } from "react";
import { WebPortal } from "../components/web-portal";
import { AndroidDownloadSection } from "../components/android-download";

export default function Home() {
  return (
    <>
      <Suspense
        fallback={
          <div className="border-b border-neutral-800 bg-amber-400 px-5 py-5 text-neutral-950">
            Checking the Android download…
          </div>
        }
      >
        <AndroidDownloadSection />
      </Suspense>
      <WebPortal />
    </>
  );
}
