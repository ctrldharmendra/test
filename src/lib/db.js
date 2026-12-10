import mysql from "mysql2/promise";

const pool = mysql.createPool({
  host: process.env.DB_HOST,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
  // MySQL `timestamp` columns are returned already converted to the session
  // timezone. The socket layer emits `new Date().toISOString()` (UTC), so the
  // session and the driver parser must both be UTC too, otherwise values read
  // from the DB come back shifted by the server's UTC offset ("chat time is
  // 1 hour off").
  timezone: "Z",
});

// Every pooled connection starts in UTC, including ones created later.
pool.on("connection", (connection) => {
  connection.query("SET time_zone = '+00:00'");
});

// const pool = mysql.createPool({
//   host: process.env.DB_HOST,
//   port: Number(process.env.DB_PORT) || 4000,
//   user: process.env.DB_USER,
//   password: process.env.DB_PASSWORD,
//   database: process.env.DB_NAME,
//   ssl: {
//     minVersion: "TLSv1.2",
//     rejectUnauthorized: true,
//   },
//   waitForConnections: true,
//   connectionLimit: 10,
// });




export default pool;