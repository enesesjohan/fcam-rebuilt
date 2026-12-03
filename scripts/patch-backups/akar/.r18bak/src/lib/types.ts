import type { PhotoState } from '../../shared/states';
import type { ProjectType } from '../../shared/validation';

export interface Account { id: string; code: string; name: string; compression?: string }

export interface PhotoRec {
  id: string; accountId: string;
  kind: 'photo' | 'video';
  childName: string; className: string; activityName: string; note?: string;
  capturedAt: number; savedAt: number;
  mime: string; size: number; filename: string;
  deviceId: string; deviceLabel: string;
  state: PhotoState; loc: 'opfs' | 'idb' | 'none';
  attempts: number; nextRetryAt: number; lastError?: string;
  sha256?: string; metaDirty?: boolean; syncedAt?: number; version?: number; thumbSynced?: boolean;
}
export interface ChildRec { id: string; accountId: string; name: string; className: string; createdAt: number; lastUsedAt: number }
export interface ActivityRec { id: string; accountId: string; name: string; createdAt: number }
export interface ProjectRec { id: string; accountId: string; name: string; type: ProjectType; createdAt: number }
