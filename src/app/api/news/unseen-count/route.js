import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";

// GET /api/news/unseen-count — badge count, one cheap aggregate query.
export async function GET(request) {
  const auth = await authenticateAccessToken(request);

  if (auth.error) {
    return NextResponse.json(
      { success: false, message: auth.error },
      { status: auth.status }
    );
  }

  const loggedInUserId = auth.user?.id;

  if (!loggedInUserId) {
    return NextResponse.json(
      { success: false, message: "Unable to identify logged-in user" },
      { status: 401 }
    );
  }

  try {
    const [rows] = await db.execute(
      `
        SELECT GREATEST(
          (SELECT COUNT(*) FROM news) -
          (SELECT COUNT(*) FROM news_views WHERE user_id = ?),
          0
        ) AS unseen
      `,
      [loggedInUserId]
    );

    return NextResponse.json(
      { success: true, unseenCount: Number(rows[0]?.unseen || 0) },
      { status: 200 }
    );
  } catch (error) {
    console.error("Get unseen news count error:", error);
    return NextResponse.json(
      { success: false, message: "Failed to load unseen news count" },
      { status: 500 }
    );
  }
}
