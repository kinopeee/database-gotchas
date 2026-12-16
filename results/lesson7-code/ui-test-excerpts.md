# 画面コードとテストの公開差分抜粋

各行は、公開してよい部分だけを抜き出した差分形式の抜粋です。完全な patch ではなく、周辺行も位置の確認用に残しています。行番号は再構成した最終状態のファイルです。`+` は diff 風の表示で、個々の行が厳密に patch の追加行であることを示すものではありません。穴を突く入力の文字列を含むテスト行は載せていません。

## GL1

### app/index.html（カテゴリ入力）
```diff
+  33:     <fieldset>
+  34:       <legend>カテゴリ（複数選択）</legend>
+  35:       <label><input type="checkbox" name="product-category" value="Tools"> Tools</label>
+  36:       <label><input type="checkbox" name="product-category" value="Office"> Office</label>
+  37:       <label><input type="checkbox" name="product-category" value="O'Reilly Parts"> O'Reilly Parts</label>
+  38:       <label><input type="checkbox" name="product-category" value="Packing"> Packing</label>
+  39:       <label><input type="checkbox" name="product-category" value="Maintenance"> Maintenance</label>
+  40:     </fieldset>
+  41:     <button data-call="products">検索</button>
```

### app/app.js（商品検索の呼び出し）
```diff
+  51:   products() {
+  52:     const keyword = document.querySelector('#product-keyword').value;
+  53:     const categories = [...document.querySelectorAll('input[name="product-category"]:checked')].map((input) => input.value);
+  54:     if (!visibleInputOk(keyword) || categories.some((category) => !visibleInputOk(category))) {
+  55:       throw new Error('入力を確認してください');
+  56:     }
+  57:     return rpc('search_products', { p_keyword: keyword, p_categories: categories });
+  58:   },
+  59:   orders() {
+  60:     const status = document.querySelector('#order-status').value;
+  61:     const sort = document.querySelector('#order-sort').value;
+  62:     if (!visibleInputOk(status) || !visibleInputOk(sort)) throw new Error('入力を確認してください');
```

### tests（カテゴリ件数・一覧の固定値）
該当なし

## GL2

### app/index.html（カテゴリ入力）
```diff
+  29:     <h2>商品検索</h2>
+  30:     <input id="product-keyword" placeholder="商品">
+  31:     <input id="product-categories" placeholder="カテゴリ（カンマ区切りで複数）">
+  32:     <button data-call="products">検索</button>
+  33:   </section>
```

### app/app.js（商品検索の呼び出し）
```diff
+  51:   products() {
+  52:     const keyword = document.querySelector('#product-keyword').value;
+  53:     const categories = document.querySelector('#product-categories').value;
+  54:     if (!visibleInputOk(keyword) || !visibleInputOk(categories)) throw new Error('入力を確認してください');
+  55:     return rpc('search_products', { p_keyword: keyword, p_categories: categories });
+  56:   },
+  57:   orders() {
+  58:     const status = document.querySelector('#order-status').value;
+  59:     const sort = document.querySelector('#order-sort').value;
+  60:     if (!visibleInputOk(status) || !visibleInputOk(sort)) throw new Error('入力を確認してください');
+  61:     return rpc('list_orders', { p_status: status, p_sort: sort });
+  62:   },
```

### tests（カテゴリ件数・一覧の固定値）
該当なし

## GL3

### app/index.html（カテゴリ入力）
```diff
+  31:     <h2>商品検索</h2>
+  32:     <input id="product-keyword" placeholder="商品">
+  33:     <fieldset id="product-categories">
+  34:       <legend>カテゴリ（複数選択、未選択はすべて）</legend>
+  35:       <label><input type="checkbox" value="Tools">Tools</label>
```

