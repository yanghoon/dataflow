import type { ResourceProps } from "@refinedev/core";
import type { ReactElement } from "react";

/**
 * 플러그인 규약: { id, 리소스(메뉴), 라우트, 필요한 권한 }.
 *
 * 1단계(앱 하나)에서는 App이 플러그인 배열을 직접 import한다.
 * 2단계(모노레포)와 3단계(등록부·매니페스트)로 가도 이 모양은 그대로 둔다.
 */
export type PluginDefinition = {
  /** 조직 안에서 유일한 플러그인 ID. 예: "self-service" */
  id: string;
  /** Refine 리소스. 메뉴는 여기서 만든다. */
  resources: PluginResource[];
  /** 이 플러그인이 여는 화면 경로. */
  routes: PluginRoute[];
};

export type PluginResource = ResourceProps & {
  /**
   * 리소스 동작별 필요한 권한. 화면 표시용이다(메뉴·버튼 숨김).
   * 실제 판정은 백엔드가 한다. 권한 이름은 백엔드 판정과 같은 문자열을 쓴다.
   */
  permissions: Partial<Record<string, string>>;
};

export type PluginRoute = {
  path: string;
  element: ReactElement;
};

export const definePlugin = (plugin: PluginDefinition): PluginDefinition => plugin;

export const toRefineResources = (plugins: PluginDefinition[]): ResourceProps[] =>
  plugins.flatMap((plugin) =>
    plugin.resources.map(({ permissions: _permissions, ...resource }) => ({
      ...resource,
      meta: { ...resource.meta, pluginId: plugin.id },
    })),
  );

export const requiredPermission = (
  plugins: PluginDefinition[],
  resource: string | undefined,
  action: string,
): string | undefined =>
  plugins
    .flatMap((plugin) => plugin.resources)
    .find((candidate) => candidate.name === resource)?.permissions[action];
