import {
  SelfServiceError,
  type EntrySource,
  type ExecuteResult,
  type Me,
  type SelfServiceAction,
  type SelfServiceApi,
} from "./selfService";

const RATE_LIMIT_MS = 60_000;
const LATENCY_MS = 400;

const me: Me = {
  id: "dummy-sub-0001",
  name: "홍길동",
  email: "gildong.hong@example.com",
  targetUserId: "ghong",
  permissions: ["selfService.actions.get", "selfService.actions.execute"],
};

const actions: SelfServiceAction[] = [
  {
    id: "unlock-account",
    title: "계정 잠금 해제 (더미)",
    description:
      "로그인 실패가 반복되어 잠긴 내 계정을 풉니다. 실제 대상 시스템과 작업은 아직 정해지지 않았습니다.",
  },
];

const wait = () => new Promise((resolve) => setTimeout(resolve, LATENCY_MS));

/** 서버의 감사 로그 대신 브라우저 콘솔에 남긴다. */
const audit = (action: string, detail: Record<string, unknown>) =>
  console.info(`[dummy audit] ${action}`, { user_id: me.id, ...detail });

const findAction = (id: string) => {
  const action = actions.find((candidate) => candidate.id === id);
  if (!action) {
    // 권한이 없거나 없는 작업은 404 (0002와 같다)
    throw new SelfServiceError("찾을 수 없는 작업입니다.", 404);
  }
  return action;
};

export const createDummySelfServiceApi = (): SelfServiceApi => {
  const lastExecutedAt = new Map<string, number>();

  return {
    async getMe() {
      await wait();
      return me;
    },

    async listActions() {
      await wait();
      return actions;
    },

    async getAction(id: string, src: EntrySource) {
      await wait();
      const action = findAction(id);
      audit("self_service.view", { resource_id: id, src });
      return action;
    },

    async execute(id: string): Promise<ExecuteResult> {
      await wait();
      findAction(id);
      const now = Date.now();
      const last = lastExecutedAt.get(id);
      if (last !== undefined && now - last < RATE_LIMIT_MS) {
        audit("self_service.execute", { resource_id: id, result_status: "실패", failure_reason: "rate_limited" });
        throw new SelfServiceError("방금 실행했습니다. 1분 뒤에 다시 시도하세요.", 429);
      }
      lastExecutedAt.set(id, now);
      audit("self_service.execute", { resource_id: id, result_status: "성공" });
      return { status: "succeeded", message: "계정 잠금을 풀었습니다. 다시 로그인해 보세요." };
    },

    async feedback(id: string, resolved: boolean) {
      await wait();
      findAction(id);
      audit("self_service.feedback", { resource_id: id, after_values: { resolved } });
    },
  };
};
