import { Card, Loader, Stack, Text, Title } from "@mantine/core";
import { useList } from "@refinedev/core";
import { Link } from "react-router";

import type { SelfServiceAction } from "../../api/selfService";
import { SELF_SERVICE_RESOURCE } from "../../api/selfService";

export const ActionListPage = () => {
  const { result, query } = useList<SelfServiceAction>({ resource: SELF_SERVICE_RESOURCE });

  if (query.isLoading) return <Loader />;

  return (
    <Stack>
      <Title order={2}>셀프서비스</Title>
      <Text c="dimmed">관리자에게 묻지 않고 직접 할 수 있는 작업입니다.</Text>
      {result.data.map((action) => (
        <Card key={action.id} component={Link} to={`/self-service/${action.id}`} withBorder>
          <Text fw={600}>{action.title}</Text>
          <Text size="sm" c="dimmed">
            {action.description}
          </Text>
        </Card>
      ))}
    </Stack>
  );
};
