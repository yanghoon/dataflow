import js from "@eslint/js";
import globals from "globals";
import tseslint from "typescript-eslint";

const MANTINE_PALETTE =
  "dark|gray|red|pink|grape|violet|indigo|blue|cyan|teal|green|lime|yellow|orange|black|white";

/**
 * 토큰 규칙: 서비스 코드는 테마 토큰만 쓴다. 색 값과 Mantine 기본 팔레트 이름을 직접 쓰면 막는다.
 * 허용: theme.ts의 토큰(brand, success, danger)과 Mantine 의미 토큰(dimmed 등).
 */
const tokenOnly = {
  "no-restricted-syntax": [
    "error",
    {
      selector: "Literal[value=/#[0-9a-fA-F]{3,8}\\b|\\b(rgb|rgba|hsl|hsla|oklch)\\(/]",
      message: "색 값을 직접 쓰지 마세요. src/app/theme.ts의 토큰을 쓰세요.",
    },
    {
      selector: "TemplateElement[value.raw=/#[0-9a-fA-F]{3,8}\\b|\\b(rgb|rgba|hsl|hsla|oklch)\\(/]",
      message: "색 값을 직접 쓰지 마세요. src/app/theme.ts의 토큰을 쓰세요.",
    },
    {
      selector: `JSXAttribute[name.name=/^(c|color|bg|bd)$/] > Literal[value=/^(${MANTINE_PALETTE})(\\.\\d)?$/]`,
      message: "Mantine 기본 팔레트 대신 토큰(brand, success, danger)을 쓰세요.",
    },
  ],
};

export default tseslint.config(
  { ignores: ["dist", "node_modules"] },
  js.configs.recommended,
  ...tseslint.configs.recommended,
  {
    files: ["src/**/*.{ts,tsx}"],
    languageOptions: { globals: globals.browser },
    rules: {
      ...tokenOnly,
      "@typescript-eslint/no-unused-vars": ["error", { argsIgnorePattern: "^_", varsIgnorePattern: "^_" }],
    },
  },
  {
    files: ["src/app/theme.ts"],
    rules: { "no-restricted-syntax": "off" },
  },
);
