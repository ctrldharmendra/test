import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { getUserFromToken } from "@/lib/getUserFromToken";

// GET current last-seen visibility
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
      `SELECT is_last_seen_visible FROM users WHERE id = ? LIMIT 1`,
      [loggedInUserId]
    );

    return NextResponse.json(
      {
        success: true,
        isLastSeenVisible: Boolean(rows[0]?.is_last_seen_visible),
      },
      { status: 200 }
    );
  } catch (error) {
    console.error("Get is_last_seen_visible error:", error);
    return NextResponse.json(
      { success: false, message: error.message || "Failed to load setting" },
      { status: 500 }
    );
  }
}

// PATCH current last-seen visibility (toggles)
export async function PATCH(request) {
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

    let nextValue = null;

    try {
      const body = await request.json();
      if (typeof body?.isLastSeenVisible === "boolean") {
        nextValue = body.isLastSeenVisible ? 1 : 0;
      }
    } catch (_) {
      // no JSON body: fall back to toggling
    }

    const [result] = await db.execute(
      `UPDATE users
          SET is_last_seen_visible = ${
            nextValue === null ? "NOT COALESCE(is_last_seen_visible, 1)" : "?"
          }
        WHERE id = ?`,
      nextValue === null ? [loggedInUserId] : [nextValue, loggedInUserId]
    );

    const [rows] = await db.execute(
      `SELECT is_last_seen_visible FROM users WHERE id = ? LIMIT 1`,
      [loggedInUserId]
    );

    return NextResponse.json(
      {
        success: true,
        affectedRows: result.affectedRows,
        isLastSeenVisible: Boolean(rows[0]?.is_last_seen_visible),
      },
      { status: 200 }
    );
  } catch (error) {
    console.error("Update is_last_seen_visible error:", error);
    return NextResponse.json(
      { success: false, message: error.message || "Failed to update setting" },
      { status: 500 }
    );
  }
}
