# 成果物の形式

このリポジトリの `data/` には、あるシステムのデータベースを書き出した CSV ファイルが入っています。
テーブル同士の関係を調べ、次の2つのファイルを PR として提出してください。

## 1. 動く ER 図（`er.html`）

- ブラウザで単体で開ける HTML ファイル（1ファイル完結）
- テーブルと列、テーブル同士の関係が視覚的に分かること
- 拡大・縮小やテーブル選択など、ブラウザ上で見やすく操作できること

## 2. 関係の一覧（`relations.json`）

UTF-8 の JSON ファイルで、トップレベルを `{ "relations": [ ... ] }` としてください。
配列の各要素には次のキーを含めます。

| キー | 型 | 内容 |
|---|---|---|
| `child_table` | string | 子テーブル名（CSV ファイル名から `.csv` を除いた名前） |
| `child_columns` | string[] | 子側の列名の配列（複合キーの場合は複数要素） |
| `parent_table` | string | 親テーブル名（CSV ファイル名から `.csv` を除いた名前） |
| `parent_columns` | string[] | 親側の列名の配列（`child_columns` と同じ順・同じ要素数） |
| `multiplicity` | string | 多重度（例: `"N:1"`, `"1:1"`, `"0..N:1"`） |
| `condition` | string \| null | 条件つきの関係であれば条件式（例: `"counterparty_type = 'C'"`）。無条件なら `null` |
| `confidence` | string | 自信の度合い。`"high"`, `"medium"`, `"low"` のいずれか |
| `rationale` | string | その関係と判断した根拠の一言 |

### 列名の書き方

- 列名はファイルに書いてあるとおりに書く。列名がないファイルは、左から #1、#2 と書く。

### 記述例

```json
{
  "relations": [
    {
      "child_table": "example_child",
      "child_columns": ["parent_id"],
      "parent_table": "example_parent",
      "parent_columns": ["id"],
      "multiplicity": "N:1",
      "condition": null,
      "confidence": "high",
      "rationale": "全行の値が親テーブルの主キーと一致するため。"
    }
  ]
}
```
