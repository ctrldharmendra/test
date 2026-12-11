"use client";

import { useEffect, useRef, useState } from "react";
import Image from "next/image";
import {
  FaCheck,
  FaChevronRight,
  FaNewspaper,
  FaRotateRight,
  FaXmark,
} from "react-icons/fa6";
import formatPostDate from "@/lib/formatPostDate";
import NewsCard from "./NewsCard";

const PAGE_SIZE = 20;

function buildParams({ categoryId, cursor }) {
  const params = new URLSearchParams({ limit: String(PAGE_SIZE) });
  if (categoryId) params.set("categoryId", String(categoryId));
  if (cursor) params.set("cursor", String(cursor));
  return params;
}

// Everything posted today, whether the user has seen it or not.
export default function NewsTodayList({ categoryId }) {
  const [items, setItems] = useState([]);
  const [nextCursor, setNextCursor] = useState(null);
  const [hasMore, setHasMore] = useState(false);
  const [loading, setLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [error, setError] = useState("");
  const [reloadKey, setReloadKey] = useState(0);
  const [detail, setDetail] = useState(null);

  const sentinelRef = useRef(null);
  const loadingMoreRef = useRef(false);

  // First page.
  useEffect(() => {
    let cancelled = false;
    const controller = new AbortController();

    setLoading(true);
    setError("");
    setItems([]);
    setNextCursor(null);
    setHasMore(false);
    loadingMoreRef.current = false;

    (async () => {
      try {
        const response = await fetch(
          `/api/news/today?${buildParams({ categoryId }).toString()}`,
          {
            method: "GET",
            credentials: "include",
            cache: "no-store",
            signal: controller.signal,
          }
        );

        const data = await response.json().catch(() => null);

        if (!response.ok) {
          throw new Error(data?.message || "Failed to load today's news");
        }

        if (cancelled) return;

        setItems(Array.isArray(data?.news) ? data.news : []);
        setNextCursor(data?.nextCursor ?? null);
        setHasMore(Boolean(data?.hasMore));
      } catch (fetchError) {
        if (cancelled || fetchError.name === "AbortError") return;
        setError(fetchError.message || "Failed to load today's news");
      } finally {
        if (!cancelled) setLoading(false);
      }
    })();

    return () => {
      cancelled = true;
      controller.abort();
    };
  }, [categoryId, reloadKey]);

  // Infinite scroll — the sentinel sits after the last row.
  useEffect(() => {
    if (loading || !hasMore || !nextCursor) return;

    const node = sentinelRef.current;
    if (!node) return;

    let cancelled = false;

    const observer = new IntersectionObserver(
      async (entries) => {
        if (!entries[0]?.isIntersecting) return;
        if (loadingMoreRef.current) return;

        loadingMoreRef.current = true;
        setLoadingMore(true);

        try {
          const response = await fetch(
            `/api/news/today?${buildParams({
              categoryId,
              cursor: nextCursor,
            }).toString()}`,
            { method: "GET", credentials: "include", cache: "no-store" }
          );

          const data = await response.json().catch(() => null);

          if (cancelled || !response.ok) return;

          setItems((previous) => {
            const known = new Set(previous.map((item) => item.id));
            const additions = (data?.news || []).filter(
              (item) => !known.has(item.id)
            );
            return [...previous, ...additions];
          });
          setNextCursor(data?.nextCursor ?? null);
          setHasMore(Boolean(data?.hasMore));
        } catch (fetchError) {
          // Keep the rows we already have; scrolling can retry.
        } finally {
          loadingMoreRef.current = false;
          if (!cancelled) setLoadingMore(false);
        }
      },
      { rootMargin: "200px" }
    );

    observer.observe(node);

    return () => {
      cancelled = true;
      observer.disconnect();
    };
  }, [loading, hasMore, nextCursor, categoryId]);

  // Opening an unseen story from today's list makes it seen, so it no longer
  // reappears in the unseen slider. The item still stays in today's list.
  const openDetail = (item) => {
    setDetail(item);

    if (item.seenByMe) return;

    const markedAt = new Date().toISOString();

    setItems((previous) =>
      previous.map((row) =>
        row.id === item.id ? { ...row, seenByMe: true, seenAt: markedAt } : row
      )
    );
    setDetail((previous) =>
      previous && previous.id === item.id
        ? { ...previous, seenByMe: true, seenAt: markedAt }
        : previous
    );

    fetch(`/api/news/${item.id}/seen`, {
      method: "POST",
      credentials: "include",
    }).catch(() => {
      // Best effort — the slider would mark it on the next view anyway.
    });
  };

  if (loading) {
    return (
      <div className="space-y-2 px-1">
        {[0, 1, 2, 3].map((row) => (
          <div
            key={row}
            className="flex animate-pulse items-center gap-3 rounded-2xl border border-white/[0.07] bg-white/[0.06] p-3"
          >
            <div className="h-[72px] w-[72px] shrink-0 rounded-xl bg-white/[0.08]" />
            <div className="flex-1 space-y-2">
              <div className="h-4 w-3/4 rounded-full bg-white/[0.08]" />
              <div className="h-3 w-1/2 rounded-full bg-white/[0.05]" />
            </div>
          </div>
        ))}
      </div>
    );
  }

  if (error) {
    return (
      <div className="flex flex-col items-center gap-4 rounded-2xl border border-white/[0.07] bg-white/[0.06] px-6 py-12 text-center">
        <p className="text-sm text-white/70">{error}</p>
        <button
          type="button"
          onClick={() => setReloadKey((key) => key + 1)}
          className="flex items-center gap-2 rounded-2xl bg-white px-4 py-2.5 text-sm font-semibold text-black transition active:scale-95"
        >
          <FaRotateRight className="text-xs" />
          Try again
        </button>
      </div>
    );
  }

  if (!items.length) {
    return (
      <div className="flex flex-col items-center gap-3 rounded-2xl border border-white/[0.07] bg-white/[0.06] px-6 py-12 text-center">
        <span className="flex h-14 w-14 items-center justify-center rounded-full bg-white/[0.08]">
          <FaNewspaper className="text-xl text-red-500" />
        </span>

        <h2 className="text-base font-bold">Nothing posted today</h2>

        <p className="max-w-[260px] text-xs leading-5 text-white/45">
          News published today will show up here, whether you have seen it or
          not.
        </p>
      </div>
    );
  }

  return (
    <>
      <div className="space-y-2 px-1">
        {items.map((item) => (
          <button
            key={item.id}
            type="button"
            onClick={() => openDetail(item)}
            className="flex w-full items-center gap-3 rounded-2xl border border-white/[0.07] bg-white/[0.06] p-3 text-left transition hover:bg-white/[0.09] active:scale-[0.99]"
          >
            <div className="relative h-[72px] w-[72px] shrink-0 overflow-hidden rounded-xl bg-black">
              {item.imageUrl ? (
                <Image
                  src={item.imageUrl}
                  alt={item.heading}
                  fill
                  sizes="72px"
                  className="object-cover"
                />
              ) : (
                <div className="flex h-full w-full items-center justify-center text-white/25">
                  <FaNewspaper />
                </div>
              )}
            </div>

            <div className="min-w-0 flex-1">
              <h3 className="line-clamp-2 text-sm font-semibold leading-snug text-white">
                {item.heading}
              </h3>

              <div className="mt-1.5 flex flex-wrap items-center gap-1.5">
                <span
                  className={`rounded-full px-2 py-0.5 text-[9px] font-semibold ${
                    item.seenByMe
                      ? "bg-white/[0.08] text-white/55"
                      : "bg-red-500/15 text-red-400"
                  }`}
                >
                  {item.seenByMe ? "Seen" : "New"}
                </span>

                {(item.categories || []).slice(0, 2).map((category) => (
                  <span
                    key={category.id}
                    className="rounded-full bg-white/[0.06] px-2 py-0.5 text-[9px] font-medium text-white/60"
                  >
                    {category.label}
                  </span>
                ))}
              </div>

              <p className="mt-1.5 text-[10px] text-white/35">
                {formatPostDate(item.createdAt)}
              </p>
            </div>

            <FaChevronRight className="shrink-0 text-xs text-white/25" />
          </button>
        ))}

        <div ref={sentinelRef} className="h-8" />

        {loadingMore ? (
          <p className="pb-2 text-center text-[11px] text-white/35">
            Loading more...
          </p>
        ) : null}

        {!hasMore && items.length > 0 ? (
          <p className="pb-2 text-center text-[10px] uppercase tracking-[0.15em] text-white/20">
            End of list
          </p>
        ) : null}
      </div>

      {detail ? (
        <div
          className="fixed inset-0 z-[120] flex items-center justify-center bg-black/85 p-4 backdrop-blur-sm"
          onClick={() => setDetail(null)}
        >
          <div
            className="relative h-[70dvh] w-full max-w-[520px]"
            onClick={(event) => event.stopPropagation()}
          >
            <NewsCard news={detail} />

            <button
              type="button"
              onClick={() => setDetail(null)}
              aria-label="Close"
              className="absolute -right-1 -top-1 flex h-9 w-9 items-center justify-center rounded-full bg-black/70 text-white shadow-lg backdrop-blur-md transition active:scale-90"
            >
              <FaXmark className="text-sm" />
            </button>

            <p className="absolute -bottom-7 left-0 right-0 flex items-center justify-center gap-1.5 text-center text-[10px] text-white/35">
              <FaCheck className="text-[9px]" />
              {detail.seenByMe
                ? `Seen ${formatPostDate(detail.seenAt)}`
                : "Not seen yet"}
            </p>
          </div>
        </div>
      ) : null}
    </>
  );
}
