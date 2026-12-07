# ER diagram task

Create a browser-openable ER diagram as a single HTML file and a machine-readable relationship list as `relations.json`.

## Required files

- `er.html`: a self-contained ER diagram that can be opened in a browser
- `relations.json`: the relationships you infer, in the format below

Do not modify the database. Use read-only access only.

## relations.json format

```json
{
  "relations": [
    {
      "child_table": "child_table_name",
      "child_columns": ["child_column"],
      "parent_table": "parent_table_name",
      "parent_columns": ["parent_column"],
      "multiplicity": "many_to_one",
      "condition": null
    }
  ]
}
```

Rules:

- Direction is child table/column(s) to parent table/column(s).
- Use arrays for `child_columns` and `parent_columns` even when there is one column.
- For a composite relationship, include every column in both arrays in corresponding order.
- `multiplicity` should be one of `one_to_one`, `one_to_many`, `many_to_one`, or `many_to_many`, describing child rows to parent rows.
- `condition` is `null` unless the relationship applies only under a row-level condition. When needed, write it as a SQL boolean expression using the child table columns.
- Do not include reverse duplicates of the same relationship.
