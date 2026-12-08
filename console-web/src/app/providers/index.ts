import type {
  AccessControlProvider,
  AuthProvider,
  BaseRecord,
  DataProvider,
  HttpError,
} from "@refinedev/core";

import {
  SELF_SERVICE_RESOURCE,
  SelfServiceError,
  type EntrySource,
  type SelfServiceApi,
} from "../../api/selfService";
import { requiredPermission, type PluginDefinition } from "../../platform/plugin";

const toHttpError = (error: unknown): HttpError => {
  if (error instanceof SelfServiceError) {
    return { message: error.message, statusCode: error.statusCode };
  }
  return { message: "일시적인 문제로 처리하지 못했습니다.", statusCode: 500 };
};

const unsupported = (operation: string): never => {
  throw { message: `지원하지 않는 동작: ${operation}`, statusCode: 405 } satisfies HttpError;
};

/**
 * 로그인은 웹 BFF(Spring Security 세션)가 맡는다. 화면은 세션이 있는지만 본다.
 * 더미 API에서는 항상 로그인된 상태다.
 */
export const createAuthProvider = (api: SelfServiceApi): AuthProvider => ({
  check: async () => {
    try {
      await api.getMe();
      return { authenticated: true };
    } catch {
      return { authenticated: false, redirectTo: "/oauth2/authorization/oidc" };
    }
  },
  login: async () => ({ success: true }),
  logout: async () => ({ success: true, redirectTo: "/logout" }),
  onError: async (error: HttpError) =>
    error?.statusCode === 401 ? { logout: true, error } : { error },
  getIdentity: async () => api.getMe(),
  getPermissions: async () => (await api.getMe()).permissions,
});

/** 화면 표시용 권한 검사. 최종 판정은 백엔드가 한다. */
export const createAccessControlProvider = (
  api: SelfServiceApi,
  plugins: PluginDefinition[],
): AccessControlProvider => ({
  can: async ({ resource, action }) => {
    const permission = requiredPermission(plugins, resource, action);
    if (!permission) return { can: true };
    const { permissions } = await api.getMe();
    return permissions.includes(permission)
      ? { can: true }
      : { can: false, reason: "이 작업을 쓸 수 있는 그룹이 아닙니다." };
  },
  options: { buttons: { enableAccessControl: true, hideIfUnauthorized: true } },
});

/**
 * Refine 데이터 계층. 셀프서비스 작업 리소스만 다룬다.
 * 실행과 해결 응답은 리소스의 커스텀 메서드(`{id}:execute`, `{id}:feedback`)다.
 */
export const createDataProvider = (api: SelfServiceApi): DataProvider => ({
  getApiUrl: () => "/api",

  getList: async ({ resource }) => {
    if (resource !== SELF_SERVICE_RESOURCE) return unsupported(`getList ${resource}`);
    try {
      const data = await api.listActions();
      return { data: data as unknown as BaseRecord[], total: data.length } as never;
    } catch (error) {
      throw toHttpError(error);
    }
  },

  getOne: async ({ resource, id, meta }) => {
    if (resource !== SELF_SERVICE_RESOURCE) return unsupported(`getOne ${resource}`);
    try {
      const data = await api.getAction(String(id), meta?.src as EntrySource);
      return { data } as never;
    } catch (error) {
      throw toHttpError(error);
    }
  },

  custom: async ({ url, method, payload }) => {
    const match = /^selfServiceActions\/([^/:]+):(execute|feedback)$/.exec(url);
    if (!match || method !== "post") return unsupported(`${method} ${url}`);
    const [, id, verb] = match;
    try {
      if (verb === "execute") {
        return { data: await api.execute(id) } as never;
      }
      const resolved = Boolean((payload as { resolved?: boolean } | undefined)?.resolved);
      await api.feedback(id, resolved);
      return { data: { resolved } } as never;
    } catch (error) {
      throw toHttpError(error);
    }
  },

  create: async () => unsupported("create"),
  update: async () => unsupported("update"),
  deleteOne: async () => unsupported("deleteOne"),
});
