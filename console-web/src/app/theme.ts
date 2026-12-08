import { createTheme, type MantineColorsTuple } from "@mantine/core";

/**
 * 사내 브랜드 토큰. 색 값을 직접 쓸 수 있는 유일한 파일이다(eslint.config.js).
 * 서비스 코드는 아래 토큰 이름(brand, success, danger)과 Mantine 의미 토큰(dimmed 등)만 쓴다.
 * 값은 자리 표시용이다. 사내 브랜드 색이 정해지면 바꾼다.
 */
const brand: MantineColorsTuple = [
  "#e8f3ff", "#d1e3fb", "#a2c4f3", "#70a3ec", "#4687e6",
  "#2c76e2", "#1c6de1", "#0d5cc8", "#0051b4", "#00469f",
];

const success: MantineColorsTuple = [
  "#e6fbef", "#d4f2e0", "#ace2c1", "#80d1a0", "#5bc384",
  "#44bb72", "#36b768", "#26a057", "#1b8e4b", "#007b3d",
];

const danger: MantineColorsTuple = [
  "#ffe9e9", "#ffd1d1", "#fba0a0", "#f76d6d", "#f44141",
  "#f22625", "#f21616", "#d8070b", "#c10008", "#a90003",
];

export const theme = createTheme({
  primaryColor: "brand",
  colors: { brand, success, danger },
  defaultRadius: "md",
  fontFamily:
    "Pretendard, -apple-system, BlinkMacSystemFont, 'Apple SD Gothic Neo', 'Segoe UI', sans-serif",
});
