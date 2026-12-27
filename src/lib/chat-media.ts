import { compressImage } from "@/lib/image-compress";
import { uploadWithProgress } from "@/lib/upload";
import type { MediaAttachment } from "@/lib/chat-attachments";

export const CHAT_PREVIEW_LIMIT = 20 * 1024 * 1024;
export function validChatPreview(file: { type: string; size: number }) {
  return /^(image|video|audio)\//.test(file.type) && file.size > 0 && file.size <= CHAT_PREVIEW_LIMIT;
}

export const CHAT_MEDIA_BUCKET = "chat-media";

/** Compresses photos on the device, then uploads privately; only the two people in the chat can open it. */
export async function uploadChatMedia(chatId: string, userId: string, file: File): Promise<MediaAttachment> {
  if (!validChatPreview(file)) throw new Error("Choose a photo, video or audio file up to 20 MB.");
  const ready = file.type.startsWith("image/") ? await compressImage(file) : file;
  const mime = (ready.type.split(";")[0] ?? "").toLowerCase();
  const kind = mime.startsWith("image/") ? "image" : mime.startsWith("video/") ? "video" : "audio";
  const ext = (mime.split("/")[1] ?? "bin").replace(/[^a-z0-9]/g, "").slice(0, 5) || "bin";
  const path = `${chatId}/${userId}/${crypto.randomUUID()}.${ext}`;
  await uploadWithProgress(CHAT_MEDIA_BUCKET, path, new Blob([ready], { type: mime }), () => undefined);
  return { type: "media", kind, path };
}
