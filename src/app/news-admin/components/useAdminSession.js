"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";

// Confirms the news admin cookie is valid; sends visitors to /newlogin when
// it is not. Keep management pages free of their own auth checks.
export default function useAdminSession() {
  const router = useRouter();
  const [admin, setAdmin] = useState(null);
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

        const data = await response.json().catch(() => null);

        if (cancelled) return;

        if (!response.ok || !data?.success) {
          router.replace("/newlogin");
          return;
        }

        setAdmin(data.admin);
      } catch (error) {
        if (!cancelled) router.replace("/newlogin");
      } finally {
        if (!cancelled) setChecking(false);
      }
    })();

    return () => {
      cancelled = true;
    };
  }, [router]);

  return { admin, checking };
}