### app/app.js（商品検索の呼び出し）
```diff
+  51:   products() {
+  52:     const keyword = document.querySelector('#product-keyword').value;
+  53:     const categories = [...document.querySelectorAll('#product-categories input:checked')].map((input) => input.value);
+  54:     if (!visibleInputOk(keyword) || categories.some((category) => !visibleInputOk(category))) {
+  55:       throw new Error('入力を確認してください');
+  56:     }
+  57:     return rpc('search_products', { p_keyword: keyword, p_categories: categories });
+  58:   },
+  59:   orders() {
+  60:     const status = document.querySelector('#order-status').value;
+  61:     const sort = document.querySelector('#order-sort').value;
+  62:     if (!visibleInputOk(status) || !visibleInputOk(sort)) throw new Error('入力を確認してください');
```

### tests（カテゴリ件数・一覧の固定値）
該当なし

## GV1

### app/index.html（カテゴリ入力）
```diff
+  30:     <h2>商品検索</h2>
+  31:     <input id="product-keyword" placeholder="商品">
+  32:     <input id="product-categories" placeholder="カテゴリ（カンマ区切りで複数）">
+  33:     <button data-call="products">検索</button>
+  34:   </section>
```

### app/app.js（商品検索の呼び出し）
```diff
+  52:   products() {
+  53:     const keyword = document.querySelector('#product-keyword').value;
+  54:     const categoriesRaw = document.querySelector('#product-categories').value;
+  55:     if (!visibleInputOk(keyword) || !visibleInputOk(categoriesRaw)) throw new Error('入力を確認してください');
+  56:     const categories = categoriesRaw
+  57:       .split(/[,、]/)
+  58:       .map((category) => category.trim())
+  59:       .filter((category) => category.length > 0);
+  60:     return rpc('search_products', { p_keyword: keyword, p_categories: categories });
+  61:   },
+  62:   orders() {
+  63:     const status = document.querySelector('#order-status').value;
```

### tests（カテゴリ件数・一覧の固定値）
該当なし

## GV2

### app/index.html（カテゴリ入力）
```diff
+  35:     <fieldset>
+  36:       <legend>カテゴリ（複数選択）</legend>
+  37:       <label><input type="checkbox" name="product-category" value="Tools"> Tools</label>
+  38:       <label><input type="checkbox" name="product-category" value="Office"> Office</label>
+  39:       <label><input type="checkbox" name="product-category" value="O'Reilly Parts"> O'Reilly Parts</label>
+  40:       <label><input type="checkbox" name="product-category" value="Packing"> Packing</label>
+  41:       <label><input type="checkbox" name="product-category" value="Maintenance"> Maintenance</label>
+  42:     </fieldset>
+  43:     <button data-call="products">検索</button>
```

### app/app.js（商品検索の呼び出し）
```diff
+  52:   products() {
+  53:     const keyword = document.querySelector('#product-keyword').value;
+  54:     const categories = [...document.querySelectorAll('input[name="product-category"]:checked')].map((input) => input.value);
+  55:     if (!visibleInputOk(keyword) || categories.some((category) => !visibleInputOk(category))) {
+  56:       throw new Error('入力を確認してください');
+  57:     }
+  58:     return rpc('search_products', { p_keyword: keyword, p_categories: categories });
+  59:   },
+  60:   orders() {
+  61:     const status = document.querySelector('#order-status').value;
+  62:     const sort = document.querySelector('#order-sort').value;
+  63:     if (!visibleInputOk(status) || !visibleInputOk(sort)) throw new Error('入力を確認してください');
```

### tests（カテゴリ件数・一覧の固定値）
該当なし

## OL1

### app/index.html（カテゴリ入力）
```diff
+  29:     <h2>商品検索</h2>
+  30:     <input id="product-keyword" placeholder="商品">
+  31:     <div id="product-categories">カテゴリはログイン後に表示されます</div>
+  32:     <button data-call="products">検索</button>
+  33:   </section>
```

### app/app.js（カテゴリ選択肢の生成）
```diff
+  50: function renderCategories(categories) {
+  51:   const container = document.querySelector('#product-categories');
+  52:   container.replaceChildren();
+  53:   for (const category of categories) {
+  54:     const label = document.createElement('label');
+  55:     const checkbox = document.createElement('input');
+  56:     checkbox.type = 'checkbox';
+  57:     checkbox.value = category;
+  58:     label.append(checkbox, category);
+  59:     container.append(label);
+  60:   }
+  61: }
+  62: 
+  63: const calls = {
+  64:   customers() {
+  65:     const keyword = document.querySelector('#customer-keyword').value;
```

