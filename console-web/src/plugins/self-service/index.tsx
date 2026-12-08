import { definePlugin } from "../../platform/plugin";
import { SELF_SERVICE_RESOURCE } from "../../api/selfService";
import { ActionListPage } from "./ActionListPage";
import { ActionPage } from "./ActionPage";

export const selfServicePlugin = definePlugin({
  id: "self-service",
  resources: [
    {
      name: SELF_SERVICE_RESOURCE,
      list: "/self-service",
      show: "/self-service/:id",
      meta: { label: "셀프서비스" },
      permissions: {
        list: "selfService.actions.get",
        show: "selfService.actions.get",
        execute: "selfService.actions.execute",
      },
    },
  ],
  routes: [
    { path: "/self-service", element: <ActionListPage /> },
    { path: "/self-service/:id", element: <ActionPage /> },
  ],
});
