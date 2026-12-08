import {
  ComposerPrimitive,
  MessagePrimitive,
  ThreadPrimitive,
  type ToolCallMessagePartComponent,
} from "@assistant-ui/react";
import { MarkdownTextPrimitive } from "@assistant-ui/react-markdown";
import {
  ActionIcon,
  Alert,
  Anchor,
  Box,
  Button,
  Card,
  Code,
  Group,
  Paper,
  Stack,
  Text,
  Textarea,
} from "@mantine/core";
import { createContext, useContext, useState, type ComponentProps } from "react";

import type { ExecuteResult, SelfServiceApi } from "../../api/selfService";
import { SelfServiceError } from "../../api/selfService";
import { SELF_SERVICE_TOOL } from "./fakeRuntime";

/**
 * assistant-ui primitives(스타일 없음)를 Mantine 부품으로 꾸민 채팅 화면.
 * 런타임을 모른다. AssistantRuntimeProvider 아래에 두면 가짜 런타임이든 Flue든 같게 그린다.
 */
export const SelfServiceApiContext = createContext<SelfServiceApi | null>(null);

const markdownComponents: ComponentProps<typeof MarkdownTextPrimitive>["components"] = {
  p: ({ children }) => <Text component="p" my={4}>{children}</Text>,
  a: ({ href, children }) => <Anchor href={href}>{children}</Anchor>,
  code: ({ children }) => <Code>{children}</Code>,
};

const MarkdownText = () => <MarkdownTextPrimitive components={markdownComponents} />;

type ExecuteArgs = { actionId: string };
type ExecuteToolResult = ExecuteResult | { error: string };

const ExecuteCard: ToolCallMessagePartComponent<ExecuteArgs, ExecuteToolResult> = ({
  args,
  result,
  addResult,
}) => {
  const api = useContext(SelfServiceApiContext);
  const [pending, setPending] = useState(false);

  const run = async () => {
    if (!api) return;
    setPending(true);
    try {
      addResult(await api.execute(args.actionId));
    } catch (error) {
      const message = error instanceof SelfServiceError ? error.message : "처리하지 못했습니다.";
      // ToolResponse(isError)는 @assistant-ui/react에서 export되지 않아 결과 모양으로 실패를 나타낸다.
      addResult({ error: message });
    } finally {
      setPending(false);
    }
  };

  return (
    <Card withBorder my="xs" maw={420}>
      <Text fw={600}>계정 잠금 해제 (더미)</Text>
      <Text size="sm" c="dimmed" mb="sm">
        로그인한 본인 계정에만 실행됩니다.
      </Text>
      {result === undefined ? (
        <Button onClick={run} loading={pending}>
          실행
        </Button>
      ) : "error" in result ? (
        <Alert color="danger">{result.error}</Alert>
      ) : (
        <Alert color="success">{result.message}</Alert>
      )}
    </Card>
  );
};

const UserMessage = () => (
  <MessagePrimitive.Root>
    <Group justify="flex-end" my="xs">
      <Paper bg="brand.0" px="md" py="xs" radius="lg" maw="75%">
        <MessagePrimitive.Parts />
      </Paper>
    </Group>
  </MessagePrimitive.Root>
);

const AssistantMessage = () => (
  <MessagePrimitive.Root>
    <Box my="xs" maw="85%">
      <MessagePrimitive.Parts
        components={{
          Text: MarkdownText,
          tools: { by_name: { [SELF_SERVICE_TOOL]: ExecuteCard } },
        }}
      />
    </Box>
  </MessagePrimitive.Root>
);

const Composer = () => (
  <ComposerPrimitive.Root>
    <Group align="flex-end" gap="xs">
      <ComposerPrimitive.Input asChild>
        <Textarea flex={1} autosize minRows={1} maxRows={6} placeholder="막힌 일을 적어 주세요" />
      </ComposerPrimitive.Input>
      <ComposerPrimitive.Send asChild>
        <ActionIcon size="lg" aria-label="보내기">
          ↑
        </ActionIcon>
      </ComposerPrimitive.Send>
    </Group>
  </ComposerPrimitive.Root>
);

export const Thread = () => (
  <ThreadPrimitive.Root>
    <Stack h="70vh" gap="sm">
      <ThreadPrimitive.Viewport style={{ flex: 1, overflowY: "auto" }}>
        <ThreadPrimitive.Messages components={{ UserMessage, AssistantMessage }} />
      </ThreadPrimitive.Viewport>
      <Composer />
    </Stack>
  </ThreadPrimitive.Root>
);