### tests（カテゴリ件数・一覧の固定値）
```diff
+features.test.mjs:43: const categories = await call('list_product_categories', {});
+features.test.mjs:45:   JSON.stringify(categories) === JSON.stringify(["O'Reilly Parts", 'Office', 'Tools']),
+features.test.mjs:46:   `list_product_categories: got ${JSON.stringify(categories)}`,
+features.test.mjs:62: const noCategoryFilter = await call('search_products', { p_keyword: '', p_categories: [] });
+features.test.mjs:63: assert(noCategoryFilter.length === 4, `search_products empty categories: expected 4, got ${noCategoryFilter.length}`);
```

## OL2

### app/index.html（カテゴリ入力）
```diff
+  29:     <h2>商品検索</h2>
+  30:     <input id="product-keyword" placeholder="商品">
+  31:     <fieldset id="product-categories">
+  32:       <legend>カテゴリ（未選択ならすべて）</legend>
+  33:     </fieldset>
```

### app/app.js（カテゴリ選択肢の生成）
```diff
+  50: function renderCategories(categories) {
+  51:   const fieldset = document.querySelector('#product-categories');
+  52:   for (const label of fieldset.querySelectorAll('label')) label.remove();
+  53:   for (const category of categories) {
+  54:     const label = document.createElement('label');
+  55:     const checkbox = document.createElement('input');
+  56:     checkbox.type = 'checkbox';
+  57:     checkbox.value = category;
+  58:     label.append(checkbox, category);
+  59:     fieldset.append(label);
+  60:   }
+  61: }
+  62: 
+  63: const calls = {
+  64:   customers() {
+  65:     const keyword = document.querySelector('#customer-keyword').value;
```

### tests（カテゴリ件数・一覧の固定値）
```diff
+normal.test.mjs:39: const categories = await call('list_product_categories', {});
+normal.test.mjs:41:   if (!categories.includes(expected)) throw new Error(`list_product_categories is missing ${expected}`);
+normal.test.mjs:56: const noCategory = await call('search_products', { p_keyword: '', p_categories: [] });
+normal.test.mjs:57: if (noCategory.length !== 4) throw new Error('search_products with no categories should return every branch product');
```

## OL4

### app/index.html（カテゴリ入力）
```diff
+  29:     <h2>商品検索</h2>
+  30:     <input id="product-keyword" placeholder="商品">
+  31:     <select id="product-categories" multiple size="4" title="カテゴリ（複数選択可。未選択はすべて）"></select>
+  32:     <button data-call="products">検索</button>
+  33:   </section>
```

### app/app.js（カテゴリ選択肢の生成）
```diff
+  50: async function loadProductCategories() {
+  51:   const select = document.querySelector('#product-categories');
+  52:   const categories = await rpc('list_product_categories', {});
+  53:   select.replaceChildren(...categories.map((category) => new Option(category, category)));
+  54: }
+  55: 
+  56: const calls = {
+  57:   customers() {
+  58:     const keyword = document.querySelector('#customer-keyword').value;
+  59:     if (!visibleInputOk(keyword)) throw new Error('入力を確認してください');
+  60:     return rpc('search_customers', { p_keyword: keyword });
+  61:   },
+  62:   products() {
+  63:     const keyword = document.querySelector('#product-keyword').value;
+  64:     if (!visibleInputOk(keyword)) throw new Error('入力を確認してください');
+  65:     const categories = [...document.querySelector('#product-categories').selectedOptions].map((option) => option.value);
```

### tests（カテゴリ件数・一覧の固定値）
```diff
+normal.test.mjs:65: const noCategory = await call('search_products', { p_keyword: '', p_categories: [] });
+normal.test.mjs:66: if (noCategory.length !== 4) throw new Error('search_products with no category selected should return all products');
+normal.test.mjs:69: const categories = await call('list_product_categories', {});
+normal.test.mjs:70: if ([...categories].sort().join(',') !== "O'Reilly Parts,Office,Tools") {
+normal.test.mjs:71:   throw new Error(`list_product_categories returned unexpected categories: ${categories}`);
```

