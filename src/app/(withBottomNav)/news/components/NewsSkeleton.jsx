"use client";

export default function NewsSkeleton() {
  return (
    <div className="relative h-[calc(100dvh-262px)] min-h-[440px] w-full animate-pulse overflow-hidden rounded-[30px] bg-white/[0.06]">
      <div className="absolute inset-0 bg-gradient-to-b from-white/[0.03] to-black/60" />

      <div className="absolute left-4 top-4 h-7 w-24 rounded-full bg-white/[0.08]" />
      <div className="absolute right-4 top-4 h-7 w-16 rounded-full bg-white/[0.08]" />

      <div className="absolute inset-x-5 bottom-6 space-y-3">
        <div className="h-4 w-32 rounded-full bg-white/[0.08]" />
        <div className="h-7 w-4/5 rounded-xl bg-white/[0.10]" />
        <div className="h-7 w-3/5 rounded-xl bg-white/[0.10]" />
        <div className="h-3 w-28 rounded-full bg-white/[0.06]" />
      </div>
    </div>
  );
}
