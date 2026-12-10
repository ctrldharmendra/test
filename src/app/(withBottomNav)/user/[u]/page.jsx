"use client";

import { useEffect, useMemo, useState } from "react";
import { useParams, useRouter, useSearchParams } from "next/navigation";

import {
  FaArrowLeft,
  FaEllipsis,
  FaLocationDot,
  FaEnvelope,
  FaMarsAndVenus,
  FaCakeCandles,
  FaHeart,
  FaRegHeart,
  FaComment,
  FaShare,
  FaUserPlus,
  FaUserCheck,
  FaCheck,
  FaXmark,
  FaLock,
} from "react-icons/fa6";
import { LuMessageSquareMore } from "react-icons/lu";
import PostImageViewer from "./components/PostImageViewer";
import Image from "next/image";
import { useSelector } from "react-redux"; 
import { setCurrentPost, setCurrentPosts, setIsViewingPost } from "@/redux/slices/stateSlice";
import { useDispatch } from "react-redux";
import DpImageViewer from "./components/DpImageViewer";
import axiosInstance from "@/lib/axiosInstance";
import ProfileLoading from "../../profile/components/ProfileLoading";
import { getSocket } from "@/lib/socket";
import toast from "react-hot-toast";


export default function UserProfilePage() {
  const onlineIds = useSelector((state) => state?.onlineUsers?.ids);

const [currentUser, setcurrentUser] = useState({})
const [postPage, setpostPage] = useState();
const [postCount, setpostCount] = useState();
const [friendship, setFriendship] = useState({ status: "none", friendshipId: null });
const [friendBusy, setFriendBusy] = useState(false);
// Reject flow: the addressee picks how long the requester must wait.
const RE_REQUEST_COOLDOWN_OPTIONS = [1, 3, 7, 14, 30];
const [rejectPickerOpen, setRejectPickerOpen] = useState(false);
const [rejectDays, setRejectDays] = useState(7);
const [postsHidden, setPostsHidden] = useState(false);
const [refreshKey, setRefreshKey] = useState(0);
  const loggedInUserId = useSelector((state) => state?.userState?.loggedInUserId);

const currentUserPosts = useSelector((state) => state?.userState?.currentPosts);
const [isDpImageViewing, setIsDpImageViewing] = useState(false)


  const searchParams = useSearchParams();
  const source = searchParams.get("source"); // "VALUE" ya null

  const [loading, setloading] = useState(true);

  const params = useParams();
  const router = useRouter();
const [starting, setStarting] = useState(false);
  const username = params.u;

  // fetch current user api call 
useEffect(() => {
  const fetchCurrentUser = async () => {
    try {
       const query = source ? `?source=${source}` : "";
      //  console.log(query, "query")
      const response = await fetch(
        `/api/users/${username}${query}`,
        {
          method: "GET",
          credentials: "include",
          cache: "no-store",
        }
      );

      const data = await response.json();

      if (!response.ok) {
        throw new Error(
          data?.message || "Failed to load user"
        );
      }
// console.log(data?.user)
      if (data?.user) {
        setcurrentUser(data?.user);
        setFriendship(
          data?.friendship || { status: "none", friendshipId: null }
        );
        setPostsHidden(Boolean(data?.postsHidden));
        //  set posts in a redux state variabel | this is the post of user whose profile is being viewed
        dispatch(setCurrentPosts(data?.posts || []));
        setpostCount(data?.count);
        setpostPage(data?.page);
        setloading(false);
      }
    //   setcurrentUser(data?.user);
    // //  set posts in a redux state variabel | this is the post of user whose profile is being viewed
    //   dispatch(setCurrentPosts(data?.posts));
    //   setpostCount(data?.count);
    //   setpostPage(data?.page);

    } catch (error) {
      setloading(false);
      console.error("Error fetching current user:", error);
    }
  };

  fetchCurrentUser();
}, [username, refreshKey]);

// calling user api end 

// ==========================================
// FRIENDSHIP — realtime updates
// ==========================================
useEffect(() => {
  const socket = getSocket();

  const handleRequestReceived = (p) => {
    if (Number(p.requesterId) !== Number(currentUser?.id)) return;
    setFriendship({
      status: "pending_received",
      friendshipId: p.friendshipId,
      isRequester: false,
    });
    toast(
      `${p.requester?.fullname || p.requester?.username || "Someone"} sent you a friend request`
    );
  };

  const handleResponded = (p) => {
    if (
      !friendship.friendshipId ||
      Number(p.friendshipId) !== Number(friendship.friendshipId)
    ) {
      return;
    }

    if (Number(p.respondedBy) === Number(loggedInUserId)) return;

    setFriendship((prev) => ({
      ...prev,
      status: p.status,
      // This side did not respond, so it is the one that sent the request.
      isRequester: true,
      reRequestAfter: p.reRequestAfter || null,
      canReRequest: p.status === "rejected" ? false : undefined,
    }));

    if (p.status === "accepted") {
      toast.success(`${currentUser?.fullName || "User"} accepted your friend request`);
      setRefreshKey((k) => k + 1);
    } else if (p.status === "rejected") {
      toast.error(
        p.reRequestAfter
          ? `${currentUser?.fullName || "User"} rejected your friend request. You can request again on ${formatReRequestDate(p.reRequestAfter)}`
          : `${currentUser?.fullName || "User"} rejected your friend request`
      );
    }
  };

  const handleRemoved = (p) => {
    if (Number(p.friendshipId) !== Number(friendship.friendshipId)) return;
    setFriendship({ status: "none", friendshipId: null });
    setRefreshKey((k) => k + 1);
  };

  socket.on("friend:request-received", handleRequestReceived);
  socket.on("friend:responded", handleResponded);
  socket.on("friend:removed", handleRemoved);

  return () => {
    socket.off("friend:request-received", handleRequestReceived);
    socket.off("friend:responded", handleResponded);
    socket.off("friend:removed", handleRemoved);
  };
}, [currentUser?.id, currentUser?.fullName, friendship.friendshipId, loggedInUserId]);

// ==========================================
// FRIENDSHIP — actions
// ==========================================
const sendFriendRequest = async () => {
  if (friendBusy) return;
  setFriendBusy(true);

  try {
    const res = await axiosInstance.post("/api/friends/request", {
      targetUserId: currentUser?.id,
    });
    if (res?.data?.friendship) setFriendship(res.data.friendship);
    toast.success("Friend request sent");
  } catch (error) {
    const data = error?.response?.data;
    if (data?.friendship) setFriendship(data.friendship);
    toast.error(data?.message || "Failed to send friend request");
  } finally {
    setFriendBusy(false);
  }
};

const cancelFriendRequest = async () => {
  if (friendBusy || !friendship.friendshipId) return;
  setFriendBusy(true);

  try {
    await axiosInstance.delete(`/api/friends/${friendship.friendshipId}`);
    setFriendship({ status: "none", friendshipId: null });
    toast.success("Friend request cancelled");
  } catch (error) {
    toast.error(error?.response?.data?.message || "Failed to cancel request");
  } finally {
    setFriendBusy(false);
  }
};

const respondFriendRequest = async (action, cooldownDays) => {
  if (friendBusy || !friendship.friendshipId) return;
  setFriendBusy(true);

  try {
    const res = await axiosInstance.post("/api/friends/respond", {
      friendshipId: friendship.friendshipId,
      action,
      ...(action === "reject" ? { cooldownDays } : {}),
    });

    setFriendship((prev) => ({
      ...prev,
      status: res?.data?.friendship?.status || (action === "accept" ? "accepted" : "rejected"),
      // Only the addressee can respond, so this viewer never sent the request.
      isRequester: false,
      reRequestAfter: res?.data?.friendship?.reRequestAfter || null,
      canReRequest: res?.data?.friendship?.canReRequest,
      daysRemaining: res?.data?.friendship?.cooldownDays ?? undefined,
    }));

    setRejectPickerOpen(false);

    toast.success(
      action === "accept"
        ? "Friend request accepted"
        : `Friend request rejected. They can request again in ${cooldownDays} day${
            cooldownDays === 1 ? "" : "s"
          }`
    );

    if (action === "accept") setRefreshKey((k) => k + 1);
  } catch (error) {
    toast.error(error?.response?.data?.message || "Failed to respond");
  } finally {
    setFriendBusy(false);
  }
};





  if (!currentUser) {
    return (
      <main className="min-h-dvh bg-[#080808] text-white">
        <div className="mx-auto flex min-h-dvh max-w-[600px] items-center justify-center px-6">
          <div className="text-center">
            <p className="text-lg font-semibold">
              User not found
            </p>

            <button
              onClick={() => router.back()}
              className="
                mt-4
                rounded-xl
                bg-white
                px-5
                py-2.5
                text-sm
                font-semibold
                text-black
                active:scale-95
              "
            >
              Go back
            </button>
          </div>
        </div>
      </main>
    );
  }




  function formatReRequestDate(value) {
    if (!value) return "";

    const date = new Date(value);

    if (Number.isNaN(date.getTime())) return "";

    return date.toLocaleDateString("en-US", {
      month: "short",
      day: "numeric",
      year: "numeric",
    });
  }

  const formatDob = (dob) => {
    return new Date(dob).toLocaleDateString(
      "en-US",
      {
        month: "short",
        day: "numeric",
        year: "numeric",
      }
    );
  };

// WHEN CLICK ON MESSAGE BUTTON
// Profile page ke handleMessageClick me:
const handleMessageClick = async () => {
  if (starting) return;
  setStarting(true);

  try {
    const res = await axiosInstance.post("/api/conversations", {
      targetUserId: currentUser?.id,
    });

    const conversationId = res?.data?.conversationId;

    // otherUser ka data bhi query params me bhej do (encode karke)
    const params = new URLSearchParams({
      conversationId,
      otherUserId: currentUser?.id,
      otherUserName: currentUser?.fullName,
      otherUserUsername: currentUser?.username,
      otherUserImage: currentUser?.image || "",
    });

    router.push(`/chats?${params.toString()}`);
  } catch (error) {
    console.error("Failed to start conversation:", error);
  } finally {
    setStarting(false);
  }
};
// WHEN CLICK ON MESSAGE BUTTONEND
  // WHEN CLICK ON IMAGE SHOW IMAGE VIEWER
  const isViewingPost = useSelector((state) => state?.userState?.isViewingPost);
  const dispatch = useDispatch();
  
  const handleViewImage = (post) => {
dispatch(setCurrentPost(post));
    dispatch(setIsViewingPost(true));
    // console.log(isViewingPost, "isViewingPost")
    
  };
  
  // WHEN CLICK ON IMAGE SHOW IMAGE VIEWER END 
// console.log(currentUser)


// WHEN CLICK ON DP IMAGE 
const handleViewDp = (currrenUser)=>{
 setIsDpImageViewing(true);
} 
// WHEN CLICK ON DP IMAGE END
// console.log(currentUser)

// if loading 
if(loading){
  return (
<ProfileLoading></ProfileLoading>

  )
  }
if(!loggedInUserId) return (
  <div className="flex min-h-[100vh] items-center justify-center">
    <div className="text-gray-500">loggedinUserid is null. </div>
  </div>
)

  return (
    <main className="min-h-dvh bg-[#080808] text-white">

{/* this is to show particular post image  */}
    {isViewingPost && (
      <PostImageViewer
        onClose={() => {
          dispatch(setIsViewingPost(false));
        }}
      />
    )}

{/* this is to show dp image of a user  */}
    {isDpImageViewing && (
      <DpImageViewer
        dpImage={currentUser}
        setIsDpImageViewing={setIsDpImageViewing}
        isDpImageViewing={isDpImageViewing}
        onClose={() => {
          setIsDpImageViewing(false);
        }}
      />
    )}

      <div className="mx-auto min-h-dvh w-full max-w-[600px] overflow-hidden">

        {/* =========================================
            TOP BAR
        ========================================= */}

        <header
          className="
            sticky
            top-0
            z-40
            flex
            h-14
            items-center
            justify-between
            border-b
            border-white/[0.06]
            bg-[#080808]/90
            px-4
            backdrop-blur-xl
          "
        >
          <button
            onClick={() => router.back()}
            className="
              flex
              h-9
              w-9
              items-center
              justify-center
              rounded-full
              text-white/80
              transition
              active:scale-90
            "
            aria-label="Go back"
          >
            <FaArrowLeft className="text-base" />
          </button>

          <div className="text-center">
            <p className="text-sm font-semibold">
              {currentUser?.username}
            </p>
          </div>

          <button
            className="
              flex
              h-9
              w-9
              items-center
              justify-center
              rounded-full
              text-white/70
              transition
              active:scale-90
            "
            aria-label="More options"
          >
            <FaEllipsis className="text-lg" />
          </button>
        </header>

        {/* =========================================
            PROFILE HEADER
        ========================================= */}

        <section className="px-5 pb-5 pt-6">

          <div className="flex items-start gap-5">

            {/* Profile Image */}

            <div
              className="
                shrink-0
                rounded-full
                bg-gradient-to-tr
                from-fuchsia-500
                via-pink-500
                to-orange-400
                p-[2px]
              "
            >
              <div className="rounded-full relative bg-[#080808] p-[3px]">
           

                             {currentUser?.id && onlineIds.includes(currentUser?.id) ? (
                       <span className="text-green-500 text-[17px] absolute top-[19px] z-[99999] min-w-[10px] min-h-[10px] bg-[#31ff00] right-0 rounded-full"></span>
              ) : null}

                  <Image
                    onClick={() => {
                      handleViewDp(currentUser);
                    }}
                    width={50}
                    height={50}
                    src={currentUser?.image || "/default-avatar.png"}
                    alt={currentUser?.fullName || "User"}
                    className="
                      h-24
                      w-24
                      rounded-full
                      object-cover
                      sm:h-28
                      sm:w-28
                    "
                  />
              </div>
            </div>

            {/* Stats */}

            <div className="flex flex-1 items-center justify-around pt-3">

              <div className="text-center">
                <p className="text-lg font-bold">
                  {postCount}
                </p>

                <p className="text-[11px] text-white/45">
                 {loggedInUserId == currentUser?.id ? "Your Posts" :  "Posts"}
                </p>
              </div>

              <div className="h-8 w-px bg-white/[0.08]" />

   {
     loggedInUserId == currentUser?.id ? null :
                <div className="text-center">
                <p className="text-lg font-bold">
                  {currentUser?.distance !== null &&
                  currentUser?.distance !== undefined
                    ? currentUser.distance
                    : "Hidden"}
                </p>

                <p className="text-[11px] text-white/45">
                  km away
                </p>
              </div>
   }
            </div>
          </div>

          {/* Name */}

          <div className="mt-5">
            <h1 className="text-xl font-bold">
              {currentUser?.fullName} {loggedInUserId == currentUser?.id ? <span className="text-green-500 text-sm">(You)</span> : null}
            </h1>

            <p className="mt-0.5 text-sm text-white/45">
              @{currentUser?.username}
            </p>
          </div>

          {/* Action */}
          {loggedInUserId != currentUser?.id && (
            <div className="mt-4 space-y-2">
              {friendship.status === "pending_received" ? (
                <div className="space-y-2">
                  <div className="flex gap-2">
                    <button
                      type="button"
                      onClick={() => {
                        setRejectPickerOpen(false);
                        respondFriendRequest("accept");
                      }}
                      disabled={friendBusy}
                      className="flex flex-1 items-center justify-center gap-2 rounded-xl bg-white py-3 text-sm font-semibold text-black transition active:scale-[0.98] disabled:opacity-60"
                    >
                      <FaCheck className="text-xs" />
                      Accept
                    </button>

                    <button
                      type="button"
                      onClick={() => setRejectPickerOpen((open) => !open)}
                      disabled={friendBusy}
                      className="flex flex-1 items-center justify-center gap-2 rounded-xl bg-white/[0.06] py-3 text-sm font-semibold text-white/70 transition active:scale-[0.98] disabled:opacity-60"
                    >
                      <FaXmark className="text-xs" />
                      Reject
                    </button>
                  </div>

                  {rejectPickerOpen && (
                    <div className="rounded-xl border border-white/[0.08] bg-white/[0.035] p-3">
                      <p className="text-[11px] text-white/50">
                        If you reject, they cannot send a new request until
                        the time you choose ends.
                      </p>

                      <div className="mt-2 flex flex-wrap gap-2">
                        {RE_REQUEST_COOLDOWN_OPTIONS.map((days) => (
                          <button
                            key={days}
                            type="button"
                            onClick={() => setRejectDays(days)}
                            className={`rounded-full px-3 py-1.5 text-[11px] font-semibold transition active:scale-95 ${
                              rejectDays === days
                                ? "bg-white text-black"
                                : "bg-white/[0.08] text-white/70"
                            }`}
                          >
                            {days} day{days === 1 ? "" : "s"}
                          </button>
                        ))}
                      </div>

                      <button
                        type="button"
                        onClick={() => respondFriendRequest("reject", rejectDays)}
                        disabled={friendBusy}
                        className="mt-3 flex w-full items-center justify-center gap-2 rounded-xl bg-red-500 py-2.5 text-[12px] font-semibold text-white transition active:scale-[0.98] disabled:opacity-60"
                      >
                        <FaXmark className="text-xs" />
                        {friendBusy
                          ? "Rejecting..."
                          : `Reject · allow request after ${rejectDays} day${
                              rejectDays === 1 ? "" : "s"
                            }`}
                      </button>
                    </div>
                  )}
                </div>
              ) : friendship.status === "pending_sent" ? (
                <button
                  type="button"
                  onClick={cancelFriendRequest}
                  disabled={friendBusy}
                  className="flex w-full items-center justify-center gap-2 rounded-xl bg-white/[0.06] py-3 text-sm font-semibold text-white/70 transition active:scale-[0.98] disabled:opacity-60"
                >
                  <FaUserCheck className="text-sm" />
                  Requested · tap to cancel
                </button>
              ) : friendship.status === "rejected" ? (
                friendship.isRequester === false ? (
                  friendship.canReRequest ? (
                    <button
                      type="button"
                      onClick={sendFriendRequest}
                      disabled={friendBusy}
                      className="flex w-full items-center justify-center gap-2 rounded-xl bg-white py-3 text-sm font-semibold text-black transition active:scale-[0.98] disabled:opacity-60"
                    >
                      <FaUserPlus className="text-sm" />
                      {friendBusy ? "Sending..." : "Request friendship"}
                    </button>
                  ) : (
                    <button
                      type="button"
                      disabled
                      className="flex w-full items-center justify-center gap-2 rounded-xl bg-white/[0.06] py-3 text-sm font-semibold text-white/35"
                    >
                      <FaLock className="text-sm" />
                      {friendship.reRequestAfter
                        ? `You rejected this request · they can request again on ${formatReRequestDate(
                            friendship.reRequestAfter
                          )}`
                        : "You rejected this request"}
                    </button>
                  )
                ) : friendship.canReRequest ? (
                  <button
                    type="button"
                    onClick={sendFriendRequest}
                    disabled={friendBusy}
                    className="flex w-full items-center justify-center gap-2 rounded-xl bg-white py-3 text-sm font-semibold text-black transition active:scale-[0.98] disabled:opacity-60"
                  >
                    <FaUserPlus className="text-sm" />
                    {friendBusy ? "Sending..." : "Request friendship again"}
                  </button>
                ) : (
                  <button
                    type="button"
                    disabled
                    className="flex w-full items-center justify-center gap-2 rounded-xl bg-white/[0.06] py-3 text-sm font-semibold text-white/35"
                  >
                    <FaLock className="text-sm" />
                    {friendship.reRequestAfter
                      ? `Request rejected · request again on ${formatReRequestDate(
                          friendship.reRequestAfter
                        )}`
                      : "Request rejected"}
                  </button>
                )
              ) : friendship.status === "accepted" || !currentUser?.isPrivate ? (
                <button
                  type="button"
                  onClick={handleMessageClick}
                  disabled={starting}
                  className="flex w-full items-center justify-center gap-2 rounded-xl bg-white py-3 text-sm font-semibold text-black transition active:scale-[0.98] disabled:opacity-60"
                >
                  <LuMessageSquareMore className="text-sm" />
                  {starting ? "Opening..." : "Message"}
                </button>
              ) : (
                <button
                  type="button"
                  onClick={sendFriendRequest}
                  disabled={friendBusy}
                  className="flex w-full items-center justify-center gap-2 rounded-xl bg-white py-3 text-sm font-semibold text-black transition active:scale-[0.98] disabled:opacity-60"
                >
                  <FaUserPlus className="text-sm" />
                  {friendBusy ? "Sending..." : "Request friendship"}
                </button>
              )}

              {currentUser?.isPrivate && (
                <p className="flex items-center justify-center gap-1 text-[10px] text-white/30">
                  <FaLock className="text-[9px]" />
                  This profile is private
                </p>
              )}
            </div>
          )}




          {/* Distance */}

          <div
            className="
              mt-4
              flex
              items-center
              gap-2
              rounded-xl
              border
              border-white/[0.06]
              bg-white/[0.035]
              px-4
              py-3
            "
          >
            <div
              className="
                flex
                h-8
                w-8
                shrink-0
                items-center
                justify-center
                rounded-full
                bg-white/[0.07]
              "
            >
              <FaLocationDot className="text-xs text-white/70" />
            </div>

            <div>
              <p className="text-[10px] text-[#c1c1c1]">
                Address
              </p>

              <p className="text-sm font-medium">
                {currentUser?.location || "Hidden"}
              </p>
            </div>
          </div>

      {
        loggedInUserId == currentUser?.id ? null :         
            <div
            className="
              mt-4
              flex
              items-center
              gap-2
              rounded-xl
              border
              border-white/[0.06]
              bg-white/[0.035]
              px-4
              py-3
            "
          >
            <div
              className="
                flex
                h-8
                w-8
                shrink-0
                items-center
                justify-center
                rounded-full
                bg-white/[0.07]
              "
            >
              <FaLocationDot className="text-xs text-white/70" />
            </div>

            <div>
              <p className="text-[10px] text-[#c1c1c1]">
                Distance
              </p>

              <p className="text-sm font-medium">
                {currentUser?.distance !== null &&
                currentUser?.distance !== undefined
                  ? `${currentUser.distance} km away`
                  : "Hidden"}
              </p>
            </div>
          </div>

      }
          {/* =========================================
              USER INFORMATION
          ========================================= */}

          <div className="mt-3 grid grid-cols-2 gap-2">

            {/* Email */}

            <div
              className="
                rounded-xl
                border
                border-white/[0.06]
                bg-white/[0.035]
                p-3
              "
            >
              <FaEnvelope className="mb-2 text-xs text-white/40" />

              <p className="truncate text-xs text-white/80">
                {currentUser?.email || "Hidden"}
              </p>

              <p className="mt-0.5 text-[9px] text-[#c1c1c1]">
                Email
              </p>
            </div>

            {/* Gender */}

            <div
              className="
                rounded-xl
                border
                border-white/[0.06]
                bg-white/[0.035]
                p-3
              "
            >
              <FaMarsAndVenus className="mb-2 text-xs text-white/40" />

              <p className="text-xs text-white/80">
                {currentUser?.gender || "Hidden"}
              </p>

              <p className="mt-0.5 text-[9px] text-[#c1c1c1]">
                Gender
              </p>
            </div>

            {/* DOB */}

            <div
              className="
                rounded-xl
                border
                border-white/[0.06]
                bg-white/[0.035]
                p-3
              "
            >
              <FaCakeCandles className="mb-2 text-xs text-white/40" />

              <p className="text-xs text-white/80">
                {currentUser?.dob ? formatDob(currentUser.dob) : "Hidden"}
              </p>

              <p className="mt-0.5 text-[9px] text-[#c1c1c1]">
                Birthday · {currentUser?.age ?? "Hidden"} years
              </p>
            </div>

            {/* Username */}

            <div
              className="
                rounded-xl
                border
                border-white/[0.06]
                bg-white/[0.035]
                p-3
              "
            >
              <p className="mb-2 text-xs font-bold text-white/40">
                @
              </p>

              <p className="truncate text-xs text-white/80">
                {currentUser?.username}
              </p>

              <p className="mt-0.5 text-[9px] text-[#c1c1c1]">
                Username
              </p>
            </div>
          </div>
        </section>

        {/* =========================================
            POSTS HEADER
        ========================================= */}

        <div
          className="
            flex
            items-center
            justify-between
            border-y
            border-white/[0.06]
            px-5
            py-3
          "
        >
          <div>
            <p className="text-sm font-semibold">
              Posts
            </p>

            <p className="text-[10px] text-white">
              {postCount}
            </p>
          </div>
        </div>

        {/* =========================================
            POSTS GRID
        ========================================= */}

        {postsHidden && (
          <div className="px-5 py-10 text-center">
            <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-2xl bg-white/[0.06] text-white/40">
              <FaLock className="text-base" />
            </div>
            <p className="mt-3 text-sm font-semibold text-white/70">
              This profile is private
            </p>
            <p className="mt-1 text-xs text-white/35">
              Posts are only visible to accepted friends.
            </p>
          </div>
        )}

        <section className="grid grid-cols-3 gap-[2px] pb-24">

          {!postsHidden && currentUserPosts?.map((post) => {


            return (
              <button
              onClick={()=>{
                handleViewImage(post)
              }}
                key={post.id}
                className="
                  group
                  relative
                  aspect-square
                  overflow-hidden
                  bg-white/[0.03]
                "
              >
                <Image
               
                width={500}
                height={500}
                  src={post.imageUrl}
                  alt=""
                  className="
                    h-full
                    w-full
                    object-cover
                    transition
                    duration-500
                    group-hover:scale-105
                  "
                />

                {/* Hover / tap overlay */}

                <div
                  className="
                    absolute
                    inset-0
                    flex
                    items-end
                    justify-center
                    bg-gradient-to-t
                    from-black/70
                    via-transparent
                    to-transparent
                    opacity-0
                    transition
                    group-hover:opacity-100
                  "
                >
                  <div
                    className="
                      mb-3
                      flex
                      items-center
                      gap-4
                      text-xs
                      font-medium
                    "
                  >
                    <span className="flex items-center gap-1">
                      <FaHeart />
                      {post.likeCount}
                    </span>

                    <span className="flex items-center gap-1">
                      <FaComment />
                      {/* {post.comments} */}
                    </span>
                  </div>
                </div>

                {/* Like indicator */}

                {/* {post?.likedByMe && (
                  <div className="absolute inset-0 flex items-center justify-center">
                    <FaHeart className="text-4xl text-white drop-shadow-lg" />
                  </div>
                )} */}
              </button>
            );
          })}
        </section>
      </div>
    </main>
  );
}