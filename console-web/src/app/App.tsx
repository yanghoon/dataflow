import { MantineProvider } from "@mantine/core";
import { Authenticated, Refine } from "@refinedev/core";
import routerProvider from "@refinedev/react-router";
import { lazy, Suspense, useMemo } from "react";
import { BrowserRouter, Navigate, Outlet, Route, Routes } from "react-router";

import type { SelfServiceApi } from "../api/selfService";
import { toRefineResources, type PluginDefinition } from "../platform/plugin";
import { selfServicePlugin } from "../plugins/self-service";
import { AppFrame } from "./AppFrame";
import { createAccessControlProvider, createAuthProvider, createDataProvider } from "./providers";
import { theme } from "./theme";

/** 1단계: 플러그인을 직접 import한다. 등록부·매니페스트는 범위 밖이다. */
const plugins: PluginDefinition[] = [selfServicePlugin];

/** 시험 페이지는 개발 빌드에만 들어간다. 메뉴에 나오지 않는다. */
const LabRoutes = import.meta.env.DEV ? lazy(() => import("../lab/LabRoutes")) : null;

export const App = ({ api }: { api: SelfServiceApi }) => {
  const providers = useMemo(
    () => ({
      dataProvider: createDataProvider(api),
      authProvider: createAuthProvider(api),
      accessControlProvider: createAccessControlProvider(api, plugins),
    }),
    [api],
  );

  return (
    <MantineProvider theme={theme} defaultColorScheme="light">
      <BrowserRouter>
        <Refine
          {...providers}
          routerProvider={routerProvider}
          resources={toRefineResources(plugins)}
          options={{ disableTelemetry: true, syncWithLocation: true }}
        >
          <Routes>
            <Route
              element={
                <Authenticated key="app" fallback={<Outlet />}>
                  <AppFrame />
                </Authenticated>
              }
            >
              <Route index element={<Navigate to="/self-service" replace />} />
              {plugins.flatMap((plugin) =>
                plugin.routes.map((route) => (
                  <Route key={`${plugin.id}:${route.path}`} path={route.path} element={route.element} />
                )),
              )}
            </Route>
            {LabRoutes && (
              <Route
                path="/_lab/*"
                element={
                  <Suspense>
                    <LabRoutes api={api} />
                  </Suspense>
                }
              />
            )}
          </Routes>
        </Refine>
      </BrowserRouter>
    </MantineProvider>
  );
};
