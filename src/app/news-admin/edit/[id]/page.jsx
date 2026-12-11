"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { useParams } from "next/navigation";
import { FaArrowLeft, FaSpinner } from "react-icons/fa6";
import toast from "react-hot-toast";
import useAdminSession from "../../components/useAdminSession";
import NewsForm from "../../components/NewsForm";

export default function EditNewsPage() {
  const params = useParams();
  const newsId = params?.id;

  const { admin, checking } = useAdminSession();

  const [news, setNews] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  useEffect(() => {
    if (checking || !admin || !newsId) return;

    let cancelled = false;
    const controller = new AbortController();

    setLoading(true);
    setError("");

    (async () => {
      try {
        const response = await fetch(`/api/news/${newsId}`, {
          method: "GET",
          credentials: "include",
          cache: "no-store",
          signal: controller.signal,
        });

        const data = await response.json().catch(() => null);

        if (!response.ok) {
          throw new Error(data?.message || "Failed to load news");
        }

        if (!cancelled) setNews(data?.news || null);
      } catch (fetchError) {
        if (cancelled || fetchError.name === "AbortError") return;
        setError(fetchError.message || "Failed to load news");
        toast.error(fetchError.message || "Failed to load news");
      } finally {
        if (!cancelled) setLoading(false);
      }
    })();

    return () => {
      cancelled = true;
      controller.abort();
    };
  }, [checking, admin, newsId]);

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
              Edit news
            </h1>
            <p className="text-[11px] text-white/40">
              Changes go live immediately
            </p>
          </div>
        </header>

        {loading ? (
          <div className="space-y-4">
            <div className="aspect-video w-full animate-pulse rounded-2xl bg-white/[0.06]" />
            <div className="h-12 w-full animate-pulse rounded-2xl bg-white/[0.06]" />
            <div className="h-12 w-full animate-pulse rounded-2xl bg-white/[0.06]" />
          </div>
        ) : error || !news ? (
          <div className="rounded-2xl border border-white/[0.07] bg-white/[0.06] px-6 py-10 text-center">
            <p className="text-sm text-white/70">
              {error || "News not found"}
            </p>
          </div>
        ) : (
          <NewsForm news={news} />
        )}
      </div>
    </main>
  );
}
