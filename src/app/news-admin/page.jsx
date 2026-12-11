"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import Image from "next/image";
import { useRouter } from "next/navigation";
import toast from "react-hot-toast";
import {
  FaArrowRightFromBracket,
  FaNewspaper,
  FaPen,
  FaPlus,
  FaSpinner,
  FaTrash,
} from "react-icons/fa6";
import formatPostDate from "@/lib/formatPostDate";
import useAdminSession from "./components/useAdminSession";

const PAGE_SIZE = 20;

export default function NewsAdminPage() {
  const router = useRouter();
  const { admin, checking } = useAdminSession();

  const [news, setNews] = useState([]);
  const [nextCursor, setNextCursor] = useState(null);
  const [hasMore, setHasMore] = useState(false);
  const [loading, setLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [error, setError] = useState("");
  const [pendingDelete, setPendingDelete] = useState(null);
  const [deleting, setDeleting] = useState(false);

  useEffect(() => {
    if (checking || !admin) return;

    let cancelled = false;
    const controller = new AbortController();

    setLoading(true);
    setError("");

    (async () => {
      try {
        const response = await fetch(`/api/news/admin?limit=${PAGE_SIZE}`, {
          method: "GET",
          credentials: "include",
          cache: "no-store",
          signal: controller.signal,
        });

        const data = await response.json().catch(() => null);

        if (!response.ok) {
          throw new Error(data?.message || "Failed to load news");
        }

        if (cancelled) return;

        setNews(Array.isArray(data?.news) ? data.news : []);
        setNextCursor(data?.nextCursor ?? null);
        setHasMore(Boolean(data?.hasMore));
      } catch (fetchError) {
        if (cancelled || fetchError.name === "AbortError") return;
        setError(fetchError.message || "Failed to load news");
      } finally {
        if (!cancelled) setLoading(false);
      }
    })();

    return () => {
      cancelled = true;
      controller.abort();
    };
  }, [checking, admin]);

  const loadMore = async () => {
    if (!hasMore || !nextCursor || loadingMore) return;

    try {
      setLoadingMore(true);

      const response = await fetch(
        `/api/news/admin?limit=${PAGE_SIZE}&cursor=${nextCursor}`,
        { method: "GET", credentials: "include", cache: "no-store" }
      );

      const data = await response.json().catch(() => null);

      if (!response.ok) {
        throw new Error(data?.message || "Failed to load more news");
      }

      setNews((previous) => {
        const known = new Set(previous.map((item) => item.id));
        return [
          ...previous,
          ...(data?.news || []).filter((item) => !known.has(item.id)),
        ];
      });
      setNextCursor(data?.nextCursor ?? null);
      setHasMore(Boolean(data?.hasMore));
    } catch (fetchError) {
      toast.error(fetchError?.message || "Failed to load more news");
    } finally {
      setLoadingMore(false);
    }
  };

  const confirmDelete = async () => {
    if (!pendingDelete || deleting) return;

    try {
      setDeleting(true);

      const response = await fetch(`/api/news/${pendingDelete.id}`, {
        method: "DELETE",
        credentials: "include",
      });

      const data = await response.json().catch(() => null);

      if (!response.ok) {
        throw new Error(data?.message || "Failed to delete news");
      }

      setNews((previous) =>
        previous.filter((item) => item.id !== pendingDelete.id)
      );
      setPendingDelete(null);
      toast.success("News deleted");
    } catch (error) {
      toast.error(error?.message || "Failed to delete news");
    } finally {
      setDeleting(false);
    }
  };

  const handleLogout = async () => {
    try {
      await fetch("/api/news/admin/login", {
        method: "DELETE",
        credentials: "include",
      });

      toast.success("Logged out");
      router.replace("/newlogin");
    } catch (error) {
      toast.error("Failed to log out");
    }
  };

  if (checking || !admin) {
    return (
      <div className="flex min-h-dvh items-center justify-center bg-[#080808] text-white">
        <FaSpinner className="animate-spin text-xl text-white/40" />
      </div>
    );
  }

  return (
    <main className="min-h-dvh bg-[#080808] text-white">
      <div className="mx-auto w-full max-w-[680px] px-4 pb-16 pt-6">
        <header className="mb-6 flex items-start justify-between gap-3">
          <div>
            <p className="text-[10px] uppercase tracking-[0.2em] text-red-500">
              News admin
            </p>

            <h1 className="mt-1 text-2xl font-black tracking-tight">
              Manage news
            </h1>

            <p className="mt-1 text-[11px] text-white/40">
              Signed in as {admin.mail}
            </p>
          </div>

          <button
            type="button"
            onClick={handleLogout}
            className="flex items-center gap-1.5 rounded-full border border-white/[0.07] bg-white/[0.06] px-3 py-2 text-[11px] font-semibold text-white/65 transition active:scale-95"
          >
            <FaArrowRightFromBracket className="text-[10px]" />
            Logout
          </button>
        </header>

        <div className="mb-5 flex items-center justify-between gap-3">
          <Link
            href="/news"
            className="text-[11px] text-white/40 transition hover:text-white/70"
          >
            View public news
          </Link>

          <Link
            href="/news-admin/create"
            className="flex items-center gap-2 rounded-2xl bg-red-500 px-4 py-2.5 text-xs font-bold text-white transition hover:brightness-110 active:scale-95"
          >
            <FaPlus className="text-[10px]" />
            Create news
          </Link>
        </div>

        {loading ? (
          <div className="space-y-2">
            {[0, 1, 2].map((row) => (
              <div
                key={row}
                className="flex animate-pulse items-center gap-3 rounded-2xl border border-white/[0.07] bg-white/[0.06] p-3"
              >
                <div className="h-16 w-16 shrink-0 rounded-xl bg-white/[0.08]" />
                <div className="flex-1 space-y-2">
                  <div className="h-4 w-3/4 rounded-full bg-white/[0.08]" />
                  <div className="h-3 w-1/2 rounded-full bg-white/[0.05]" />
                </div>
              </div>
            ))}
          </div>
        ) : error ? (
          <div className="rounded-2xl border border-white/[0.07] bg-white/[0.06] px-6 py-10 text-center">
            <p className="text-sm text-white/70">{error}</p>
          </div>
        ) : !news.length ? (
          <div className="flex flex-col items-center gap-3 rounded-2xl border border-white/[0.07] bg-white/[0.06] px-6 py-12 text-center">
            <span className="flex h-14 w-14 items-center justify-center rounded-full bg-white/[0.08]">
              <FaNewspaper className="text-xl text-red-500" />
            </span>

            <h2 className="text-base font-bold">No news yet</h2>

            <p className="max-w-[260px] text-xs leading-5 text-white/45">
              Publish the first story — it will appear in the unseen slider for
              every user.
            </p>

            <Link
              href="/news-admin/create"
              className="mt-2 rounded-2xl bg-white px-4 py-2.5 text-sm font-semibold text-black transition active:scale-95"
            >
              Create news
            </Link>
          </div>
        ) : (
          <div className="space-y-2">
            {news.map((item) => (
              <article
                key={item.id}
                className="flex items-center gap-3 rounded-2xl border border-white/[0.07] bg-white/[0.06] p-3"
              >
                <div className="relative h-16 w-16 shrink-0 overflow-hidden rounded-xl bg-black">
                  {item.imageUrl ? (
                    <Image
                      src={item.imageUrl}
                      alt={item.heading}
                      fill
                      sizes="64px"
                      className="object-cover"
                    />
                  ) : (
                    <div className="flex h-full w-full items-center justify-center text-white/25">
                      <FaNewspaper />
                    </div>
                  )}
                </div>

                <div className="min-w-0 flex-1">
                  <h2 className="line-clamp-2 text-sm font-semibold leading-snug">
                    {item.heading}
                  </h2>

                  <div className="mt-1 flex flex-wrap gap-1">
                    {(item.categories || []).map((category) => (
                      <span
                        key={category.id}
                        className="rounded-full bg-white/[0.06] px-2 py-0.5 text-[9px] text-white/55"
                      >
                        {category.label}
                      </span>
                    ))}
                  </div>

                  <p className="mt-1 text-[10px] text-white/30">
                    {formatPostDate(item.createdAt)}
                  </p>
                </div>

                <div className="flex shrink-0 items-center gap-1">
                  <Link
                    href={`/news-admin/edit/${item.id}`}
                    aria-label="Edit news"
                    className="flex h-9 w-9 items-center justify-center rounded-full bg-white/[0.06] text-white/65 transition hover:text-white active:scale-90"
                  >
                    <FaPen className="text-[11px]" />
                  </Link>

                  <button
                    type="button"
                    onClick={() => setPendingDelete(item)}
                    aria-label="Delete news"
                    className="flex h-9 w-9 items-center justify-center rounded-full bg-red-500/10 text-red-400 transition hover:bg-red-500/20 active:scale-90"
                  >
                    <FaTrash className="text-[11px]" />
                  </button>
                </div>
              </article>
            ))}

            {hasMore ? (
              <button
                type="button"
                onClick={loadMore}
                disabled={loadingMore}
                className="mt-2 flex w-full items-center justify-center gap-2 rounded-2xl border border-white/[0.07] bg-white/[0.06] py-3 text-xs font-semibold text-white/60 transition active:scale-[0.99] disabled:opacity-50"
              >
                {loadingMore ? (
                  <>
                    <FaSpinner className="animate-spin" />
                    Loading...
                  </>
                ) : (
                  "Load more"
                )}
              </button>
            ) : null}
          </div>
        )}
      </div>

      {pendingDelete ? (
        <div
          className="fixed inset-0 z-[130] flex items-center justify-center bg-black/80 p-4 backdrop-blur-sm"
          onClick={() => (deleting ? null : setPendingDelete(null))}
        >
          <div
            className="w-full max-w-[340px] rounded-3xl border border-white/[0.07] bg-[#111111] p-5"
            onClick={(event) => event.stopPropagation()}
          >
            <h2 className="text-base font-bold">Delete this news?</h2>

            <p className="mt-2 text-xs leading-5 text-white/45">
              “{pendingDelete.heading}” will be removed for everyone, along with
              its seen history. This cannot be undone.
            </p>

            <div className="mt-5 flex gap-2">
              <button
                type="button"
                onClick={() => setPendingDelete(null)}
                disabled={deleting}
                className="flex-1 rounded-2xl border border-white/[0.07] bg-white/[0.06] py-3 text-sm font-semibold text-white/70 transition active:scale-95 disabled:opacity-50"
              >
                Cancel
              </button>

              <button
                type="button"
                onClick={confirmDelete}
                disabled={deleting}
                className="flex flex-1 items-center justify-center gap-2 rounded-2xl bg-red-500 py-3 text-sm font-bold text-white transition active:scale-95 disabled:opacity-60"
              >
                {deleting ? (
                  <>
                    <FaSpinner className="animate-spin" />
                    Deleting
                  </>
                ) : (
                  "Delete"
                )}
              </button>
            </div>
          </div>
        </div>
      ) : null}
    </main>
  );
}
