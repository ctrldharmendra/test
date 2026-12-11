"use client";

import { useEffect, useRef, useState } from "react";
import Link from "next/link";
import { motion } from "framer-motion";
import {
  FaCheck,
  FaChevronLeft,
  FaChevronRight,
  FaRotateRight,
} from "react-icons/fa6";
import NewsCard from "./NewsCard";
import NewsSkeleton from "./NewsSkeleton";

const PAGE_SIZE = 10;

function buildParams({ categoryId, cursor }) {
  const params = new URLSearchParams({ limit: String(PAGE_SIZE) });
  if (categoryId) params.set("categoryId", String(categoryId));
  if (cursor) params.set("cursor", String(cursor));
  return params;
}

// Unseen-only slider. Viewed slides stay in memory so the user can swipe
// back even though the server already treats them as seen.
export default function NewsSlider({ categoryId }) {
  const [items, setItems] = useState([]);
  const [index, setIndex] = useState(0);
  const [nextCursor, setNextCursor] = useState(null);
  const [hasMore, setHasMore] = useState(false);
  const [loading, setLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [error, setError] = useState("");
  const [reloadKey, setReloadKey] = useState(0);

  const sentSeenRef = useRef(new Set());
  const loadingMoreRef = useRef(false);
  const categoryRef = useRef(categoryId);

  useEffect(() => {
    categoryRef.current = categoryId;
  }, [categoryId]);

  // First page — resets everything when the category changes.
  useEffect(() => {
    let cancelled = false;
    const controller = new AbortController();

    setLoading(true);
    setError("");
    setItems([]);
    setIndex(0);
    setNextCursor(null);
    setHasMore(false);
    setLoadingMore(false);
    loadingMoreRef.current = false;
    sentSeenRef.current = new Set();

    (async () => {
      try {
        const response = await fetch(
          `/api/news?${buildParams({ categoryId }).toString()}`,
          {
            method: "GET",
            credentials: "include",
            cache: "no-store",
            signal: controller.signal,
          }
        );

        const data = await response.json().catch(() => null);

        if (!response.ok) {
          throw new Error(data?.message || "Failed to load news");
        }

        if (cancelled) return;

        setItems(Array.isArray(data?.news) ? data.news : []);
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
  }, [categoryId, reloadKey]);

  // Mark the active slide seen once per session. Failures retry silently a
  // limited number of times; a deleted slide (404) is dropped quietly.
  useEffect(() => {
    const current = items[index];
    if (!current) return;

    const newsId = current.id;
    if (sentSeenRef.current.has(newsId)) return;
    sentSeenRef.current.add(newsId);

    (async () => {
      for (let attempt = 0; attempt < 3; attempt += 1) {
        try {
          const response = await fetch(`/api/news/${newsId}/seen`, {
            method: "POST",
            credentials: "include",
          });

          if (response.ok) return;

          if (response.status === 404) {
            sentSeenRef.current.delete(newsId);
            setItems((previous) =>
              previous.filter((item) => item.id !== newsId)
            );
            setIndex((previous) => (previous > 0 ? previous - 1 : 0));
            return;
          }

          // Retrying will not fix auth/validation errors.
          if (response.status !== 500) return;
        } catch (requestError) {
          // Network hiccup — fall through to the retry delay.
        }

        await new Promise((resolve) => setTimeout(resolve, 800));
      }
    })();
  }, [items, index]);

  // Load the next page when three or fewer slides remain.
  useEffect(() => {
    if (loading || !hasMore || !nextCursor) return;
    if (items.length - index > 3) return;
    if (loadingMoreRef.current) return;

    loadingMoreRef.current = true;
    setLoadingMore(true);

    const requestedCategory = categoryId;
    const cursor = nextCursor;

    (async () => {
      try {
        const response = await fetch(
          `/api/news?${buildParams({
            categoryId: requestedCategory,
            cursor,
          }).toString()}`,
          { method: "GET", credentials: "include", cache: "no-store" }
        );

        const data = await response.json().catch(() => null);

        if (requestedCategory !== categoryRef.current) return;
        if (!response.ok) return;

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
        // Keep already-loaded slides; the next swipe can try again.
      } finally {
        loadingMoreRef.current = false;
        setLoadingMore(false);
      }
    })();
  }, [items.length, index, hasMore, loading, nextCursor, categoryId]);

  // Desktop keyboard navigation.
  useEffect(() => {
    const handleKeyDown = (event) => {
      if (event.key === "ArrowRight") {
        setIndex((previous) =>
          Math.min(previous + 1, Math.max(0, items.length - 1))
        );
      }

      if (event.key === "ArrowLeft") {
        setIndex((previous) => Math.max(0, previous - 1));
      }
    };

    window.addEventListener("keydown", handleKeyDown);
    return () => window.removeEventListener("keydown", handleKeyDown);
  }, [items.length]);

  const goNext = () =>
    setIndex((previous) =>
      Math.min(previous + 1, Math.max(0, items.length - 1))
    );

  const goPrevious = () => setIndex((previous) => Math.max(0, previous - 1));

  if (loading) return <NewsSkeleton />;

  if (error) {
    return (
      <div className="flex h-[calc(100dvh-262px)] min-h-[440px] flex-col items-center justify-center gap-4 rounded-[30px] border border-white/[0.07] bg-white/[0.06] px-6 text-center">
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
      <div className="flex h-[calc(100dvh-262px)] min-h-[440px] flex-col items-center justify-center gap-3 rounded-[30px] border border-white/[0.07] bg-white/[0.06] px-6 text-center">
        <span className="flex h-14 w-14 items-center justify-center rounded-full bg-white/[0.08]">
          <FaCheck className="text-xl text-red-500" />
        </span>

        <h2 className="text-lg font-bold">All caught up</h2>

        <p className="max-w-[260px] text-xs leading-5 text-white/45">
          You have seen every news item in this category. New stories will
          appear here as soon as they are posted.
        </p>

        <Link
          href="/news/seen"
          className="mt-2 rounded-2xl bg-white px-4 py-2.5 text-sm font-semibold text-black transition active:scale-95"
        >
          News seen by you
        </Link>
      </div>
    );
  }

  const current = items[index];

  return (
    <div className="w-full">
      <div className="relative h-[calc(100dvh-262px)] min-h-[440px] w-full">
        <motion.div
          key={current.id}
          drag="x"
          dragConstraints={{ left: 0, right: 0 }}
          dragElastic={0.7}
          onDragEnd={(event, info) => {
            if (info.offset.x < -90) goNext();
            else if (info.offset.x > 90) goPrevious();
          }}
          style={{ touchAction: "pan-y" }}
          initial={{ opacity: 0.4, scale: 1.02 }}
          animate={{ opacity: 1, scale: 1 }}
          transition={{ duration: 0.25 }}
          className="absolute inset-0 cursor-grab active:cursor-grabbing"
        >
          <NewsCard news={current} />

          <div className="pointer-events-none absolute left-4 right-4 top-14 flex items-center justify-center">
            <span className="rounded-full bg-black/30 px-3 py-1 text-[10px] text-white/70 backdrop-blur-md">
              {index + 1} / {items.length}
              {hasMore ? "+" : ""}
            </span>
          </div>
        </motion.div>
      </div>

      <div className="mt-3 flex items-center justify-center gap-4 pb-1">
        <button
          type="button"
          onClick={goPrevious}
          disabled={index === 0}
          aria-label="Previous news"
          className="flex h-9 w-9 items-center justify-center rounded-full border border-white/[0.07] bg-white/[0.06] text-white transition active:scale-90 disabled:cursor-not-allowed disabled:opacity-30"
        >
          <FaChevronLeft className="text-sm" />
        </button>

        <span className="min-w-[64px] text-center text-[11px] text-white/40">
          {loadingMore ? "Loading..." : "Swipe to browse"}
        </span>

        <button
          type="button"
          onClick={goNext}
          disabled={index >= items.length - 1}
          aria-label="Next news"
          className="flex h-9 w-9 items-center justify-center rounded-full border border-white/[0.07] bg-white/[0.06] text-white transition active:scale-90 disabled:cursor-not-allowed disabled:opacity-30"
        >
          <FaChevronRight className="text-sm" />
        </button>
      </div>
    </div>
  );
}