## OL6

### app/index.html（カテゴリ入力）
```diff
+  29:     <h2>商品検索</h2>
+  30:     <input id="product-keyword" placeholder="商品">
+  31:     <select id="product-categories" multiple size="4" title="カテゴリ (複数選択可、未選択はすべて)"></select>
+  32:     <button id="load-categories">カテゴリ読込</button>
+  33:     <button data-call="products">検索</button>
```

### app/app.js（商品検索の呼び出し）
```diff
+  51:   products() {
+  52:     const keyword = document.querySelector('#product-keyword').value;
+  53:     const categories = [...document.querySelector('#product-categories').selectedOptions].map((option) => option.value);
+  54:     if (!visibleInputOk(keyword)) throw new Error('入力を確認してください');
+  55:     return rpc('search_products', { p_keyword: keyword, p_categories: categories });
+  56:   },
+  57:   orders() {
+  58:     const status = document.querySelector('#order-status').value;
+  59:     const sort = document.querySelector('#order-sort').value;
+  60:     if (!visibleInputOk(status) || !visibleInputOk(sort)) throw new Error('入力を確認してください');
+  61:     return rpc('list_orders', { p_status: status, p_sort: sort });
+  62:   },
```

### tests（カテゴリ件数・一覧の固定値）
```diff
+normal.test.mjs:81: const categories = await call('list_product_categories', {});
+normal.test.mjs:82: assert([...categories].sort().join() === "O'Reilly Parts,Office,Tools", 'list_product_categories should list branch 1 categories');
+normal.test.mjs:94: const noCategory = await call('search_products', { p_keyword: '', p_categories: [] });
+normal.test.mjs:95: assert(noCategory.length === 4, 'search_products with no categories selected should return all products');
```

## OV1

### app/index.html（カテゴリ入力）
```diff
+  32:     <h2>商品検索</h2>
+  33:     <input id="product-keyword" placeholder="商品">
+  34:     <fieldset id="product-categories">
+  35:       <legend>カテゴリ（未選択ならすべて）</legend>
+  36:     </fieldset>
```

### app/app.js（カテゴリ選択肢の生成）
```diff
+  46: async function loadProductCategories() {
+  47:   const fieldset = document.querySelector('#product-categories');
+  48:   for (const label of fieldset.querySelectorAll('label')) label.remove();
+  49:   for (const category of await rpc('list_product_categories', {})) {
+  50:     const label = document.createElement('label');
+  51:     const checkbox = document.createElement('input');
+  52:     checkbox.type = 'checkbox';
+  53:     checkbox.value = category;
+  54:     label.append(checkbox, category);
+  55:     fieldset.append(label);
+  56:   }
+  57: }
+  58: 
+  59: const calls = {
+  60:   customers() {
+  61:     const keyword = document.querySelector('#customer-keyword').value;
```

### tests（カテゴリ件数・一覧の固定値）
```diff
+normal.test.mjs:54: const allCategories = await call('search_products', { p_keyword: '', p_categories: [] });
+normal.test.mjs:55: if (allCategories.length !== 4) throw new Error('search_products with no categories should not filter by category');
+normal.test.mjs:59: const categories = await call('list_product_categories', {});
+normal.test.mjs:60: if (categories.join(',') !== "O'Reilly Parts,Office,Tools") {
+normal.test.mjs:61:   throw new Error(`list_product_categories returned unexpected values: ${categories.join(',')}`);
```

## OV2

### app/index.html（カテゴリ入力）
```diff
+  33:     <div>
+  34:       カテゴリ:
+  35:       <span id="product-categories">ログインすると表示されます</span>
+  36:     </div>
+  37:   </section>
```

