import { Alert, Anchor, Button, Card, Group, Loader, Stack, Text, Title } from "@mantine/core";
import { useCan, useCustomMutation, useGetIdentity, useOne, type HttpError } from "@refinedev/core";
import { useState } from "react";
import { useParams, useSearchParams } from "react-router";

import type { ExecuteResult, Me, SelfServiceAction } from "../../api/selfService";
import { SELF_SERVICE_RESOURCE } from "../../api/selfService";

/** 실패 시 안내할 운영자 채널. 실제 주소가 정해지면 바꾼다. */
const OPERATOR_CHANNEL_URL = "#operator-channel";

export const ActionPage = () => {
  const { id = "" } = useParams();
  const [searchParams] = useSearchParams();
  const src = searchParams.get("src") === "admin" ? "admin" : undefined;

  const { data: me } = useGetIdentity<Me>();
  const { result: action, query } = useOne<SelfServiceAction, HttpError>({
    resource: SELF_SERVICE_RESOURCE,
    id,
    meta: { src },
  });
  const { data: canExecute } = useCan({ resource: SELF_SERVICE_RESOURCE, action: "execute" });

  const execute = useCustomMutation<ExecuteResult>();
  const feedback = useCustomMutation();
  const [answered, setAnswered] = useState<boolean | undefined>();

  if (query.isLoading) return <Loader />;
  if (query.isError || !action) {
    return <Alert color="danger">{query.error?.message ?? "작업을 찾을 수 없습니다."}</Alert>;
  }

  const runExecute = () => {
    setAnswered(undefined);
    execute.mutate({
      url: `${SELF_SERVICE_RESOURCE}/${id}:execute`,
      method: "post",
      values: {},
      successNotification: false,
      errorNotification: false,
    });
  };

  const sendFeedback = (resolved: boolean) => {
    setAnswered(resolved);
    feedback.mutate({
      url: `${SELF_SERVICE_RESOURCE}/${id}:feedback`,
      method: "post",
      values: { resolved },
      successNotification: false,
      errorNotification: false,
    });
  };

  const result = execute.mutation.data?.data;
  const error = execute.mutation.error as HttpError | null;

  return (
    <Stack maw={560}>
      <Title order={2}>{action.title}</Title>

      <Card withBorder>
        <Text size="sm" c="dimmed">
          내 정보
        </Text>
        <Text>
          {me?.name} · {me?.email}
        </Text>
        <Text size="sm">대상 시스템 ID: {me?.targetUserId}</Text>
      </Card>

      <Text>{action.description}</Text>
      <Text size="sm" c="dimmed">
        이 작업은 로그인한 본인 계정에만 실행됩니다.
      </Text>

      {canExecute?.can ? (
        <Group>
          <Button onClick={runExecute} loading={execute.mutation.isPending}>
            실행
          </Button>
        </Group>
      ) : (
        <Alert color="danger">{canExecute?.reason ?? "이 작업을 쓸 수 없습니다."}</Alert>
      )}

      {result && (
        <Alert color="success" title="완료">
          {result.message}
        </Alert>
      )}

      {error && (
        <Alert color="danger" title="처리하지 못했습니다">
          {error.message} <Anchor href={OPERATOR_CHANNEL_URL}>관리자에게 문의</Anchor>
        </Alert>
      )}

      {(result || error) && (
        <Card withBorder>
          {answered === undefined ? (
            <Group>
              <Text>해결됐나요?</Text>
              <Button variant="light" onClick={() => sendFeedback(true)}>
                예
              </Button>
              <Button variant="default" onClick={() => sendFeedback(false)}>
                아니요
              </Button>
            </Group>
          ) : (
            <Text>
              {answered
                ? "알려 주셔서 고맙습니다."
                : "불편을 드려 죄송합니다. 관리자에게 문의해 주세요."}
            </Text>
          )}
        </Card>
      )}
    </Stack>
  );
};
