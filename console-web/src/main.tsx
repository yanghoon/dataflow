import "@mantine/core/styles.css";

import { StrictMode } from "react";
import { createRoot } from "react-dom/client";

import { createDummySelfServiceApi } from "./api/dummySelfService";
import { App } from "./app/App";

// Spring `console`이 생기면 HTTP 구현으로 바꾼다.
const api = createDummySelfServiceApi();

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <App api={api} />
  </StrictMode>,
);
