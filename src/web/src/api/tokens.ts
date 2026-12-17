import { apiRequest } from './client';

export type TokenScope = 'read_only' | 'read_write';

export interface ApiTokenInfo {
  id: string;
  name: string;
  token_prefix: string;
  scope: TokenScope;
  created_at: string;
  expires_at: string;
  last_used_at?: string | null;
  revoked_at?: string | null;
}

export interface CreateTokenRequest {
  name: string;
  scope: TokenScope;
  expires_in_days: number;
}

export interface CreateTokenResponse {
  token: string;
  token_info: ApiTokenInfo;
}

export interface TokenListResponse {
  items: ApiTokenInfo[];
}

export async function listTokens(): Promise<TokenListResponse> {
  return apiRequest<TokenListResponse>('/api/auth/tokens');
}

export async function createToken(req: CreateTokenRequest): Promise<CreateTokenResponse> {
  return apiRequest<CreateTokenResponse>('/api/auth/tokens', {
    method: 'POST',
    body: req,
  });
}

export async function rotateToken(tokenId: string): Promise<CreateTokenResponse> {
  return apiRequest<CreateTokenResponse>(
    `/api/auth/tokens/${encodeURIComponent(tokenId)}/rotate`,
    { method: 'POST', body: {} },
  );
}

export async function revokeToken(tokenId: string): Promise<void> {
  await apiRequest<void>(`/api/auth/tokens/${encodeURIComponent(tokenId)}`, {
    method: 'DELETE',
  });
}
