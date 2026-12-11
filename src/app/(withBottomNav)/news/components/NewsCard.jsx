"use client";

import { useEffect, useState } from "react";
import Image from "next/image";
import { FaUser } from "react-icons/fa6";
import formatPostDate from "@/lib/formatPostDate";

// One full-bleed news slide. Text is rendered as plain React children only.
export default function NewsCard({ news }) {
  const [expanded, setExpanded] = useState(false);

  useEffect(() => {
    setExpanded(false);
  }, [news?.id]);

  if (!news) return null;

  const para = news.para || "";
  const canExpand = para.length > 140;

  return (
    <article className="relative h-full w-full overflow-hidden rounded-[30px] bg-black">
      {news.imageUrl ? (
        <Image
          src={news.imageUrl}
          alt={news.heading}
          fill
          sizes="(max-width: 640px) 100vw, 600px"
          className="select-none object-cover"
          draggable={false}
        />
      ) : (
        <div className="absolute inset-0 bg-gradient-to-br from-white/10 to-black" />
      )}

      <div className="pointer-events-none absolute inset-0 bg-gradient-to-b from-black/35 via-black/10 to-black" />

      <div className="absolute left-4 right-4 top-4 flex items-center justify-between gap-2">
        <span className="rounded-full bg-black/30 px-3 py-1.5 text-[11px] font-medium backdrop-blur-md">
          {news.categories?.[0]?.label || "News"}
        </span>

        <span className="rounded-full bg-black/30 px-3 py-1.5 text-[11px] text-white/85 backdrop-blur-md">
          {formatPostDate(news.createdAt)}
        </span>
      </div>

      <div
        className={`no-scrollbar absolute inset-x-0 bottom-0 p-5 sm:p-6 ${
          expanded ? "max-h-[88%] overflow-y-auto" : ""
        }`}
      >
        <div className="mb-3 flex flex-wrap gap-1.5">
          {(news.categories || []).map((category) => (
            <span
              key={category.id}
              className="rounded-full border border-white/[0.07] bg-white/[0.06] px-2.5 py-1 text-[10px] font-medium text-white/80"
            >
              {category.label}
            </span>
          ))}
        </div>

        <h2
          className={`text-2xl font-bold leading-snug tracking-tight sm:text-3xl ${
            expanded ? "" : "line-clamp-4"
          }`}
        >
          {news.heading}
        </h2>

        {para ? (
          <p
            className={`mt-2 whitespace-pre-line text-[13px] leading-6 text-white/70 ${
              expanded ? "" : "line-clamp-3"
            }`}
          >
            {para}
          </p>
        ) : null}

        {canExpand ? (
          <button
            type="button"
            onClick={() => setExpanded((value) => !value)}
            className="mt-2 text-[11px] font-semibold text-red-400 transition active:scale-95"
          >
            {expanded ? "Show less" : "Read more"}
          </button>
        ) : null}

        <div className="mt-3 flex items-center gap-2 text-xs text-white/55">
          <span className="flex h-6 w-6 items-center justify-center rounded-full bg-white/[0.08]">
            <FaUser className="text-[10px]" />
          </span>

          {news.postedBy ? (
            <span className="truncate">
              {news.postedBy.fullName || news.postedBy.username}
              {news.postedBy.username ? (
                <span className="text-white/35">
                  {" "}
                  @{news.postedBy.username}
                </span>
              ) : null}
            </span>
          ) : (
            <span className="text-white/40">News team</span>
          )}
        </div>
      </div>
    </article>
  );
}
