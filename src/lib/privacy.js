// `.js` extension is required: server.js loads this file with a native
// dynamic import() from CommonJS.
import db from "./db.js";

// ============================================================
// Shared privacy / friendship helpers.
//
// applyPrivacy() is the ONLY place where restricted-viewer fields
// are masked. Every route that returns another user's data must
// build `flags` and then pass the user object through it.
// ============================================================

export const DEFAULT_AVATAR = "/default-avatar.png";

// Message visibility fragment (alias `m` for messages).
export const NOT_EXPIRED = "(m.expires_at IS NULL OR m.expires_at > NOW())";

// Explore: private users with hide_from_explore are hidden for everyone.
export const EXPLORE_VISIBILITY_SQL =
  "NOT (u.is_private = 1 AND COALESCE(ps.hide_from_explore, 0) = 1)";

// Feed: private users can hide their posts from non-friends.
// Placeholders: (author id = viewer id), friendship column is fr.id.
export const FEED_VISIBILITY_SQL =
  "NOT (u.is_private = 1 AND COALESCE(ps.hide_posts_from_feed, 0) = 1 AND u.id <> ? AND fr.id IS NULL)";

// Reusable joins. The two `?` params are the viewer id.
export const PRIVACY_JOIN_SQL = `
  LEFT JOIN user_privacy_settings ps ON ps.user_id = u.id
  LEFT JOIN friendships fr
    ON fr.user_low_id = LEAST(u.id, ?)
   AND fr.user_high_id = GREATEST(u.id, ?)
   AND fr.status = 'accepted'
`;

export const PRIVACY_COLUMNS_SQL = `
  u.is_private AS is_private,
  fr.id AS friendship_id,
  COALESCE(ps.hide_email, 0) AS hide_email,
  COALESCE(ps.hide_distance, 0) AS hide_distance,
  COALESCE(ps.hide_dp, 0) AS hide_dp,
  COALESCE(ps.hide_posts, 0) AS hide_posts,
  COALESCE(ps.hide_age, 0) AS hide_age,
  COALESCE(ps.hide_dp_likes, 0) AS hide_dp_likes,
  COALESCE(ps.hide_address, 0) AS hide_address,
  COALESCE(ps.hide_gender, 0) AS hide_gender,
  COALESCE(ps.hide_from_explore, 0) AS hide_from_explore,
  COALESCE(ps.hide_posts_from_feed, 0) AS hide_posts_from_feed
`;

// ------------------------------------------------------------
// Friendship
// ------------------------------------------------------------

export async function getFriendship(viewerId, targetId) {
  if (!viewerId || !targetId) return null;

  const [rows] = await db.execute(
    `SELECT id, requester_id, addressee_id, status, responded_at,
            re_request_after, created_at
       FROM friendships
      WHERE user_low_id = LEAST(?, ?)
        AND user_high_id = GREATEST(?, ?)
      LIMIT 1`,
    [viewerId, targetId, viewerId, targetId]
  );

  return rows[0] || null;
}

// A rejected request blocks new requests until `re_request_after`.
// NULL means no cooldown was recorded, so a new request is allowed.
export const DEFAULT_RE_REQUEST_COOLDOWN_DAYS = 7;
export const MAX_RE_REQUEST_COOLDOWN_DAYS = 365;

export function parseCooldownDays(value, fallback = DEFAULT_RE_REQUEST_COOLDOWN_DAYS) {
  if (value === undefined || value === null || value === "") return fallback;

  const days = Number(value);

  if (
    !Number.isInteger(days) ||
    days < 1 ||
    days > MAX_RE_REQUEST_COOLDOWN_DAYS
  ) {
    return null;
  }

  return days;
}

export function reRequestInfo(friendship) {
  if (!friendship || friendship.status !== "rejected") return null;

  const raw = friendship.re_request_after;
  const next = raw ? new Date(raw) : null;

  // NULL means no cooldown was recorded, which is the same rule the
  // request route applies.
  if (!next || Number.isNaN(next.getTime())) {
    return { reRequestAfter: null, canReRequest: true, daysRemaining: 0 };
  }

  const msLeft = next.getTime() - Date.now();

  return {
    reRequestAfter: next.toISOString(),
    canReRequest: msLeft <= 0,
    daysRemaining: Math.max(0, Math.ceil(msLeft / 86400000)),
  };
}

