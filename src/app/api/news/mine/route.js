import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import {
  attachCategories,
  clampLimit,
  NEWS_FROM,
  NEWS_SELECT_COLUMNS,
  parseCursor,
} from "@/lib/news";

// GET /api/news/mine — the logged-in user's own posted news, newest first.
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
    const { searchParams } = new URL(request.url);
    const limit = clampLimit(searchParams.get("limit"));
    const cursor = parseCursor(searchParams.get("cursor"));

    const queryParams = [loggedInUserId];
    let where = "WHERE n.posted_by = ?";

    if (cursor) {
      where += " AND n.id < ?";
      queryParams.push(cursor);
    }

    queryParams.push(limit);

    const [rows] = await db.execute(
      `
        SELECT ${NEWS_SELECT_COLUMNS}
        ${NEWS_FROM}
        ${where}
        ORDER BY n.id DESC
        LIMIT ?
      `,
      queryParams
    );

    const news = await attachCategories(rows);
    const nextCursor = news.length > 0 ? news[news.length - 1].id : null;

    return NextResponse.json(
      {
        success: true,
        count: news.length,
        news,
        nextCursor,
        hasMore: news.length === limit,
      },
      { status: 200 }
    );
  } catch (error) {
    console.error("Get my news error:", error);
    return NextResponse.json(
      { success: false, message: "Failed to load your news" },
      { status: 500 }
    );
  }
}
