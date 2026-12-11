"use client";

import Link from "next/link";
import { useSelector } from "react-redux";
import { FaArrowLeft } from "react-icons/fa6";
import NewsSeenList from "../components/NewsSeenList";

export default function NewsSeenPage() {
  const loggedInUserId = useSelector(
    (state) => state?.userState?.loggedInUserId
  );

  if (!loggedInUserId) {
    return (
      <div className="flex min-h-[100dvh] items-center justify-center bg-[#080808]">
        <p className="text-sm text-gray-500">log in to see your news.</p>
      </div>
    );
  }

  return (
    <main className="min-h-dvh bg-[#080808] text-white">
      <div className="mx-auto flex min-h-dvh w-full max-w-[600px] flex-col">
        <header className="sticky top-0 z-30 flex items-center gap-3 border-b border-white/[0.07] bg-[#080808]/85 px-4 pb-3 pt-[calc(env(safe-area-inset-top)+16px)] backdrop-blur-2xl">
          <Link
            href="/news"
            aria-label="Back to news"
            className="flex h-10 w-10 items-center justify-center rounded-full bg-white/[0.06] transition active:scale-90"
          >
            <FaArrowLeft className="text-sm" />
          </Link>

          <div>
            <h1 className="text-[17px] font-semibold tracking-tight">
              News seen by you
            </h1>
            <p className="text-[11px] text-white/40">
              Newest seen first
            </p>
          </div>
        </header>

        <section className="flex-1 px-3 py-4">
          <NewsSeenList />
        </section>
      </div>
    </main>
  );
}
