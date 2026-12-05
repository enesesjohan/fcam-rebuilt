export type PhotoState =
  | 'needs_review' | 'ready_to_upload' | 'uploading' | 'synced'
  | 'upload_failed' | 'quota_blocked' | 'delete_pending';

const T: Record<PhotoState, PhotoState[]> = {
  needs_review: ['ready_to_upload'],
  ready_to_upload: ['uploading'],
  uploading: ['synced', 'upload_failed', 'quota_blocked', 'ready_to_upload'],
  upload_failed: ['ready_to_upload', 'uploading'],
  quota_blocked: ['ready_to_upload', 'uploading'],
  synced: ['delete_pending'],
  delete_pending: [],
};

export const canTransition = (from: PhotoState, to: PhotoState) => from === to || T[from].includes(to);
