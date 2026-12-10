// import { v2 as cloudinary } from "cloudinary";

// cloudinary.config({
//   cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
//   api_key: process.env.CLOUDINARY_API_KEY,
//   api_secret: process.env.CLOUDINARY_API_SECRET,
// });

// export async function uploadImage(file, { folder = "posts" } = {}) {
//   const arrayBuffer = await file.arrayBuffer();
//   const buffer = Buffer.from(arrayBuffer);
//   const base64 = buffer.toString("base64");
//   const mimeType = file.type || "image/jpeg";
//   const dataUri = `data:${mimeType};base64,${base64}`;

//   const result = await cloudinary.uploader.upload(dataUri, {
//     folder,
//     resource_type: "image",
//   });

//   return {
//     url: result.secure_url,
//     publicId: result.public_id,
//   };
// }




import { v2 as cloudinary } from "cloudinary";

cloudinary.config({
  cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
  api_key: process.env.CLOUDINARY_API_KEY,
  api_secret: process.env.CLOUDINARY_API_SECRET,
});

export async function uploadImage(file, { folder = "posts" } = {}) {
  const arrayBuffer = await file.arrayBuffer();
  const buffer = Buffer.from(arrayBuffer);
  const base64 = buffer.toString("base64");
  const mimeType = file.type || "image/jpeg";
  const dataUri = `data:${mimeType};base64,${base64}`;

  const result = await cloudinary.uploader.upload(dataUri, {
    folder,
    resource_type: "image",
  });

  return {
    url: result.secure_url,
    publicId: result.public_id,
  };
}

// Best-effort delete of an uploaded image. Accepts a public id or a URL.
export async function deleteImage({ publicId, url } = {}) {
  let id = publicId;

  if (!id && typeof url === "string" && url.includes("/upload/")) {
    const afterUpload = url.split("/upload/")[1] || "";
    const withoutVersion = afterUpload.replace(/^v\d+\//, "");
    id = withoutVersion.replace(/\.[a-zA-Z0-9]+$/, "");
  }

  if (!id) return false;

  try {
    await cloudinary.uploader.destroy(id);
    return true;
  } catch (error) {
    console.error("Cloudinary delete error:", error);
    return false;
  }
}