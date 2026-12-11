import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { authenticateNewsAdmin } from "@/lib/newsAdminAuth";

// Public category list. Normal users fill the filter chips with it, and a
// logged-in news admin gets it for the create/edit form.
export async function GET(request) {
  const userAuth = await authenticateAccessToken(request);

  if (userAuth.error) {
    const adminAuth = await authenticateNewsAdmin(request);
    if (adminAuth.error) {
      return NextResponse.json(
        { success: false, message: "Authentication required" },
        { status: 401 }
      );
    }
  }

  try {
    const [rows] = await db.execute(
      "SELECT id, slug, label FROM news_categories ORDER BY id"
    );

    return NextResponse.json(
      {
        success: true,
        categories: rows.map((row) => ({
          id: Number(row.id),
          slug: row.slug,
          label: row.label,
        })),
      },
      { status: 200 }
    );
  } catch (error) {
    console.error("Get news categories error:", error);
    return NextResponse.json(
      { success: false, message: "Failed to load news categories" },
      { status: 500 }
    );
  }
}
