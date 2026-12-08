/**
 * 셀프서비스 백엔드 포트.
 *
 * 지금은 대상 시스템과 admin API가 정해지지 않아 더미 구현만 있다(0003 "확인할 것").
 * Spring `console`이 생기면 같은 인터페이스의 HTTP 구현을 더하고 main.tsx에서 바꾼다.
 */
/** Refine 리소스 이름이자 API 리소스 이름(AIP 방식의 복수 명사). */
export const SELF_SERVICE_RESOURCE = "selfServiceActions";

export type Me = {
  id: string;
  name: string;
  email: string;
  /** 대상 시스템의 사용자 ID. 서버가 세션 클레임에서만 만든다. */
  targetUserId: string;
  permissions: string[];
};

export type SelfServiceAction = {
  id: string;
  title: string;
  description: string;
};

export type ExecuteResult = {
  status: "succeeded";
  message: string;
};

export type EntrySource = "admin" | undefined;

/** 사용자에게 보여 줄 말을 담은 오류. 실제 사유는 서버 감사 로그에만 남는다. */
export class SelfServiceError extends Error {
  readonly statusCode: number;

  constructor(userMessage: string, statusCode: number) {
    super(userMessage);
    this.name = "SelfServiceError";
    this.statusCode = statusCode;
  }
}

export interface SelfServiceApi {
  getMe(): Promise<Me>;
  listActions(): Promise<SelfServiceAction[]>;
  /** 화면 진입. 서버는 `self_service.view`를 남긴다. */
  getAction(id: string, src: EntrySource): Promise<SelfServiceAction>;
  /** 본문 없음. 대상은 로그인한 본인뿐이다. */
  execute(id: string): Promise<ExecuteResult>;
  feedback(id: string, resolved: boolean): Promise<void>;
}
