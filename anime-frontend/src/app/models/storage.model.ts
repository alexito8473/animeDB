export interface StorageEntry {
  name: string;
  path: string;
  directory: boolean;
  size: number;
  modifiedAt?: string | null;
}

export interface StorageUploadResponse {
  name: string;
  path: string;
  size: number;
  mimeType?: string | null;
}
