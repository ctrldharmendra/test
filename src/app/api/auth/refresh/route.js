import { NextResponse } from "next/server";
import jwt from "jsonwebtoken";
import ms from "ms";
import db from "@/lib/db";

// The session must not expire while the user keeps the app installed. The
// access token stays short-lived and is silently renewed from the refresh
// token, which is re-issued on every rotation so an active session keeps
// sliding forward; only an explicit logout ends it.
const REFRESH_TOKEN_EXPIRATION = "365d";
const REFRESH_TOKEN_MAX_AGE = 365 * 24 * 60 * 60;

const tokenPayload = (user) => ({
  userId: user.id,
  email: user.email,
  username: user.username,
  fullname: user.fullname,
  gender: user.gender,
  dob: user.dob,
});

const cookieOptions = (maxAge) => ({
  httpOnly: true,
  secure: process.env.NODE_ENV === "production",
  sameSite: process.env.NODE_ENV === "production" ? "none" : "lax",
  path: "/",
  maxAge,
});

// POST /api/auth/refresh
// Reads the refreshToken cookie and rotates both tokens. Used by the web axios
// interceptor and by the Flutter app, which replays the cookies manually.
export async function POST(request) {
  const refreshToken = request.cookies.get("refreshToken")?.value;

  if (!refreshToken) {
    return NextResponse.json(
      { success: false, message: "refreshToken not found" },
      { status: 401 }
    );
  }

  try {
    const decoded = jwt.verify(refreshToken, process.env.REFRESH_TOKEN_SECRET);

    const [rows] = await db.execute(
      `SELECT id, email, username, fullname, gender, dob
         FROM users WHERE id = ? LIMIT 1`,
      [decoded.userId]
    );

    if (rows.length === 0) {
      return NextResponse.json(
        { success: false, message: "Token Invalid" },
        { status: 401 }
      );
    }

    const payload = tokenPayload(rows[0]);
    const accessExpiration = process.env.ACCESS_TOKEN_EXPIRATION || "1h";

    const accessToken = jwt.sign(payload, process.env.ACCESS_TOKEN_SECRET, {
      expiresIn: accessExpiration,
    });
    const nextRefreshToken = jwt.sign(
      payload,
      process.env.REFRESH_TOKEN_SECRET,
      { expiresIn: REFRESH_TOKEN_EXPIRATION }
    );

    const response = NextResponse.json(
      { success: true, message: "Session refreshed" },
      { status: 201 }
    );

    response.cookies.set(
      "accessToken",
      accessToken,
      cookieOptions(Math.floor(ms(accessExpiration) / 1000))
    );
    response.cookies.set(
      "refreshToken",
      nextRefreshToken,
      cookieOptions(REFRESH_TOKEN_MAX_AGE)
    );

    return response;
  } catch (error) {
    return NextResponse.json(
      { success: false, message: "Invalid refresh token" },
      { status: 401 }
    );
  }
}
