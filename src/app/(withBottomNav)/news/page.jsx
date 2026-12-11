"use client";

import { useEffect, useState } from "react";
import { useSelector } from "react-redux";
import toast from "react-hot-toast";
import { FaNewspaper } from "react-icons/fa6";
import NewsSlider from "./components/NewsSlider";
import NewsSeenList from "./components/NewsSeenList";
import NewsTodayList from "./components/NewsTodayList";

const DEFAULT_CATEGORY_ID = 1; // Developer News

export default function NewsPage() {
  const loggedInUserId = useSelector(
    (state) => state?.userState?.loggedInUserId
  );

  const [categories, setCategories] = useState([]);
  const [selectedCategoryId, setSelectedCategoryId] =
    useState(DEFAULT_CATEGORY_ID);
  const [tab, setTab] = useState("unseen");

  useEffect(() => {
    let cancelled = false;

    (async () => {
      try {
        const response = await fetch("/api/news/categories", {
          method: "GET",
          credentials: "include",
          cache: "no-store",
        });

        const data = await response.json().catch(() => null);

        if (!response.ok) {
          throw new Error(data?.message || "Failed to load categories");
        }

        if (cancelled) return;

        const list = Array.isArray(data?.categories) ? data.categories : [];
        setCategories(list);

        if (
          list.length > 0 &&
          !list.some((category) => category.id === DEFAULT_CATEGORY_ID)
        ) {
          setSelectedCategoryId(list[0].id);
        }
      } catch (error) {
        if (!cancelled) {
          toast.error(error?.message || "Failed to load categories");
        }
      }
    })();

    return () => {
      cancelled = true;
    };
  }, []);

  if (!loggedInUserId) {
    return (
      <div className="flex min-h-[100dvh] items-center justify-center bg-[#080808]">
        <p className="text-sm text-gray-500">log in to read the news.</p>
      </div>
    );
  }

  return (
    <main className="min-h-dvh bg-[#080808] text-white">
      <div className="mx-auto flex min-h-dvh w-full max-w-[600px] flex-col">
        <header className="sticky top-0 z-30 flex flex-col gap-3 border-b border-white/[0.07] bg-[#080808]/85 px-5 pb-3 pt-[calc(env(safe-area-inset-top)+16px)] backdrop-blur-2xl min-[420px]:flex-row min-[420px]:items-center min-[420px]:justify-between">
          <div className="flex items-center gap-2.5">
            <span className="flex h-9 w-9 items-center justify-center rounded-2xl bg-red-500/15 text-red-500">
              <FaNewspaper className="text-sm" />
            </span>

            <div>
              <h1 className="text-lg font-bold leading-tight tracking-tight">
                News
              </h1>
              <p className="text-[11px] text-white/45">
                Swipe left or right to browse
              </p>
            </div>
          </div>

          <div className="flex shrink-0 gap-1 self-start rounded-full border border-white/[0.07] bg-white/[0.06] p-1 min-[420px]:self-auto">
            <button
              type="button"
              onClick={() => setTab("unseen")}
              className={`rounded-full px-2.5 py-1.5 text-[11px] font-semibold transition ${
                tab === "unseen"
                  ? "bg-white text-black"
                  : "text-white/50 hover:text-white/80"
              }`}
            >
              Unseen
            </button>

            <button
              type="button"
              onClick={() => setTab("seen")}
              className={`rounded-full px-2.5 py-1.5 text-[11px] font-semibold transition ${
                tab === "seen"
                  ? "bg-white text-black"
                  : "text-white/50 hover:text-white/80"
              }`}
            >
              Seen
            </button>

            <button
              type="button"
              onClick={() => setTab("today")}
              className={`rounded-full px-2.5 py-1.5 text-[11px] font-semibold transition ${
                tab === "today"
                  ? "bg-white text-black"
                  : "text-white/50 hover:text-white/80"
              }`}
            >
              Today
            </button>
          </div>
        </header>

        <div className="no-scrollbar flex gap-2 overflow-x-auto px-4 py-3">
          {categories.map((category) => {
            const isActive = category.id === selectedCategoryId;

            return (
              <button
                key={category.id}
                type="button"
                onClick={() => setSelectedCategoryId(category.id)}
                className={`shrink-0 rounded-full border px-3.5 py-1.5 text-[11px] font-semibold transition active:scale-95 ${
                  isActive
                    ? "border-red-500 bg-red-500 text-white"
                    : "border-white/[0.07] bg-white/[0.06] text-white/55 hover:text-white/85"
                }`}
              >
                {category.label}
              </button>
            );
          })}
        </div>

        <section className="flex-1 px-3 pb-4">
          {tab === "unseen" ? (
            <NewsSlider categoryId={selectedCategoryId} />
          ) : tab === "seen" ? (
            <NewsSeenList categoryId={selectedCategoryId} />
          ) : (
            <NewsTodayList categoryId={selectedCategoryId} />
          )}
        </section>
      </div>
    </main>
  );
}
