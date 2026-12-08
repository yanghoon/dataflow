import { AppShell, Group, NavLink, Text } from "@mantine/core";
import { useMenu } from "@refinedev/core";
import { Link, Outlet } from "react-router";

/**
 * 셸 자리를 임시로 채우는 최소 틀. 셸(상단 바, 조직 선택, 검색, 알림, 테마 전환)은 범위 밖이다.
 * 메뉴는 플러그인 리소스에서 Refine이 만든다.
 */
export const AppFrame = () => {
  const { menuItems, selectedKey } = useMenu();

  return (
    <AppShell header={{ height: 52 }} navbar={{ width: 220, breakpoint: "sm" }} padding="md">
      <AppShell.Header>
        <Group h="100%" px="md">
          <Text fw={700}>사내 플랫폼</Text>
          <Text size="sm" c="dimmed">
            프로토타입
          </Text>
        </Group>
      </AppShell.Header>
      <AppShell.Navbar p="xs">
        {menuItems.map((item) => (
          <NavLink
            key={item.key}
            component={Link}
            to={item.route ?? "/"}
            label={item.label}
            active={item.key === selectedKey}
          />
        ))}
      </AppShell.Navbar>
      <AppShell.Main>
        <Outlet />
      </AppShell.Main>
    </AppShell>
  );
};