export function friendshipState(friendship, viewerId) {
  if (!friendship) return { status: "none", friendshipId: null };

  let status = friendship.status;

  if (status === "pending") {
    status =
      Number(friendship.requester_id) === Number(viewerId)
        ? "pending_sent"
        : "pending_received";
  }

  return {
    status,
    friendshipId: friendship.id,
    // Lets the UI tell the requester apart from the person who rejected.
    isRequester: Number(friendship.requester_id) === Number(viewerId),
    ...(reRequestInfo(friendship) || {}),
  };
}

// ------------------------------------------------------------
// Masking
// ------------------------------------------------------------

export function isRestrictedViewer(viewerId, targetId, flags = {}) {
  return (
    Number(viewerId) !== Number(targetId) &&
    Number(flags.isPrivate) === 1 &&
    !flags.isFriend
  );
}

// `flags` shape (camelCase):
// { isPrivate, isFriend, hideEmail, hideDistance, hideDp, hidePosts,
//   hideAge, hideDpLikes, hideAddress, hideGender }
export function applyPrivacy(user, viewerId, flags = {}) {
  if (!user) return user;

  const out = { ...user, isPrivate: Number(flags.isPrivate) === 1 };

  if (!isRestrictedViewer(viewerId, user.id, flags)) return out;

  out.isRestricted = true;

  if (Number(flags.hideEmail)) out.email = null;
  if (Number(flags.hideDistance)) out.distance = null;

  if (Number(flags.hideDp)) {
    out.image = DEFAULT_AVATAR;
    out.dp = DEFAULT_AVATAR;
  }

  if (Number(flags.hidePosts)) {
    out.posts = [];
    out.postsHidden = true;
  }

  if (Number(flags.hideAge)) {
    out.age = null;
    out.dob = null;
  }

  if (Number(flags.hideDpLikes)) {
    out.dpLikeCount = null;
    out.dpLikedByMe = false;
  }

  if (Number(flags.hideAddress)) {
    out.location = null;
    out.latitude = null;
    out.longitude = null;
  }

  if (Number(flags.hideGender)) out.gender = null;

  return out;
}

// Build the flags object from a row that selected PRIVACY_COLUMNS_SQL.
export function flagsFromRow(row = {}, targetId = null) {
  return {
    isPrivate: Number(row.is_private) === 1,
    isFriend: row.friendship_id != null,
    hideEmail: Number(row.hide_email) === 1,
    hideDistance: Number(row.hide_distance) === 1,
    hideDp: Number(row.hide_dp) === 1,
    hidePosts: Number(row.hide_posts) === 1,
    hideAge: Number(row.hide_age) === 1,
    hideDpLikes: Number(row.hide_dp_likes) === 1,
    hideAddress: Number(row.hide_address) === 1,
    hideGender: Number(row.hide_gender) === 1,
  };
}

// ------------------------------------------------------------
// Messaging gate
// ------------------------------------------------------------
// Rejected when:
//   - the target is private AND not an accepted friend
//   - AND the private target has never sent a message in this
//     conversation (a private user who messaged first lets the
//     other person reply).
export async function canMessage(senderId, targetId, conversationId = null) {
  if (!senderId || !targetId) {
    return { allowed: false, message: "Invalid user", status: 400 };
  }

  if (Number(senderId) === Number(targetId)) {
    return { allowed: true };
  }

  const [rows] = await db.execute(
    `SELECT id, is_private FROM users WHERE id = ? LIMIT 1`,
    [targetId]
  );

  if (rows.length === 0) {
    return { allowed: false, message: "User not found", status: 404 };
  }

  if (Number(rows[0].is_private) !== 1) return { allowed: true };

  const friendship = await getFriendship(senderId, targetId);
  if (friendship && friendship.status === "accepted") return { allowed: true };

  if (conversationId) {
    const convId = Number(conversationId);
    if (Number.isFinite(convId)) {
      const [sent] = await db.execute(
        `SELECT 1 FROM messages
          WHERE conversation_id = ? AND sender_id = ?
          LIMIT 1`,
        [convId, targetId]
      );
      if (sent.length > 0) return { allowed: true };
    }
  }

  return {
    allowed: false,
    code: "FRIEND_REQUIRED",
    status: 403,
    message: "Send a friend request to message this user",
  };
}
