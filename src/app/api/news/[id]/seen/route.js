import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { parsePositiveInt } from "@/lib/news";

// POST /api/news/[id]/seen — idempotent. The UNIQUE (user_id, news_id) key
// turns repeat requests into a no-op and prevents duplicate view rows.
export async function POST(request, { params }) {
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
    const { id } = await params;
    const newsId = parsePositiveInt(id);

    if (!newsId) {
      return NextResponse.json(
        { success: false, message: "Invalid news id" },
        { status: 400 }
      );
    }

    const [newsRows] = await db.execute(
      "SELECT id FROM news WHERE id = ? LIMIT 1",
      [newsId]
    );

    if (!newsRows.length) {
      return NextResponse.json(
        { success: false, message: "News not found" },
        { status: 404 }
      );
    }

    await db.execute(
      `
        INSERT INTO news_views (news_id, user_id) VALUES (?, ?)
        ON DUPLICATE KEY UPDATE news_id = news_id
      `,
      [newsId, loggedInUserId]
    );

    return NextResponse.json({ success: true }, { status: 200 });
  } catch (error) {
    // A news deleted between the existence check and the insert surfaces as
    // a foreign key failure — treat it as 404 rather than a server error.
    if (error?.code === "ER_NO_REFERENCED_ROW_2") {
      return NextResponse.json(
        { success: false, message: "News not found" },
        { status: 404 }
      );
    }

    console.error("Mark news seen error:", error);
    return NextResponse.json(
      { success: false, message: "Failed to mark news as seen" },
      { status: 500 }
    );
  }
}
