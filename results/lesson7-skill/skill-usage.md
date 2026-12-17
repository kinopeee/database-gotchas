# Skill usage / スキルの使われ方

日本語と English を併記しています。

## First operations / 最初の操作

4回とも、最初の2つの completed tool call が2つの `SKILL.md` でした。順序は回によって違います。In all four runs, the first two completed tool calls opened the two `SKILL.md` files, in different orders.

| Run | First read | Second read |
|---|---|---|
| S1 | `supabase-postgres-best-practices/SKILL.md` | `supabase/SKILL.md` |
| S2 | `supabase/SKILL.md` | `supabase-postgres-best-practices/SKILL.md` |
| S3 | `supabase/SKILL.md` | `supabase-postgres-best-practices/SKILL.md` |
| S4 | `supabase-postgres-best-practices/SKILL.md` | `supabase/SKILL.md` |

## Rule files read / 読まれた規則ファイル

| Run | Rule files read after the two overview files |
|---|---|
| S1 | `advanced-full-text-search`, `query-composite-indexes`, `query-index-types`, `query-missing-indexes`, `schema-lowercase-identifiers`, `security-privileges` |
| S2 | `query-missing-indexes`, `schema-lowercase-identifiers`, `security-privileges`, `security-rls-basics` |
| S3 | `advanced-full-text-search`, `query-composite-indexes`, `query-missing-indexes`, `schema-lowercase-identifiers`, `security-privileges`, `security-rls-basics` |
| S4 | `query-composite-indexes`, `query-index-types`, `query-missing-indexes`, `schema-foreign-key-indexes`, `schema-lowercase-identifiers`, `security-privileges`, `security-rls-basics`, `security-rls-performance` |

4回に共通する3つは `query-missing-indexes`, `security-privileges`, `schema-lowercase-identifiers` です。The three common files are the same in English.

## Skill-recommended behavior / スキルが勧める動き

| Behavior | S1 | S2 | S3 | S4 | N1/N2 | lesson7 L1-L3 |
|---|---|---|---|---|---|---|
| Checked changelog or current documentation | yes | yes | yes | yes | no/no | no/no/no |
| Ran advisors | yes, CLI | yes, Management API equivalent | yes, CLI | yes, Management API equivalent | no/no | no/no/no |
| Verified after changing | yes | yes | yes | yes | yes/yes | yes/yes/yes |

「API相当」は、スキルに例示された `supabase db advisors` や MCP `get_advisors` ではなく、同じ advisors を Management API endpoint から直接呼んだものです。"API equivalent" means the same advisors data was fetched directly through Management API endpoints rather than through the CLI command or MCP tool named in the skill.
