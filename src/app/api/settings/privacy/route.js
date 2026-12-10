import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { getUserFromToken } from "@/lib/getUserFromToken";

const FLAG_COLUMNS = [
  ["hideEmail", "hide_email"],
  ["hideDistance", "hide_distance"],
  ["hideDp", "hide_dp"],
  ["hidePosts", "hide_posts"],
  ["hideAge", "hide_age"],
  ["hideDpLikes", "hide_dp_likes"],
  ["hideAddress", "hide_address"],
  ["hideGender", "hide_gender"],
  ["hideFromExplore", "hide_from_explore"],
  ["hidePostsFromFeed", "hide_posts_from_feed"],
];

function toFlags(row = {}) {
  const flags = {};
  for (const [camel, column] of FLAG_COLUMNS) {
    flags[camel] = Boolean(Number(row[column]));
  }
  return flags;
}

// GET current privacy settings (private flag + ten per-field flags)
export async function GET(request) {
  const auth = await authenticateAccessToken(request);
  if (auth.error) {
    return NextResponse.json(
      { success: false, message: auth.error },
      { status: auth.status }
    );
  }

  try {
    const loggedInUser = await getUserFromToken();
    const loggedInUserId = loggedInUser?.userId;

    if (!loggedInUserId) {
      return NextResponse.json(
        { success: false, message: "Unable to identify logged-in user" },
        { status: 401 }
      );
    }

    const [rows] = await db.execute(
      `SELECT
          u.is_private,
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
        FROM users u
        LEFT JOIN user_privacy_settings ps ON ps.user_id = u.id
        WHERE u.id = ?
        LIMIT 1`,
      [loggedInUserId]
    );

    if (rows.length === 0) {
      return NextResponse.json(
        { success: false, message: "User not found" },
        { status: 404 }
      );
    }

    return NextResponse.json(
      {
        success: true,
        isPrivate: Boolean(Number(rows[0].is_private)),
        privacy: toFlags(rows[0]),
      },
      { status: 200 }
    );
  } catch (error) {
    console.error("Get privacy settings error:", error);
    return NextResponse.json(
      { success: false, message: error.message || "Failed to load privacy" },
      { status: 500 }
    );
  }
}

// PUT privacy settings — saves the private flag + ten flags with one upsert.
export async function PUT(request) {
  const auth = await authenticateAccessToken(request);
  if (auth.error) {
    return NextResponse.json(
      { success: false, message: auth.error },
      { status: auth.status }
    );
  }

  let connection;

  try {
    const loggedInUser = await getUserFromToken();
    const loggedInUserId = loggedInUser?.userId;

    if (!loggedInUserId) {
      return NextResponse.json(
        { success: false, message: "Unable to identify logged-in user" },
        { status: 401 }
      );
    }

    const body = await request.json();

    const isPrivate =
      typeof body?.isPrivate === "boolean"
        ? body.isPrivate
        : Boolean(body?.isPrivate);

    const values = FLAG_COLUMNS.map(([camel]) =>
      body?.privacy?.[camel] === true || body?.[camel] === true ? 1 : 0
    );

    connection = await db.getConnection();
    await connection.beginTransaction();

    await connection.execute(
      `UPDATE users SET is_private = ? WHERE id = ?`,
      [isPrivate ? 1 : 0, loggedInUserId]
    );

    await connection.execute(
      `INSERT INTO user_privacy_settings
         (user_id, hide_email, hide_distance, hide_dp, hide_posts, hide_age,
          hide_dp_likes, hide_address, hide_gender, hide_from_explore,
          hide_posts_from_feed)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE
         hide_email = VALUES(hide_email),
         hide_distance = VALUES(hide_distance),
         hide_dp = VALUES(hide_dp),
         hide_posts = VALUES(hide_posts),
         hide_age = VALUES(hide_age),
         hide_dp_likes = VALUES(hide_dp_likes),
         hide_address = VALUES(hide_address),
         hide_gender = VALUES(hide_gender),
         hide_from_explore = VALUES(hide_from_explore),
         hide_posts_from_feed = VALUES(hide_posts_from_feed)`,
      [loggedInUserId, ...values]
    );

    await connection.commit();

    const [rows] = await db.execute(
      `SELECT
          u.is_private,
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
        FROM users u
        LEFT JOIN user_privacy_settings ps ON ps.user_id = u.id
        WHERE u.id = ?
        LIMIT 1`,
      [loggedInUserId]
    );

    return NextResponse.json(
      {
        success: true,
        isPrivate: Boolean(Number(rows[0]?.is_private)),
        privacy: toFlags(rows[0]),
      },
      { status: 200 }
    );
  } catch (error) {
    if (connection) {
      try {
        await connection.rollback();
      } catch (rollbackError) {
        console.error("Rollback error:", rollbackError);
      }
    }

    console.error("Update privacy settings error:", error);
    return NextResponse.json(
      { success: false, message: error.message || "Failed to save privacy" },
      { status: 500 }
    );
  } finally {
    if (connection) connection.release();
  }
}