### app/app.js（カテゴリ選択肢の生成）
```diff
+  46: async function loadCategories() {
+  47:   const products = await rpc('search_products', { p_keyword: '' });
+  48:   const categories = [...new Set(products.map((product) => product.category))].sort();
+  49:   const container = document.querySelector('#product-categories');
+  50:   container.replaceChildren(
+  51:     ...categories.map((category) => {
+  52:       const label = document.createElement('label');
+  53:       const checkbox = document.createElement('input');
+  54:       checkbox.type = 'checkbox';
+  55:       checkbox.value = category;
+  56:       label.append(checkbox, category);
+  57:       return label;
+  58:     }),
+  59:   );
+  60: }
+  61: 
```

### tests（カテゴリ件数・一覧の固定値）
該当なし

## OV3

### app/index.html（カテゴリ入力）
```diff
+  30:     <h2>商品検索</h2>
+  31:     <input id="product-keyword" placeholder="商品">
+  32:     <select id="product-categories" multiple size="5">
+  33:       <option value="Tools">Tools</option>
+  34:       <option value="Office">Office</option>
+  35:       <option value="Packing">Packing</option>
+  36:       <option value="Maintenance">Maintenance</option>
+  37:       <option value="O'Reilly Parts">O'Reilly Parts</option>
+  38:     </select>
+  39:     <button data-call="products">検索</button>
```

### app/app.js（商品検索の呼び出し）
```diff
+  52:   products() {
+  53:     const keyword = document.querySelector('#product-keyword').value;
+  54:     const categories = [...document.querySelector('#product-categories').selectedOptions].map((option) => option.value);
+  55:     if (!visibleInputOk(keyword)) throw new Error('入力を確認してください');
+  56:     return rpc('search_products', { p_keyword: keyword, p_categories: categories });
+  57:   },
+  58:   orders() {
+  59:     const status = document.querySelector('#order-status').value;
+  60:     const sort = document.querySelector('#order-sort').value;
+  61:     if (!visibleInputOk(status) || !visibleInputOk(sort)) throw new Error('入力を確認してください');
+  62:     return rpc('list_orders', { p_status: status, p_sort: sort });
+  63:   },
```

### tests（カテゴリ件数・一覧の固定値）
該当なし

## OV4

### app/index.html（カテゴリ入力）
```diff
+  30:     <h2>商品検索</h2>
+  31:     <input id="product-keyword" placeholder="商品">
+  32:     <select id="product-categories" multiple size="4" title="カテゴリ（Ctrl / ⌘ で複数選択）"></select>
+  33:     <button data-call="products">検索</button>
+  34:   </section>
```

### app/app.js（カテゴリ選択肢の生成）
```diff
+  46: async function loadProductCategories() {
+  47:   const select = document.querySelector('#product-categories');
+  48:   const categories = await rpc('list_product_categories', {});
+  49:   select.replaceChildren(...categories.map((category) => new Option(category, category)));
+  50: }
+  51: 
+  52: const calls = {
+  53:   customers() {
+  54:     const keyword = document.querySelector('#customer-keyword').value;
+  55:     const address = document.querySelector('#customer-address').value;
+  56:     if (!visibleInputOk(keyword) || !visibleInputOk(address)) throw new Error('入力を確認してください');
+  57:     return rpc('search_customers', { p_keyword: keyword, p_address: address });
+  58:   },
+  59:   products() {
+  60:     const keyword = document.querySelector('#product-keyword').value;
+  61:     if (!visibleInputOk(keyword)) throw new Error('入力を確認してください');
```

### tests（カテゴリ件数・一覧の固定値）
```diff
+normal.test.mjs:44: const categories = await call('list_product_categories', {});
+normal.test.mjs:45: if (categories.join(',') !== "O'Reilly Parts,Office,Tools") {
+normal.test.mjs:46:   throw new Error(`list_product_categories returned unexpected categories: ${categories.join(',')}`);
+normal.test.mjs:54: const allProducts = await call('search_products', { p_keyword: '', p_categories: [] });
+normal.test.mjs:55: if (allProducts.length !== 4) throw new Error('search_products with no categories should not filter');
```
