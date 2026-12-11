"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import toast from "react-hot-toast";
import {
  FaArrowLeft,
  FaEye,
  FaEyeSlash,
  FaLock,
  FaNewspaper,
  FaSpinner,
} from "react-icons/fa6";

// News admin entry point. The news_admin password is stored in plain text
// server-side; this page only forwards it to the login API.
export default function NewsAdminLoginPage() {
  const router = useRouter();

  const [mail, setMail] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [loading, setLoading] = useState(false);
  const [checking, setChecking] = useState(true);

  useEffect(() => {
    let cancelled = false;

    (async () => {
      try {
        const response = await fetch("/api/news/admin/login", {
          method: "GET",
          credentials: "include",
          cache: "no-store",
        });

        if (cancelled) return;

        if (response.ok) {
          router.replace("/news-admin");
          return;
        }
      } catch (error) {
        // Not signed in — fall through to the form.
      } finally {
        if (!cancelled) setChecking(false);
      }
    })();

    return () => {
      cancelled = true;
    };
  }, [router]);

  const handleSubmit = async (event) => {
    event.preventDefault();

    if (!mail.trim() || !password) {
      toast.error("Mail and password are required");
      return;
    }

    try {
      setLoading(true);

      const response = await fetch("/api/news/admin/login", {
        method: "POST",
        credentials: "include",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ mail: mail.trim(), password }),
      });

      const data = await response.json().catch(() => null);

      if (!response.ok || !data?.success) {
        throw new Error(data?.message || "Invalid mail or password");
      }

      toast.success("Welcome back");
      router.replace("/news-admin");
    } catch (error) {
      toast.error(error?.message || "Invalid mail or password");
    } finally {
      setLoading(false);
    }
  };

  if (checking) {
    return (
      <div className="flex min-h-dvh items-center justify-center bg-[#080808] text-white">
        <FaSpinner className="animate-spin text-xl text-white/40" />
      </div>
    );
  }

  return (
    <main className="relative flex min-h-dvh items-center justify-center overflow-hidden bg-[#080808] px-4 py-10 text-white">
      <div className="pointer-events-none absolute -left-32 top-10 h-80 w-80 rounded-full bg-red-600/15 blur-[130px]" />

      <section className="relative z-10 w-full max-w-[420px]">
        <Link
          href="/news"
          className="mb-6 inline-flex items-center gap-2 text-xs text-white/40 transition hover:text-white/70"
        >
          <FaArrowLeft className="text-[10px]" />
          Back to news
        </Link>

        <div className="mb-7 flex flex-col items-center text-center">
          <div className="mb-4 flex h-14 w-14 items-center justify-center rounded-2xl bg-red-500/15 text-red-500">
            <FaNewspaper className="text-xl" />
          </div>

          <h1 className="text-2xl font-black tracking-tight">
            News admin
          </h1>

          <p className="mt-2 max-w-[280px] text-xs leading-5 text-white/40">
            Sign in with a news_admin account to create, edit and delete news.
          </p>
        </div>

        <form
          onSubmit={handleSubmit}
          className="space-y-4 rounded-[26px] border border-white/[0.07] bg-white/[0.06] p-4 sm:p-6"
        >
          <div>
            <label
              htmlFor="mail"
              className="mb-2 block text-[11px] font-semibold text-white/60"
            >
              Mail
            </label>

            <input
              id="mail"
              type="email"
              value={mail}
              onChange={(event) => setMail(event.target.value)}
              placeholder="admin@example.com"
              autoComplete="username"
              className="w-full rounded-2xl border border-white/[0.07] bg-black/25 px-4 py-3.5 text-sm text-white outline-none transition placeholder:text-white/25 focus:border-red-500/60"
              required
            />
          </div>

          <div>
            <label
              htmlFor="news-admin-password"
              className="mb-2 block text-[11px] font-semibold text-white/60"
            >
              Password
            </label>

            <div className="flex items-center gap-2 rounded-2xl border border-white/[0.07] bg-black/25 px-4 transition focus-within:border-red-500/60">
              <FaLock className="shrink-0 text-xs text-white/25" />

              <input
                id="news-admin-password"
                type={showPassword ? "text" : "password"}
                value={password}
                onChange={(event) => setPassword(event.target.value)}
                placeholder="Enter password"
                autoComplete="current-password"
                className="w-full min-w-0 bg-transparent py-3.5 text-sm text-white outline-none placeholder:text-white/25"
                required
              />

              <button
                type="button"
                onClick={() => setShowPassword((previous) => !previous)}
                aria-label={showPassword ? "Hide password" : "Show password"}
                className="shrink-0 text-white/30 transition hover:text-white/70"
              >
                {showPassword ? <FaEyeSlash /> : <FaEye />}
              </button>
            </div>
          </div>

          <button
            type="submit"
            disabled={loading}
            className="flex w-full items-center justify-center gap-2 rounded-2xl bg-red-500 py-3.5 text-sm font-bold text-white transition hover:brightness-110 active:scale-[0.98] disabled:cursor-not-allowed disabled:opacity-60"
          >
            {loading ? (
              <>
                <FaSpinner className="animate-spin" />
                Signing in...
              </>
            ) : (
              "Sign in"
            )}
          </button>
        </form>
      </section>
    </main>
  );
}
