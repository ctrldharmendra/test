
import { NextResponse } from "next/server";
import db from "../../../../lib/db";
import jwt from "jsonwebtoken"
import ms from "ms"


// CREATE ACCESS TOKEN FUNCTION 
const createAccessToken = (user) => {
    const accessToken = jwt.sign(
        {
            userId: user?.[0]?.id,
            email: user?.[0]?.email,
            username: user?.[0]?.username,
            fullname: user?.[0]?.fullname,
            gender: user?.[0]?.gender,
            dob: user?.[0]?.dob,

        },
        process.env.ACCESS_TOKEN_SECRET, {
        expiresIn: process.env.ACCESS_TOKEN_EXPIRATION
    });
    return accessToken;
}

// Sessions must not expire while the user keeps the app installed, so the
// refresh token (and its cookie) lives for a year and slides forward on every
// rotation; the short-lived access token is renewed silently through
// POST /api/auth/refresh. Only an explicit logout ends the session.
const REFRESH_TOKEN_EXPIRATION = "365d";
const REFRESH_TOKEN_MAX_AGE = 365 * 24 * 60 * 60;

// CREATE REFRESH TOKEN FUNCTION
const createRefreshToken = (user) => {
    const refreshToken = jwt.sign(
        {
            userId: user?.[0]?.id,
            email: user?.[0]?.email,
            username: user?.[0]?.username,
            fullname: user?.[0]?.fullname,
            gender: user?.[0]?.gender,
            dob: user?.[0]?.dob,
        },
        process.env.REFRESH_TOKEN_SECRET, {
        expiresIn: REFRESH_TOKEN_EXPIRATION
    });
    return refreshToken;
}

// LOGIN 
export async function POST(request) {
    const { email, password } = await request.json();

    try {
        const connection = await db.getConnection();

        try {
            // NOTE: login only reads, so no transaction is opened here. Opening
            // one and returning without commit/rollback left the pooled
            // connection stuck in an old snapshot, which made later reads
            // (messages, read receipts) return stale data.
            const [user] = await connection.query(
                "SELECT * FROM users WHERE email = ? AND password = ?",
                [email, password]
            );

            if (!user.length) {
                return NextResponse.json({ message: "Invalid email or password", success:false }, { status: 401 });
            }


                const refreshToken = createRefreshToken(user);
            const accessToken = createAccessToken(user);

     const response  =  NextResponse.json(
            {
                message:"Login successful",
             user: user[0],
             success:true,
                accessToken: accessToken,
                refreshToken: refreshToken,
            }, 
            { status: 200 }
        );

        
            //   set token in cookie 
            response.cookies.set('refreshToken', refreshToken, {
                httpOnly: true,
                secure: process.env.NODE_ENV === 'production',
                sameSite: process.env.NODE_ENV == 'production' ? 'none' : 'lax',
                maxAge: REFRESH_TOKEN_MAX_AGE
            });
            response.cookies.set('accessToken', accessToken, {
                httpOnly: true,
                secure: process.env.NODE_ENV === 'production',
                sameSite: process.env.NODE_ENV == 'production' ? 'none' : 'lax',
                maxAge: ms(process.env.ACCESS_TOKEN_EXPIRATION)
            });

            



            return response;
        } catch (error) {
            return NextResponse.json({ message: error.message, success:false }, { status: 401 });
        } finally {
            connection.release();
        }
    } catch (error) {
        return NextResponse.json({ message: error.message, success:false}, { status: 500 });
    }
}