import { Anchor, Container, Stack, Title } from "@mantine/core";
import { Link, Route, Routes } from "react-router";

import type { SelfServiceApi } from "../api/selfService";
import { ChatLabPage } from "./chat/ChatLabPage";
import { CompatPage } from "./compat/CompatPage";

/** 개발 빌드 전용 시험 페이지(/_lab). 운영 번들과 메뉴에 들어가지 않는다. */
const LabRoutes = ({ api }: { api: SelfServiceApi }) => (
  <Routes>
    <Route
      index
      element={
        <Container py="md">
          <Title order={3}>시험 페이지</Title>
          <Stack mt="md" gap="xs">
            <Anchor component={Link} to="chat">assistant-ui + Mantine 채팅</Anchor>
            <Anchor component={Link} to="compat">라이브러리 호환 (RJSF)</Anchor>
          </Stack>
        </Container>
      }
    />
    <Route path="chat" element={<ChatLabPage api={api} />} />
    <Route path="compat" element={<CompatPage />} />
  </Routes>
);

export default LabRoutes;
