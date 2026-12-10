"use client";

import { useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import Image from "next/image";
import toast from "react-hot-toast";
import { useDispatch } from "react-redux";
import {
  FaArrowLeft,
  FaCamera,
  FaLocationCrosshairs,
  FaMagnifyingGlass,
  FaLock,
} from "react-icons/fa6";
import { setLoggedInUsername } from "@/redux/slices/stateSlice";

export default function EditProfilePage() {
  const router = useRouter();
  const dispatch = useDispatch();

  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);

  const [currentUsername, setCurrentUsername] = useState("");
  const [email, setEmail] = useState("");
  const [dob, setDob] = useState("");
  const [image, setImage] = useState("");
  const [dpFile, setDpFile] = useState(null);
  const [dpPreview, setDpPreview] = useState("");

  const [form, setForm] = useState({
    fullname: "",
    username: "",
    gender: "Male",
    location_source: "",
    display_name: "",
    latitude: "",
    longitude: "",
  });

  const [usernameLocked, setUsernameLocked] = useState(false);
  const [nextChangeAt, setNextChangeAt] = useState(null);

  const [usernameStatus, setUsernameStatus] = useState(null); // "taken" | "available" | null
  const [checkingUsername, setCheckingUsername] = useState(false);

  const [locationQuery, setLocationQuery] = useState("");
  const [locationResults, setLocationResults] = useState([]);
  const [showDropdown, setShowDropdown] = useState(false);
  const locationWrapperRef = useRef(null);

  // ---------------- initial load ----------------
  useEffect(() => {
    const fetchProfile = async () => {
      try {
        const res = await fetch(`/api/profile`, {
          method: "GET",
          credentials: "include",
          cache: "no-store",
        });
        const data = await res.json();
        if (!res.ok) throw new Error(data?.message || "Failed to load profile");

        const user = data?.user || {};
        setCurrentUsername(user.username || "");
        setEmail(user.email || "");
        setDob(user.dob ? String(user.dob).slice(0, 10) : "");
        setImage(user.image || "");
        setUsernameLocked(Boolean(user.usernameChangeLocked));
        setNextChangeAt(user.usernameNextChangeAt || null);

        setForm({
          fullname: user.fullName || "",
          username: user.username || "",
          gender: user.gender === "Female" ? "Female" : "Male",
          location_source: "",
          display_name: user.location || "",
          latitude: user.latitude !== null && user.latitude !== undefined ? String(user.latitude) : "",
          longitude: user.longitude !== null && user.longitude !== undefined ? String(user.longitude) : "",
        });

        if (user.location) setLocationQuery(user.location);
      } catch (error) {
        toast.error(error.message || "Failed to load profile");
      } finally {
        setLoading(false);
      }
    };

    fetchProfile();
  }, []);

  // ---------------- live username availability ----------------
  useEffect(() => {
    const username = form.username.trim();

    if (!username || username === currentUsername || username.length < 3) {
      setUsernameStatus(null);
      return;
    }

    setCheckingUsername(true);
    const timer = setTimeout(async () => {
      try {
        const res = await fetch(
          `/api/istaken/username?username=${encodeURIComponent(username)}`,
          { cache: "no-store" }
        );
        const data = await res.json();
        setUsernameStatus(data?.taken ? "taken" : "available");
      } catch (error) {
        setUsernameStatus(null);
      } finally {
        setCheckingUsername(false);
      }
    }, 600);

    return () => clearTimeout(timer);
  }, [form.username, currentUsername]);

  // ---------------- location search ----------------
  useEffect(() => {
    if (locationQuery.trim().length < 3) {
      setLocationResults([]);
      return;
    }

    const timer = setTimeout(async () => {
      try {
        const res = await fetch(
          `/api/location/search?query=${encodeURIComponent(locationQuery)}`
        );
        const data = await res.json();
        setLocationResults(Array.isArray(data) ? data : []);
        setShowDropdown(true);
      } catch (error) {
        setLocationResults([]);
      }
    }, 500);

    return () => clearTimeout(timer);
  }, [locationQuery]);

  useEffect(() => {
    const onClickOutside = (e) => {
      if (
        locationWrapperRef.current &&
        !locationWrapperRef.current.contains(e.target)
      ) {
        setShowDropdown(false);
      }
    };

    document.addEventListener("mousedown", onClickOutside);
    return () => document.removeEventListener("mousedown", onClickOutside);
  }, []);

  const selectLocation = (result) => {
    setForm((prev) => ({
      ...prev,
      location_source: "manual",
      display_name: result.displayName,
      latitude: String(result.latitude),
      longitude: String(result.longitude),
    }));
    setLocationQuery(result.displayName);
    setShowDropdown(false);
  };

  const useGps = () => {
    if (!navigator.geolocation) {
      toast.error("Location is not supported by your browser.");
      return;
    }

    navigator.geolocation.getCurrentPosition(
      (position) => {
        setForm((prev) => ({
          ...prev,
          location_source: "gps",
          display_name: "Current location",
          latitude: String(position.coords.latitude),
          longitude: String(position.coords.longitude),
        }));
        setLocationQuery("Current location");
      },
      () => toast.error("Unable to get your location.")
    );
  };

  const handleDpChange = (e) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setDpFile(file);
    setDpPreview(URL.createObjectURL(file));
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    if (saving) return;

    const fullname = form.fullname.trim();
    const username = form.username.trim();

    if (!/^[A-Za-z]+(?:\s+[A-Za-z]+)*$/.test(fullname)) {
      toast.error("Full name may only contain letters and spaces");
      return;
    }

    if (!usernameLocked && !/^[A-Za-z0-9]{3,30}$/.test(username)) {
      toast.error("Username must be at least 3 characters (letters and numbers)");
      return;
    }

    if (usernameStatus === "taken") {
      toast.error("Username is already taken");
      return;
    }

    setSaving(true);

    try {
      const body = new FormData();
      body.append("fullname", fullname);
      body.append("gender", form.gender);

      if (!usernameLocked && username !== currentUsername) {
        body.append("username", username);
      }

      if (dpFile) body.append("dp", dpFile);

      if (form.latitude !== "" && form.longitude !== "") {
        body.append("latitude", form.latitude);
        body.append("longitude", form.longitude);
        body.append("location_source", form.location_source || "manual");
        body.append("display_name", form.display_name || "Current location");
      }

      const res = await fetch(`/api/profile`, {
        method: "PATCH",
        credentials: "include",
        body,
      });

      const data = await res.json();

      if (!res.ok) {
        if (res.status === 403 && data?.nextChangeAt) {
          setUsernameLocked(true);
          setNextChangeAt(data.nextChangeAt);
        }
        throw new Error(data?.message || "Failed to update profile");
      }

      dispatch(setLoggedInUsername(data?.user?.username || username));

      toast.success("Profile updated");

      if (data?.usernameChanged) {
        router.replace(`/user/${data.user.username}`);
      } else {
        router.replace("/profile");
      }
    } catch (error) {
      toast.error(error.message || "Failed to update profile");
    } finally {
      setSaving(false);
    }
  };

  const daysUntilNextChange = () => {
    if (!nextChangeAt) return null;
    const ms = new Date(nextChangeAt).getTime() - Date.now();
    if (Number.isNaN(ms) || ms <= 0) return 0;
    return Math.ceil(ms / (24 * 60 * 60 * 1000));
  };

  if (loading) {
    return (
      <main className="flex min-h-dvh items-center justify-center bg-[#080808] text-white">
        <p className="text-sm text-white/40">Loading...</p>
      </main>
    );
  }

  return (
    <main className="min-h-dvh bg-[#080808] text-white">
      <div className="mx-auto min-h-dvh w-full max-w-[600px] px-4 pb-28">
        <header className="flex items-center gap-3 pb-5 pt-[calc(env(safe-area-inset-top)+20px)]">
          <button
            type="button"
            onClick={() => router.back()}
            className="flex h-10 w-10 items-center justify-center rounded-full bg-white/[0.06] text-white/80 active:scale-90"
          >
            <FaArrowLeft className="text-sm" />
          </button>

          <div>
            <h1 className="text-xl font-bold tracking-tight">Edit profile</h1>
            <p className="mt-0.5 text-xs text-white/30">
              Update how others see you
            </p>
          </div>
        </header>

        <form onSubmit={handleSubmit} className="space-y-4">
          {/* DP */}
          <div className="flex flex-col items-center gap-3 rounded-2xl border border-white/[0.07] bg-white/[0.025] p-5">
            <div className="relative">
              <Image
                src={dpPreview || image || "/default-avatar.png"}
                alt="Profile picture"
                width={96}
                height={96}
                unoptimized={Boolean(dpPreview)}
                className="h-24 w-24 rounded-full object-cover ring-1 ring-white/10"
              />

              <label className="absolute bottom-0 right-0 flex h-8 w-8 cursor-pointer items-center justify-center rounded-full bg-red-500 text-white">
                <FaCamera className="text-xs" />
                <input
                  type="file"
                  accept="image/*"
                  onChange={handleDpChange}
                  className="hidden"
                />
              </label>
            </div>

            <p className="text-[11px] text-white/35">
              JPG, PNG, WEBP or GIF · max 5MB
            </p>
          </div>

          {/* Full name */}
          <Field label="Full name">
            <input
              type="text"
              value={form.fullname}
              onChange={(e) =>
                setForm((prev) => ({ ...prev, fullname: e.target.value }))
              }
              className="w-full bg-transparent text-sm text-white outline-none placeholder:text-white/25"
              placeholder="Your full name"
            />
          </Field>

          {/* Username */}
          <Field label="Username">
            <input
              type="text"
              value={form.username}
              disabled={usernameLocked}
              onChange={(e) =>
                setForm((prev) => ({ ...prev, username: e.target.value }))
              }
              className="w-full bg-transparent text-sm text-white outline-none placeholder:text-white/25 disabled:text-white/40"
              placeholder="username"
            />
          </Field>

          {usernameLocked ? (
            <p className="flex items-center gap-1.5 text-[11px] text-amber-400/80">
              <FaLock className="text-[10px]" />
              {daysUntilNextChange() !== null
                ? `You can change your username in ${daysUntilNextChange()} day(s)`
                : "You can change your username once every 30 days"}
            </p>
          ) : form.username.trim() &&
            form.username.trim() !== currentUsername &&
            form.username.trim().length >= 3 ? (
            <p
              className={`text-[11px] ${
                usernameStatus === "taken"
                  ? "text-red-400"
                  : usernameStatus === "available"
                  ? "text-emerald-400"
                  : "text-white/35"
              }`}
            >
              {checkingUsername
                ? "Checking availability..."
                : usernameStatus === "taken"
                ? "Username is taken"
                : usernameStatus === "available"
                ? "Username is available"
                : ""}
            </p>
          ) : (
            <p className="text-[11px] text-white/25">
              Username can be changed once every 30 days.
            </p>
          )}

          {/* Email (read only) */}
          <Field label="Email (read only)">
            <input
              type="email"
              value={email}
              readOnly
              className="w-full bg-transparent text-sm text-white/45 outline-none"
            />
          </Field>

          {/* DOB (read only) */}
          <Field label="Date of birth (read only)">
            <input
              type="date"
              value={dob}
              readOnly
              className="w-full bg-transparent text-sm text-white/45 outline-none"
            />
          </Field>

          {/* Gender */}
          <Field label="Gender">
            <select
              value={form.gender}
              onChange={(e) =>
                setForm((prev) => ({ ...prev, gender: e.target.value }))
              }
              className="w-full bg-transparent text-sm text-white outline-none"
            >
              <option value="Male" className="bg-[#111111]">
                Male
              </option>
              <option value="Female" className="bg-[#111111]">
                Female
              </option>
            </select>
          </Field>

          {/* Location */}
          <div className="rounded-2xl border border-white/[0.07] bg-white/[0.025] p-4">
            <div className="mb-2 flex items-center justify-between">
              <p className="text-[10px] uppercase tracking-wide text-white/35">
                Location
              </p>

              <button
                type="button"
                onClick={useGps}
                className="flex items-center gap-1 rounded-full bg-white/[0.06] px-2.5 py-1 text-[10px] text-white/60 active:scale-95"
              >
                <FaLocationCrosshairs className="text-[10px]" />
                Use GPS
              </button>
            </div>

            <div ref={locationWrapperRef} className="relative">
              <div className="flex items-center gap-2 rounded-xl bg-white/[0.05] px-3 py-2.5">
                <FaMagnifyingGlass className="text-xs text-white/30" />
                <input
                  type="text"
                  value={locationQuery}
                  onChange={(e) => setLocationQuery(e.target.value)}
                  placeholder="Search for a city or area"
                  className="w-full bg-transparent text-sm text-white outline-none placeholder:text-white/25"
                />
              </div>

              {showDropdown && locationResults.length > 0 && (
                <div className="absolute left-0 right-0 top-full z-30 mt-1 max-h-56 overflow-y-auto rounded-xl border border-white/[0.08] bg-[#171717] p-1.5 shadow-2xl">
                  {locationResults.map((result) => (
                    <button
                      key={`${result.latitude}-${result.longitude}-${result.displayName}`}
                      type="button"
                      onClick={() => selectLocation(result)}
                      className="w-full rounded-lg px-3 py-2 text-left text-xs text-white/70 hover:bg-white/[0.06]"
                    >
                      {result.displayName}
                    </button>
                  ))}
                </div>
              )}
            </div>

            <p className="mt-2 text-[11px] text-white/35">
              {form.display_name || "No location selected"}
            </p>
          </div>

          <div className="flex gap-2 pt-2">
            <button
              type="button"
              onClick={() => router.back()}
              className="flex-1 rounded-xl bg-white/[0.06] py-3 text-sm font-semibold text-white/70 active:scale-[0.99]"
            >
              Cancel
            </button>

            <button
              type="submit"
              disabled={saving}
              className="flex-1 rounded-xl bg-red-500 py-3 text-sm font-semibold text-white transition active:scale-[0.99] disabled:opacity-60"
            >
              {saving ? "Saving..." : "Save changes"}
            </button>
          </div>
        </form>
      </div>
    </main>
  );
}

function Field({ label, children }) {
  return (
    <div className="rounded-2xl border border-white/[0.07] bg-white/[0.025] px-4 py-3">
      <p className="mb-1 text-[10px] uppercase tracking-wide text-white/35">
        {label}
      </p>
      {children}
    </div>
  );
}
