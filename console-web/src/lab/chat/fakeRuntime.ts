import {
  useExternalStoreRuntime,
  type AppendMessage,
  type ThreadMessageLike,
} from "@assistant-ui/react";
import { useCallback, useState } from "react";

/**
 * 1단계 가짜 런타임. LLM 없이 정해 둔 메시지와 버튼 카드를 낸다.
 * 2단계에서는 이 훅만 ExternalStoreRuntime + `@flue/react` 메시지로 바꾼다. 화면(Thread)은 그대로 둔다.
 */
export const SELF_SERVICE_TOOL = "selfService.execute";

let nextId = 0;
const id = (prefix: string) => `${prefix}-${++nextId}`;

const greeting: ThreadMessageLike = {
  id: "greeting",
  role: "assistant",
  content:
    "안녕하세요. 막힌 일을 알려 주세요.\n\n지금은 **가짜 런타임**이라 어떤 말을 해도 같은 작업을 제안합니다.",
};

const proposal = (): ThreadMessageLike => ({
  id: id("assistant"),
  role: "assistant",
  content: [
    {
      type: "text",
      text: "계정이 잠긴 것 같습니다. 아래 버튼으로 **본인 계정**의 잠금을 직접 풀 수 있습니다.",
    },
    {
      type: "tool-call",
      toolCallId: id("call"),
      toolName: SELF_SERVICE_TOOL,
      args: { actionId: "unlock-account" },
    },
  ],
});

const followUp = (isError: boolean): ThreadMessageLike => ({
  id: id("assistant"),
  role: "assistant",
  content: isError
    ? "처리하지 못했습니다. 잠시 뒤 다시 하거나 [관리자에게 문의](#operator-channel)해 주세요."
    : "완료했습니다. 다시 로그인해 보시고, 해결됐는지 알려 주세요.",
});

const textOf = (message: AppendMessage) =>
  message.content
    .filter((part) => part.type === "text")
    .map((part) => part.text)
    .join("\n");

export const useFakeChatRuntime = () => {
  const [messages, setMessages] = useState<readonly ThreadMessageLike[]>([greeting]);
  const [isRunning, setIsRunning] = useState(false);

  const onNew = useCallback(async (message: AppendMessage) => {
    setMessages((current) => [...current, { id: id("user"), role: "user", content: textOf(message) }]);
    setIsRunning(true);
    await new Promise((resolve) => setTimeout(resolve, 600));
    setMessages((current) => [...current, proposal()]);
    setIsRunning(false);
  }, []);

  return useExternalStoreRuntime<ThreadMessageLike>({
    messages,
    isRunning,
    onNew,
    convertMessage: (message) => message,
    onAddToolResult: ({ toolCallId, result }) => {
      const isError = typeof result === "object" && result !== null && "error" in result;
      setMessages((current) => [
        ...current.map((message) =>
          typeof message.content === "string"
            ? message
            : {
                ...message,
                content: message.content.map((part) =>
                  part.type === "tool-call" && part.toolCallId === toolCallId
                    ? { ...part, result, isError }
                    : part,
                ),
              },
        ),
        followUp(isError),
      ]);
    },
  });
};
