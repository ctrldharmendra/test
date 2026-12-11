"use client";

import Link from "next/link";
import { FaArrowLeft, FaSpinner } from "react-icons/fa6";
import useAdminSession from "../components/useAdminSession";
import NewsForm from "../components/NewsForm";

export default function CreateNewsPage() {
  const { admin, checking } = useAdminSession();

  if (checking || !admin) {
    return (
      <div className="flex min-h-dvh items-center justify-center bg-[#080808] text-white">
        <FaSpinner className="animate-spin text-xl text-white/40" />
      </div>
    );
  }

  return (
    <main className="min-h-dvh bg-[#080808] text-white">
      <div className="mx-auto w-full max-w-[600px] px-4 pb-16 pt-6">
        <header className="mb-6 flex items-center gap-3">
          <Link
            href="/news-admin"
            aria-label="Back to manage news"
            className="flex h-10 w-10 items-center justify-center rounded-full bg-white/[0.06] transition active:scale-90"
          >
            <FaArrowLeft className="text-sm" />
          </Link>

          <div>
            <h1 className="text-[17px] font-semibold tracking-tight">
              Create news
            </h1>
            <p className="text-[11px] text-white/40">
              Publishing as {admin.mail}
            </p>
          </div>
        </header>

        <NewsForm />
      </div>
    </main>
  );
}
