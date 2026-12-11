import { NextResponse } from "next/server";
import db from "@/lib/db";
import {
  authenticateNewsAdmin,
  createNewsAdminToken,
  NEWS_ADMIN_COOKIE,
  NEWS_ADMIN_COOKIE_OPTIONS,
} from "@/lib/newsAdminAuth";

// News admin login. The news_admin table stores its password in plain text,
// so it is compared as-is (as specified) — never against a hash.
export async function POST(request) {
  try {
    const body = await request.json().catch(() => ({}));
    const mail = String(body?.mail ?? body?.email ?? "").trim();
    const password = String(body?.password ?? body?.PASSWORD ?? "");

    if (!mail || !password) {
      return NextResponse.json(
        { success: false, message: "Mail and password are required" },
        { status: 400 }
      );
    }

    const [rows] = await db.execute(
      "SELECT id, mail FROM news_admin WHERE mail = ? AND PASSWORD = ? LIMIT 1",
      [mail, password]
    );

    if (!rows.length) {
      return NextResponse.json(
        { success: false, message: "Invalid mail or password" },
        { status: 401 }
      );
    }

    const admin = rows[0];
    const token = createNewsAdminToken(admin);
    const response = NextResponse.json(
      {
        success: true,
        message: "News admin login successful",
        admin: { id: admin.id, mail: admin.mail },
      },
      { status: 200 }
    );

    response.cookies.set(NEWS_ADMIN_COOKIE, token, NEWS_ADMIN_COOKIE_OPTIONS);

    return response;
  } catch (error) {
    console.error("News admin login error:", error);
    return NextResponse.json(
      { success: false, message: "Failed to log in as news admin" },
      { status: 500 }
    );
  }
}

// Session check used by /newlogin and the management pages.
export async function GET(request) {
  const auth = await authenticateNewsAdmin(request);

  if (auth.error) {
    return NextResponse.json(
      { success: false, message: auth.error },
      { status: auth.status }
    );
  }

  return NextResponse.json(
    {
      success: true,
      admin: { id: auth.admin.id, mail: auth.admin.mail },
    },
    { status: 200 }
  );
}

// Logout — clears the news admin cookie only, not the normal user session.
export async function DELETE() {
  const response = NextResponse.json(
    { success: true, message: "Logged out" },
    { status: 200 }
  );

  response.cookies.set(NEWS_ADMIN_COOKIE, "", {
    ...NEWS_ADMIN_COOKIE_OPTIONS,
    maxAge: 0,
  });

  return response;
}
