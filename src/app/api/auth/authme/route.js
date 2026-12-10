import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { NextResponse } from "next/server";
import db from "@/lib/db";


export async function GET(request) {
 const auth = await authenticateAccessToken(request);


  if (auth.error) {
    // An explicit 401 lets clients run their refresh flow instead of treating
    // the error payload as a successful, user-less response.
    return NextResponse.json(auth, { status: auth.status || 401 });
  }
try {
    // const [users] = await db.query("SELECT * FROM users");

    return NextResponse.json({
        success: true,
        data: auth,
        ok:true, 
        error:null
        
    });
} catch (error) {
    return NextResponse.json(auth);
}
}