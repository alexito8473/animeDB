export interface AdminSession {
  id: number;
  username: string;
  email: string;
  displayName: string;
  roleCode: string;
  roleName: string;
  roleLevel: number;
  permissions: string[];
  mustChangePassword: boolean;
  lastLoginAt: string | null;
}

export interface BootstrapStatus {
  superAdminExists: boolean;
  primaryRegistered: boolean;
  primaryRegistrationOpen: boolean;
}

export interface AdminSummary {
  id: number;
  username: string;
  email: string;
  displayName: string;
  roleCode: string;
  roleName: string;
  roleLevel: number;
  active: boolean;
  mustChangePassword: boolean;
  failedLoginAttempts: number;
  lockedUntil: string | null;
  lastLoginAt: string | null;
  createdAt: string;
}

export interface AdminPage {
  content: AdminSummary[];
  page: number;
  size: number;
  totalElements: number;
  totalPages: number;
  first: boolean;
  last: boolean;
}

export interface AdminRole {
  code: string;
  name: string;
  level: number;
  description: string;
}

export interface OneTimePasswordResponse {
  admin: AdminSummary;
  password: string;
}

export interface AuditLog {
  id: number;
  actorUsername: string;
  action: string;
  targetType: string | null;
  targetId: string | null;
  details: string | null;
  ipAddress: string | null;
  userAgent: string | null;
  createdAt: string;
}

export interface AuditPage {
  content: AuditLog[];
  page: number;
  size: number;
  totalElements: number;
  totalPages: number;
  first: boolean;
  last: boolean;
}

export interface LoginRequest {
  username: string;
  password: string;
  rememberMe?: boolean;
}

export interface RegisterPrimaryRequest {
  token: string;
  username: string;
  email: string;
  displayName?: string;
}

export interface CreateAdminRequest {
  username: string;
  email: string;
  displayName?: string;
  roleCode: string;
  mustChangePassword: boolean;
}

export interface UpdateAdminRequest {
  email?: string;
  displayName?: string;
  roleCode?: string;
  active?: boolean;
  mustChangePassword?: boolean;
}

export interface AdminQueryOptions {
  search?: string;
  role?: string;
  active?: boolean;
  page?: number;
  size?: number;
}

export interface AuditQueryOptions {
  search?: string;
  action?: string;
  from?: string;
  to?: string;
  page?: number;
  size?: number;
}

export type AccountStatus = 'ACTIVE' | 'SUSPENDED' | 'DELETED';

export interface AdminProfile {
  id: number;
  name: string;
  kids: boolean;
  maxAge: number | null;
  language: string;
  createdAt: string;
  updatedAt: string;
}

export interface AdminAccountSummary {
  id: number;
  email: string;
  accountName: string | null;
  status: AccountStatus;
  emailVerified: boolean;
  mustChangePassword: boolean;
  lastLoginAt: string | null;
  createdAt: string;
}

export interface AdminAccountPage {
  content: AdminAccountSummary[];
  page: number;
  size: number;
  totalElements: number;
  totalPages: number;
  first: boolean;
  last: boolean;
}

export interface AdminAccountDetail {
  id: number;
  email: string;
  accountName: string | null;
  status: AccountStatus;
  emailVerified: boolean;
  emailVerifiedAt: string | null;
  mustChangePassword: boolean;
  passwordChangedAt: string | null;
  lastLoginAt: string | null;
  createdAt: string;
  updatedAt: string;
  profiles: AdminProfile[];
}

export interface AdminProfileUpdateRequest {
  id?: number | null;
  name: string;
  kids: boolean;
  maxAge: number | null;
  language: string;
}

export interface AdminAccountUpdateRequest {
  email?: string;
  accountName?: string;
  emailVerified?: boolean;
  profiles?: AdminProfileUpdateRequest[];
}

export interface AdminAccountPasswordResetRequest {
  mode: 'GENERATED' | 'MANUAL';
  password?: string;
  mustChangePassword: boolean;
}

export interface AdminAccountPasswordResetResponse {
  account: AdminAccountDetail;
  password: string | null;
  mode: string;
}

export interface AdminAccountQueryOptions {
  search?: string;
  status?: AccountStatus | '';
  page?: number;
  size?: number;
}
