"use client";

import { useEffect, useRef, useState } from "react";
import Image from "next/image";
import { useRouter } from "next/navigation";
import toast from "react-hot-toast";
import {
  FaCheck,
  FaImage,
  FaSpinner,
  FaXmark,
} from "react-icons/fa6";

const ALLOWED_TYPES = ["image/jpeg", "image/png", "image/webp"];
const MAX_BYTES = 5 * 1024 * 1024;
const MAX_PARA = 5000;

export default function NewsForm({ news = null }) {
  const router = useRouter();
  const isEdit = Boolean(news?.id);

  const fileInputRef = useRef(null);
  const previewUrlRef = useRef(null);
  const selectedFileRef = useRef(null);

  const [heading, setHeading] = useState(news?.heading || "");
  const [para, setPara] = useState(news?.para || "");
  const [categories, setCategories] = useState([]);
  const [selectedCategoryIds, setSelectedCategoryIds] = useState(
    (news?.categories || []).map((category) => category.id)
  );
  const [preview, setPreview] = useState(news?.imageUrl || "");
  const [dropdownOpen, setDropdownOpen] = useState(false);
  const [submitting, setSubmitting] = useState(false);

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

        if (!cancelled) {
          setCategories(Array.isArray(data?.categories) ? data.categories : []);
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

  // Release the local preview object URL when the form unmounts.
  useEffect(() => {
    return () => {
      if (previewUrlRef.current) URL.revokeObjectURL(previewUrlRef.current);
    };
  }, []);

  const handleImageChange = (event) => {
    const file = event.target.files?.[0];
    if (!file) return;

    if (!ALLOWED_TYPES.includes(file.type)) {
      toast.error("Image must be a JPEG, PNG or WebP file");
      event.target.value = "";
      return;
    }

    if (file.size > MAX_BYTES) {
      toast.error("Image must be 5MB or smaller");
      event.target.value = "";
      return;
    }

    if (previewUrlRef.current) URL.revokeObjectURL(previewUrlRef.current);

    selectedFileRef.current = file;
    previewUrlRef.current = URL.createObjectURL(file);
    setPreview(previewUrlRef.current);
  };

  const removeImage = () => {
    if (previewUrlRef.current) URL.revokeObjectURL(previewUrlRef.current);
    previewUrlRef.current = null;
    selectedFileRef.current = null;
    setPreview("");
    if (fileInputRef.current) fileInputRef.current.value = "";
  };

  const toggleCategory = (categoryId) => {
    setSelectedCategoryIds((previous) =>
      previous.includes(categoryId)
        ? previous.filter((id) => id !== categoryId)
        : [...previous, categoryId]
    );
  };

  const selectedCategories = selectedCategoryIds
    .map((id) => categories.find((category) => category.id === id))
    .filter(Boolean);

  const handleSubmit = async (event) => {
    event.preventDefault();

    if (submitting) return;

    const trimmedHeading = heading.trim();

    if (!trimmedHeading) {
      toast.error("Heading is required");
      return;
    }

    if (trimmedHeading.length > 255) {
      toast.error("Heading must be 255 characters or less");
      return;
    }

    const trimmedPara = para.trim();

    if (!trimmedPara) {
      toast.error("Para is required");
      return;
    }

    if (trimmedPara.length > MAX_PARA) {
      toast.error(`Para must be ${MAX_PARA} characters or less`);
      return;
    }

    if (selectedCategoryIds.length < 1) {
      toast.error("Select at least one category");
      return;
    }

    if (!isEdit && !selectedFileRef.current) {
      toast.error("Image is required");
      return;
    }

    try {
      setSubmitting(true);

      const formData = new FormData();
      formData.append("heading", trimmedHeading);
      formData.append("para", trimmedPara);

      if (selectedFileRef.current) {
        formData.append("image", selectedFileRef.current);
      }

      selectedCategoryIds.forEach((categoryId) => {
        formData.append("categoryIds", String(categoryId));
      });

      const response = await fetch(
        isEdit ? `/api/news/${news.id}` : "/api/news",
        {
          method: isEdit ? "PUT" : "POST",
          credentials: "include",
          body: formData,
        }
      );

      const data = await response.json().catch(() => null);

      if (!response.ok) {
        throw new Error(
          data?.message ||
            (isEdit ? "Failed to update news" : "Failed to create news")
        );
      }

      toast.success(isEdit ? "News updated" : "News created");
      router.replace("/news-admin");
      router.refresh();
    } catch (error) {
      toast.error(error?.message || "Something went wrong");
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <form onSubmit={handleSubmit} className="space-y-5">
      {/* IMAGE */}
      <section>
        {preview ? (
          <div className="relative aspect-video w-full overflow-hidden rounded-2xl bg-black">
            <Image
              src={preview}
              alt="News image preview"
              fill
              unoptimized
              sizes="600px"
              className="object-cover"
            />

            <button
              type="button"
              onClick={removeImage}
              aria-label="Remove image"
              className="absolute right-3 top-3 flex h-9 w-9 items-center justify-center rounded-full bg-black/60 text-white backdrop-blur-md transition active:scale-90"
            >
              <FaXmark className="text-sm" />
            </button>

            <button
              type="button"
              onClick={() => fileInputRef.current?.click()}
              className="absolute bottom-3 left-3 rounded-full bg-black/60 px-3 py-2 text-[11px] font-semibold text-white backdrop-blur-md transition active:scale-95"
            >
              Change image
            </button>
          </div>
        ) : (
          <button
            type="button"
            onClick={() => fileInputRef.current?.click()}
            className="flex aspect-video w-full flex-col items-center justify-center gap-2 rounded-2xl border border-dashed border-white/15 bg-white/[0.04] transition hover:border-white/25 hover:bg-white/[0.06]"
          >
            <span className="flex h-12 w-12 items-center justify-center rounded-2xl bg-white/[0.08]">
              <FaImage className="text-lg" />
            </span>
            <span className="text-sm font-semibold">Choose an image</span>
            <span className="text-[11px] text-white/40">
              JPEG, PNG or WebP · max 5MB
            </span>
          </button>
        )}

        <input
          ref={fileInputRef}
          type="file"
          accept="image/jpeg,image/png,image/webp"
          onChange={handleImageChange}
          className="hidden"
        />

        {isEdit ? (
          <p className="mt-2 text-[11px] text-white/30">
            Leave the image untouched to keep the current one.
          </p>
        ) : null}
      </section>

      {/* HEADING */}
      <section>
        <div className="mb-2 flex items-center justify-between">
          <label htmlFor="heading" className="text-sm font-semibold text-white/80">
            Heading
          </label>
          <span className="text-[11px] text-white/30">
            {heading.length}/255
          </span>
        </div>

        <input
          id="heading"
          type="text"
          value={heading}
          maxLength={255}
          onChange={(event) => setHeading(event.target.value)}
          placeholder="Write the news heading"
          className="w-full rounded-2xl border border-white/[0.07] bg-white/[0.06] px-4 py-3.5 text-sm text-white outline-none transition placeholder:text-white/25 focus:border-white/20"
        />
      </section>

      {/* PARA */}
      <section>
        <div className="mb-2 flex items-center justify-between">
          <label htmlFor="para" className="text-sm font-semibold text-white/80">
            Para
          </label>
          <span className="text-[11px] text-white/30">
            {para.length}/{MAX_PARA}
          </span>
        </div>

        <textarea
          id="para"
          value={para}
          rows={5}
          maxLength={MAX_PARA}
          onChange={(event) => setPara(event.target.value)}
          placeholder="Write the news paragraph"
          className="w-full resize-y rounded-2xl border border-white/[0.07] bg-white/[0.06] px-4 py-3.5 text-sm leading-6 text-white outline-none transition placeholder:text-white/25 focus:border-white/20"
        />

        <p className="mt-2 text-[11px] text-white/30">
          Plain text. Line breaks are kept as written.
        </p>
      </section>

      {/* CATEGORIES */}
      <section>
        <label className="mb-2 block text-sm font-semibold text-white/80">
          Categories
        </label>

        <button
          type="button"
          onClick={() => setDropdownOpen((open) => !open)}
          className="flex w-full items-center justify-between rounded-2xl border border-white/[0.07] bg-white/[0.06] px-4 py-3.5 text-left text-sm transition"
        >
          <span className={selectedCategories.length ? "text-white" : "text-white/30"}>
            {selectedCategories.length
              ? `${selectedCategories.length} selected`
              : "Select categories"}
          </span>
          <span className="text-[10px] uppercase tracking-wider text-white/35">
            {dropdownOpen ? "Close" : "Open"}
          </span>
        </button>

        {dropdownOpen ? (
          <div className="mt-2 max-h-56 overflow-y-auto rounded-2xl border border-white/[0.07] bg-white/[0.06]">
            {categories.map((category) => {
              const selected = selectedCategoryIds.includes(category.id);

              return (
                <button
                  key={category.id}
                  type="button"
                  onClick={() => toggleCategory(category.id)}
                  className="flex w-full items-center justify-between px-4 py-3 text-left text-sm transition hover:bg-white/[0.06]"
                >
                  <span className="text-white/80">{category.label}</span>

                  <span
                    className={`flex h-5 w-5 items-center justify-center rounded-md border ${
                      selected
                        ? "border-red-500 bg-red-500 text-white"
                        : "border-white/20 text-transparent"
                    }`}
                  >
                    <FaCheck className="text-[10px]" />
                  </span>
                </button>
              );
            })}

            {!categories.length ? (
              <p className="px-4 py-3 text-xs text-white/35">
                Loading categories...
              </p>
            ) : null}
          </div>
        ) : null}

        {selectedCategories.length ? (
          <div className="mt-2 flex flex-wrap gap-1.5">
            {selectedCategories.map((category) => (
              <button
                key={category.id}
                type="button"
                onClick={() => toggleCategory(category.id)}
                className="flex items-center gap-1.5 rounded-full border border-white/[0.07] bg-white/[0.08] px-2.5 py-1 text-[10px] font-medium text-white/80 transition active:scale-95"
              >
                {category.label}
                <FaXmark className="text-[8px]" />
              </button>
            ))}
          </div>
        ) : null}
      </section>

      <button
        type="submit"
        disabled={submitting}
        className="flex w-full items-center justify-center gap-2 rounded-2xl bg-white py-3.5 text-sm font-bold text-black transition active:scale-[0.98] disabled:cursor-not-allowed disabled:bg-white/10 disabled:text-white/30"
      >
        {submitting ? (
          <>
            <FaSpinner className="animate-spin" />
            {isEdit ? "Saving..." : "Publishing..."}
          </>
        ) : isEdit ? (
          "Save changes"
        ) : (
          "Publish news"
        )}
      </button>
    </form>
  );
}
