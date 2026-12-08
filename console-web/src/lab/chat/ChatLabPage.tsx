import { AssistantRuntimeProvider } from "@assistant-ui/react";
import { Container, Text, Title } from "@mantine/core";

import type { SelfServiceApi } from "../../api/selfService";
import { useFakeChatRuntime } from "./fakeRuntime";
import { SelfServiceApiContext, Thread } from "./Thread";

export const ChatLabPage = ({ api }: { api: SelfServiceApi }) => {
  const runtime = useFakeChatRuntime();

  return (
    <Container size="sm" py="md">
      <Title order={3}>시험: assistant-ui primitives + Mantine</Title>
      <Text size="sm" c="dimmed" mb="md">
        가짜 런타임. 채팅 목록, 입력창, 마크다운, 도구 결과 카드를 확인한다.
      </Text>
      <SelfServiceApiContext value={api}>
        <AssistantRuntimeProvider runtime={runtime}>
          <Thread />
        </AssistantRuntimeProvider>
      </SelfServiceApiContext>
    </Container>
  );
};
