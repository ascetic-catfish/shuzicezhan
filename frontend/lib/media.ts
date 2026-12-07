import type { Asset } from "./types";

// Mirrors backend app/services/media_rules.py. Concept posters are legacy
// artifacts and must never be counted as a displayable material.
export const DISPLAYABLE_IMAGE_SOURCES = new Set([
  "user_upload",
  "ai_generated",
  "web_image_search",
  "museum_api",
]);

export function isDisplayableImage(asset: Asset | null | undefined): boolean {
  return Boolean(
    asset &&
      asset.asset_type === "image" &&
      asset.file_available &&
      DISPLAYABLE_IMAGE_SOURCES.has(asset.source_type),
  );
}

export const MISSING_PLACEHOLDER = "/placeholder-missing.svg";
