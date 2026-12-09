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

export async function uploadBase64OrUriToCloudinary(
  imageInput,
  { folder = "messages" } = {}
) {
  if (typeof imageInput !== "string" || !imageInput.trim()) {
    throw new Error("Invalid image data");
  }

  // If already a data URI or full URL, pass directly to Cloudinary
  const result = await cloudinary.uploader.upload(imageInput, {
    folder,
    resource_type: "image",
  });

  return {
    url: result.secure_url,
    publicId: result.public_id,
  };
}