import { NextResponse } from "next/server";
import db from "../../../lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { getUserFromToken } from "@/lib/getUserFromToken";
import { uploadImage, deleteImage } from "@/lib/cloudinaryUpload";
import jwt from "jsonwebtoken";
import ms from "ms";

export async function GET(request, { params }) {
  const auth = await authenticateAccessToken(request);

  if (auth.error) {
    return NextResponse.json(
      { success: false, message: auth.error },
      { status: auth.status }
    );
  }

  try {
    // const { username } = await params;

    // Logged-in user
    const loggedInUser = await getUserFromToken();
    const loggedInUserId = loggedInUser?.userId;

    if (!loggedInUserId) {
      return NextResponse.json(
        { success: false, message: "Unable to identify logged-in user" },
        { status: 401 }
      );
    }

    // ==========================================
    // 1. GET LOGGED-IN USER'S LOCATION
    //    (needed to compute distance to target user)
    // ==========================================

    const [myLocationRows] = await db.execute(
      `
        SELECT latitude, longitude
        FROM user_locations
        WHERE user_id = ?
        LIMIT 1
      `,
      [loggedInUserId]
    );

    const myLatitude =
      myLocationRows.length > 0 ? Number(myLocationRows[0].latitude) : null;
    const myLongitude =
      myLocationRows.length > 0 ? Number(myLocationRows[0].longitude) : null;

    const hasMyLocation =
      Number.isFinite(myLatitude) && Number.isFinite(myLongitude);

    // ==========================================
    // 2. FIND TARGET USER BY USERNAME
    //    (now includes age + location fields)
    // ==========================================

    let userQuery = `
      SELECT
        u.id,
        u.username,
        u.fullname,
        u.email,
        u.gender,
        u.dob,
        u.dp,
        u.is_private,
        u.is_last_seen_visible,
        u.last_seen_at,
        u.username_changed_at,
        DATE_ADD(u.username_changed_at, INTERVAL 30 DAY) AS username_next_change_at,
        CASE
          WHEN u.username_changed_at IS NOT NULL
            AND u.username_changed_at > NOW() - INTERVAL 30 DAY
          THEN 1 ELSE 0
        END AS username_change_locked,

        COALESCE(ps.hide_email, 0) AS hide_email,
        COALESCE(ps.hide_distance, 0) AS hide_distance,
        COALESCE(ps.hide_dp, 0) AS hide_dp,
        COALESCE(ps.hide_posts, 0) AS hide_posts,
        COALESCE(ps.hide_age, 0) AS hide_age,
        COALESCE(ps.hide_dp_likes, 0) AS hide_dp_likes,
        COALESCE(ps.hide_address, 0) AS hide_address,
        COALESCE(ps.hide_gender, 0) AS hide_gender,
        COALESCE(ps.hide_from_explore, 0) AS hide_from_explore,
        COALESCE(ps.hide_posts_from_feed, 0) AS hide_posts_from_feed,

        TIMESTAMPDIFF(YEAR, u.dob, CURDATE()) AS age,

        ul.latitude,
        ul.longitude,
        ul.display_name
    `;

    const userQueryParams = [];

    if (hasMyLocation) {
      userQuery += `
        ,
        (
          6371 * ACOS(
            LEAST(
              1,
              GREATEST(
                -1,
                COS(RADIANS(?))
                * COS(RADIANS(ul.latitude))
                * COS(RADIANS(ul.longitude) - RADIANS(?))
                + SIN(RADIANS(?))
                * SIN(RADIANS(ul.latitude))
              )
            )
          )
        ) AS distance
      `;
      userQueryParams.push(myLatitude, myLongitude, myLatitude);
    }

    userQuery += `
      FROM users u
      LEFT JOIN user_locations ul ON ul.user_id = u.id
      LEFT JOIN user_privacy_settings ps ON ps.user_id = u.id
      WHERE u.id = ?
      LIMIT 1
    `;
    userQueryParams.push(loggedInUserId);

    const [userRows] = await db.execute(userQuery, userQueryParams);

    if (userRows.length === 0) {
      return NextResponse.json(
        { success: false, message: "User not found" },
        { status: 404 }
      );
    }

    const targetUser = userRows[0];
    const targetUserId = targetUser.id;

    // ==========================================
    // 3. PAGINATION
    // ==========================================

    const { searchParams } = new URL(request.url);
    const page = Math.max(1, Number(searchParams.get("page")) || 1);
    const limit = Math.min(50, Number(searchParams.get("limit")) || 10);
    const offset = (page - 1) * limit;

    // ==========================================
    // 4. GET USER'S POSTS (unchanged)
    // ==========================================

    const [posts] = await db.execute(
      `
        SELECT
          p.id,
          p.user_id,
          p.caption,
          p.image_url,
          p.created_at,

          u.username,
          u.fullname,
          u.dp,

          COUNT(DISTINCT pl.id) AS like_count,

          MAX(CASE WHEN pl.user_id = ? THEN 1 ELSE 0 END) AS liked_by_me

        FROM posts p
        INNER JOIN users u ON u.id = p.user_id
        LEFT JOIN post_likes pl ON pl.post_id = p.id

        WHERE p.user_id = ?

        GROUP BY
          p.id, p.user_id, p.caption, p.image_url, p.created_at,
          u.username, u.fullname, u.dp

        ORDER BY p.created_at DESC
        LIMIT ? OFFSET ?
      `,
      [loggedInUserId, targetUserId, limit, offset]
    );

    // ==========================================
    // 5. FORMAT POSTS
    // ==========================================

    const formattedPosts = posts.map((post) => ({
      id: post.id,
      caption: post.caption,
      imageUrl: post.image_url,
      createdAt: post.created_at,
      likeCount: Number(post.like_count),
      likedByMe: Boolean(post.liked_by_me),
      user: {
        id: post.user_id,
        username: post.username,
        fullName: post.fullname,
        image: post.dp,
      },
    }));

    // ==========================================
    // 6. RESPONSE
    // ==========================================

    return NextResponse.json(
      {
        success: true,

        user: {
          id: targetUser.id,
          username: targetUser.username,
          fullName: targetUser.fullname,
          email: targetUser.email,
          gender: targetUser.gender,
          dob: targetUser.dob,
          age: targetUser.age !== null ? Number(targetUser.age) : null,
          image: targetUser.dp,

          location: targetUser.display_name || null,
          latitude:
            targetUser.latitude !== null ? Number(targetUser.latitude) : null,
          longitude:
            targetUser.longitude !== null
              ? Number(targetUser.longitude)
              : null,

          distance:
            hasMyLocation && targetUser.distance !== undefined
              ? Number(Number(targetUser.distance).toFixed(1))
              : null,

          lastSeenAt: targetUser.last_seen_at || null,

          isPrivate: Boolean(targetUser.is_private),

          privacy: {
            hideEmail: Boolean(targetUser.hide_email),
            hideDistance: Boolean(targetUser.hide_distance),
            hideDp: Boolean(targetUser.hide_dp),
            hidePosts: Boolean(targetUser.hide_posts),
            hideAge: Boolean(targetUser.hide_age),
            hideDpLikes: Boolean(targetUser.hide_dp_likes),
            hideAddress: Boolean(targetUser.hide_address),
            hideGender: Boolean(targetUser.hide_gender),
            hideFromExplore: Boolean(targetUser.hide_from_explore),
            hidePostsFromFeed: Boolean(targetUser.hide_posts_from_feed),
          },

          usernameChangedAt: targetUser.username_changed_at || null,
          usernameNextChangeAt: targetUser.username_change_locked
            ? targetUser.username_next_change_at
            : null,
          usernameChangeLocked: Boolean(targetUser.username_change_locked),
        },

        page,
        count: formattedPosts.length,
        posts: formattedPosts,
      },
      { status: 200 }
    );
  } catch (error) {
    console.error("Get user posts error:", error);

    return NextResponse.json(
      { success: false, message: error.message || "Failed to load user" },
      { status: 500 }
    );
  }
}

import handleProfilePatch from "@/lib/profilePatch";

export async function PATCH(request) {
  return handleProfilePatch(request);
}
