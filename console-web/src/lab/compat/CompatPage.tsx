import "@mantine/dates/styles.css";

import { Alert, Code, Container, Table, Text, Title } from "@mantine/core";
import Form from "@rjsf/mantine";
import type { RJSFSchema, UiSchema } from "@rjsf/utils";
import validator from "@rjsf/validator-ajv8";
import { version as reactVersion, useState } from "react";

/**
 * 성공 기준 ②: Refine core, Mantine, `@rjsf/mantine`, assistant-ui가 한 Mantine 버전에서 함께 돈다.
 * 이 페이지는 Refine과 Mantine 아래에서 RJSF 폼(날짜 입력 포함)을 그린다. assistant-ui는 /_lab/chat에서 본다.
 */
const schema: RJSFSchema = {
  title: "시험 신청서",
  type: "object",
  required: ["reason", "until"],
  properties: {
    reason: { type: "string", title: "사유", minLength: 5 },
    system: { type: "string", title: "대상 시스템", enum: ["gerrit", "jira", "wiki"] },
    until: { type: "string", format: "date", title: "필요한 날짜" },
    urgent: { type: "boolean", title: "급함" },
  },
};

const uiSchema: UiSchema = {
  reason: { "ui:widget": "textarea" },
};

export const CompatPage = () => {
  const [submitted, setSubmitted] = useState<unknown>();

  return (
    <Container size="sm" py="md">
      <Title order={3}>시험: 라이브러리 호환</Title>
      <Table my="md" withTableBorder>
        <Table.Tbody>
          <Table.Tr>
            <Table.Td>React</Table.Td>
            <Table.Td>{reactVersion}</Table.Td>
          </Table.Tr>
        </Table.Tbody>
      </Table>
      <Text size="sm" c="dimmed" mb="md">
        나머지 버전은 package.json에 고정되어 있다.
      </Text>
      <Form
        schema={schema}
        uiSchema={uiSchema}
        validator={validator}
        onSubmit={({ formData }) => setSubmitted(formData)}
      />
      {submitted !== undefined && (
        <Alert color="success" mt="md" title="제출된 값">
          <Code block>{JSON.stringify(submitted, null, 2)}</Code>
        </Alert>
      )}
    </Container>
  );
};
